import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/context.dart';
import 'package:video_player/video_player.dart';

/// 狸哩clash 首页顶部动态头像：和官网 hero 一致，按作息状态切换动作。
///
/// 状态来自 https://lili.fsskystudio.com/api/lili-status（{status,label}），
/// 映射与官网首页 JS 相同：三餐/零食→eating、sleep→sleepy、
/// 北京时间 15/16 点→drinking、其余→normal。接口失败回落本地时间判断，
/// 不阻塞首页。视频打包在本地，静音循环；切后台暂停，回前台恢复。
enum LiliAvatarAction { normal, eating, drinking, sleepy }

extension on LiliAvatarAction {
  String get videoAsset => 'assets/images/avatar/lili-$name.mp4';
  String get posterAsset => 'assets/images/avatar/lili-$name.webp';
}

LiliAvatarAction liliActionForStatus(String? status, int beijingHour) {
  switch (status) {
    case 'breakfast':
    case 'lunch':
    case 'dinner':
    case 'snack':
      return LiliAvatarAction.eating;
    case 'sleep':
      return LiliAvatarAction.sleepy;
    default:
      if (beijingHour == 15 || beijingHour == 16) {
        return LiliAvatarAction.drinking;
      }
      return LiliAvatarAction.normal;
  }
}

/// 接口不可用时的本地时间回落（北京时间）。
LiliAvatarAction liliActionForLocalTime(int beijingHour) {
  if (beijingHour >= 23 || beijingHour < 6) return LiliAvatarAction.sleepy;
  if (beijingHour == 15 || beijingHour == 16) {
    return LiliAvatarAction.drinking;
  }
  if (beijingHour == 7 ||
      beijingHour == 8 ||
      beijingHour == 12 ||
      beijingHour == 18 ||
      beijingHour == 19) {
    return LiliAvatarAction.eating;
  }
  return LiliAvatarAction.normal;
}

int _beijingHour() => DateTime.now().toUtc().add(const Duration(hours: 8)).hour;

class LiliAvatarHeader extends StatefulWidget {
  const LiliAvatarHeader({super.key, this.size = 132});

  /// 头像圆直径。首页用 132，我的页顶部磨砂展示卡用更紧凑的尺寸复用同一套
  /// 动态头像、状态接口与交叉淡化逻辑。
  final double size;

  @override
  State<LiliAvatarHeader> createState() => _LiliAvatarHeaderState();
}

class _LiliAvatarHeaderState extends State<LiliAvatarHeader>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  static const _statusUrl = 'https://lili.fsskystudio.com/api/lili-status';
  static const _refreshInterval = Duration(minutes: 5);
  static const _fadeDuration = Duration(milliseconds: 350);
  double get _size => widget.size;
  double get _scale => widget.size / 132.0;

  /// video_player 只带 Android 与 iOS/macOS（avfoundation）实现，pubspec.lock
  /// 里没有 Windows / Linux 插件；在那些平台不创建 VideoPlayerController，
  /// 只按状态切换本地静态海报（assets/images/avatar/lili-*.webp），
  /// 避免 MissingPluginException / UnimplementedError 打断首页。
  static bool get _videoSupported => system.isAndroid || system.isMacOS;

  LiliAvatarAction _action = LiliAvatarAction.normal;
  String _label = '';
  VideoPlayerController? _current;
  VideoPlayerController? _next;
  Timer? _timer;
  bool _foreground = true;
  bool _pageActive = true;
  bool _switching = false;
  LiliAvatarAction? _pendingAction;
  late final AnimationController _crossfade;

  /// 已交给 [_safeRelease] 释放过的控制器，保证同一个不会 pause/dispose 两次。
  final Set<VideoPlayerController> _released =
      <VideoPlayerController>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _crossfade = AnimationController(
      vsync: this,
      duration: _fadeDuration,
      value: 1,
    );
    _action = liliActionForLocalTime(_beijingHour());
    if (_videoSupported) {
      unawaited(_loadVideo(_action, initial: true));
    }
    unawaited(_refreshStatus());
    _timer = Timer.periodic(_refreshInterval, (_) {
      if (_foreground && _pageActive) unawaited(_refreshStatus());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _crossfade.dispose();
    final current = _current;
    final next = _next;
    _current = null;
    _next = null;
    if (current != null) unawaited(_safeRelease(current));
    if (next != null) unawaited(_safeRelease(next));
    super.dispose();
  }

  /// 同一个控制器只暂停、释放一次；dispose() 与延迟清理可能同时到。
  Future<void> _safeRelease(VideoPlayerController controller) async {
    if (!_released.add(controller)) return;
    try {
      await controller.pause();
    } catch (_) {}
    try {
      await controller.dispose();
    } catch (_) {}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _syncPlayback();
    if (_foreground && _pageActive) unawaited(_refreshStatus());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 我的页的 KeepScope 会让离屏页面继续活着：跟着 TickerMode 暂停/恢复。
    final active = TickerMode.of(context);
    if (active != _pageActive) {
      _pageActive = active;
      _syncPlayback();
      if (active && _foreground) unawaited(_refreshStatus());
    }
  }

  void _syncPlayback() {
    // 后台、息屏或页面不在前台时不解码，省电。
    if (_foreground && _pageActive) {
      _current?.play();
    } else {
      _current?.pause();
      _next?.pause();
    }
  }

  Future<VideoPlayerController> _makeController(LiliAvatarAction action) async {
    final controller = VideoPlayerController.asset(action.videoAsset);
    await controller.initialize();
    await controller.setLooping(true);
    await controller.setVolume(0);
    return controller;
  }

  /// 没有视频插件的平台（Windows / Linux）：只换静态海报图，不碰播放器。
  void _setAction(LiliAvatarAction action) {
    if (mounted && action != _action) {
      setState(() => _action = action);
    }
  }

  Future<void> _applyAction(LiliAvatarAction action) async {
    if (_videoSupported) {
      await _loadVideo(action);
    } else {
      _setAction(action);
    }
  }

  Future<void> _loadVideo(
    LiliAvatarAction action, {
    bool initial = false,
  }) async {
    if (!_videoSupported) {
      _setAction(action);
      return;
    }
    if (_switching) {
      // 上一次切换还没结束：记下最新目标，等结束后接着加载，不丢请求。
      if (!initial) _pendingAction = action;
      return;
    }
    _switching = true;
    try {
      final controller = await _makeController(action);
      if (!mounted) {
        await controller.dispose();
        return;
      }
      final old = _current;
      setState(() {
        _next = _current;
        _current = controller;
        _action = action;
      });
      if (_foreground && _pageActive) await controller.play();
      if (!mounted) return;
      if (old != null) {
        // 旧控制器留着做 350ms 交叉淡化，淡完再释放，避免黑屏闪烁。
        _crossfade.forward(from: 0);
        await Future<void>.delayed(_fadeDuration);
        if (!mounted) return; // dispose() 已经负责释放两个控制器
        if (_next == old) {
          setState(() => _next = null);
        }
        await _safeRelease(old);
      } else {
        _crossfade.value = 1;
      }
    } catch (_) {
      // 视频初始化失败时保留静态海报图，不阻塞首页。
    } finally {
      _switching = false;
      final pending = _pendingAction;
      _pendingAction = null;
      if (pending != null && pending != _action && mounted) {
        unawaited(_loadVideo(pending));
      }
    }
  }

  Future<void> _refreshStatus() async {
    try {
      final client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 3);
      try {
        final request = await client
            .getUrl(Uri.parse(_statusUrl))
            .timeout(const Duration(seconds: 3));
        final response = await request.close().timeout(
          const Duration(seconds: 3),
        );
        if (response.statusCode != 200) return;
        final body = await response
            .transform(utf8.decoder)
            .join()
            .timeout(const Duration(seconds: 3));
        final json = jsonDecode(body) as Map<String, dynamic>;
        final status = json['status'] as String?;
        final label = json['label'] as String? ?? '';
        if (!mounted) return;
        final action = liliActionForStatus(status, _beijingHour());
        setState(() => _label = label);
        if (action != _action) await _applyAction(action);
      } finally {
        client.close(force: true);
      }
    } catch (_) {
      // 接口失败：回落本地时间判断，文案留空不误报。
      if (!mounted) return;
      final action = liliActionForLocalTime(_beijingHour());
      if (action != _action) await _applyAction(action);
    }
  }

  Widget _videoLayer(VideoPlayerController? controller) {
    if (controller == null || !controller.value.isInitialized) {
      return const SizedBox.shrink();
    }
    return SizedBox(
      width: _size,
      height: _size,
      child: FittedBox(
        fit: BoxFit.cover,
        clipBehavior: Clip.hardEdge,
        child: SizedBox(
          width: controller.value.size.width,
          height: controller.value.size.height,
          child: VideoPlayer(controller),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // 顶部：柔光晕里的刻度环狸哩头像 + 玻璃状态胶囊。
    final scheme = context.colorScheme;
    final page = SurfaceLevel.page.colorOf(scheme);
    final ink = scheme.onSurface;
    final accent = scheme.primary;
    final glassTone = LiliGlassTone.of(context);
    final scale = _scale;
    final frame = _size + 34 * scale;
    final ring = _size + 12 * scale;
    final dotBox = math.max(16.0, 22 * scale);
    final dot = math.max(6.0, 8 * scale);
    final avatarEdge = math.max(2.0, 2.5 * scale);
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Column(
        children: [
          LiliHalo(
            size: _size + 92 * scale,
            intensity: 1.1,
            child: SizedBox(
              width: frame,
              height: frame,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CustomPaint(
                    size: Size.square(frame),
                    painter: _TickRingPainter(ink, accent),
                  ),
                  // 头像外的一圈磨砂玻璃托环。
                  Container(
                    width: ring,
                    height: ring,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Colors.white.withValues(
                            alpha: glassTone.dark ? 0.16 : 0.72,
                          ),
                          Colors.white.withValues(
                            alpha: glassTone.dark ? 0.05 : 0.32,
                          ),
                        ],
                      ),
                      border: Border.all(
                        color: glassTone.dark
                            ? Colors.white.withValues(alpha: 0.20)
                            : ink.withValues(alpha: 0.10),
                        width: 1,
                      ),
                      boxShadow: glassTone.monochrome || glassTone.pureBlack
                          ? null
                          : [
                              BoxShadow(
                                color: accent.withValues(
                                  alpha: glassTone.dark ? 0.24 : 0.16,
                                ),
                                blurRadius: 22,
                              ),
                            ],
                    ),
                  ),
                  Container(
                    width: _size,
                    height: _size,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: ink, width: avatarEdge),
                    ),
                    child: ClipOval(
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.asset(_action.posterAsset, fit: BoxFit.cover),
                          // 换源交叉淡化：旧画面 1→0，新画面 0→1。
                          AnimatedBuilder(
                            animation: _crossfade,
                            builder: (context, _) {
                              final t = Curves.easeInOut.transform(
                                _crossfade.value,
                              );
                              return Stack(
                                fit: StackFit.expand,
                                children: [
                                  if (_next != null)
                                    Opacity(
                                      opacity: 1 - t,
                                      child: _videoLayer(_next),
                                    ),
                                  Opacity(
                                    opacity: t,
                                    child: _videoLayer(_current),
                                  ),
                                ],
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    right: 12 * scale,
                    bottom: 12 * scale,
                    child: Container(
                      width: dotBox,
                      height: dotBox,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: page,
                        border: Border.all(
                          color: accent.withValues(
                            alpha: glassTone.monochrome ? 0.4 : 0.65,
                          ),
                          width: 1.4,
                        ),
                      ),
                      child: LiliGlowDot(
                        size: dot,
                        color: accent,
                        glow: !glassTone.pureBlack,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '\u2726',
                style: TextStyle(
                  fontSize: 12,
                  height: 1,
                  color: accent.withValues(alpha: 0.85),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                displayAppName,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.5,
                  color: ink,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '\u2726',
                style: TextStyle(
                  fontSize: 12,
                  height: 1,
                  color: accent.withValues(alpha: 0.85),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          LiliStatusBadge(
            label: _label.isEmpty ? '现在：狸哩在陪你' : '现在：$_label',
            color: accent,
            active: true,
            glow: !glassTone.pureBlack,
          ),
        ],
      ),
    );
  }
}

/// Double ring from the v3 mockup: solid outer circle, dashed tick ring
/// inside it. Ink on the page color, no fill; a colored theme lays a short
/// accent arc on the outer ring.
class _TickRingPainter extends CustomPainter {
  const _TickRingPainter(this.ink, this.accent);

  final Color ink;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final outer = size.width / 2 - 1;
    canvas.drawCircle(
      center,
      outer,
      Paint()
        ..color = ink.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
    if (accent != ink) {
      final rect = Rect.fromCircle(center: center, radius: outer);
      canvas.drawArc(
        rect,
        -math.pi / 2,
        math.pi * 0.42,
        false,
        Paint()
          ..color = accent.withValues(alpha: 0.32)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawArc(
        rect,
        -math.pi / 2,
        math.pi * 0.42,
        false,
        Paint()
          ..color = accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round,
      );
    }
    final tick = Paint()
      ..color = ink.withValues(alpha: 0.55)
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 60; i++) {
      final angle = i * math.pi / 30;
      final long = i % 5 == 0;
      final r1 = outer - (long ? 11 : 7);
      final r2 = outer - 3.5;
      canvas.drawLine(
        center + Offset(math.cos(angle) * r1, math.sin(angle) * r1),
        center + Offset(math.cos(angle) * r2, math.sin(angle) * r2),
        tick,
      );
    }
  }

  @override
  bool shouldRepaint(_TickRingPainter oldDelegate) =>
      oldDelegate.ink != ink || oldDelegate.accent != accent;
}
