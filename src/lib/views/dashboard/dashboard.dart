import 'dart:async';
import 'dart:math' as math;

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/core/service_probe.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/outbound_ip.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/providers/routed_probe.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/views/lili_tools_extra.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'widgets/lili_avatar.dart';
import 'widgets/outbound_mode.dart';
import 'widgets/proxy_groups.dart';

/// 页面跟着当前主题取色：墨白时是纯白 / 纯黑，选了狸色就带上主题色。
class _Ink {
  const _Ink(this.bg, this.fg, this.accent);

  factory _Ink.of(BuildContext context) {
    final scheme = context.colorScheme;
    return _Ink(
      SurfaceLevel.page.colorOf(scheme),
      scheme.onSurface,
      scheme.primary,
    );
  }

  final Color bg;
  final Color fg;

  /// 主题色；墨白主题里与墨色相同。
  final Color accent;

  Color get muted => fg.withValues(alpha: 0.55);
  Color get line => fg.withValues(alpha: 0.12);
}

class DashboardView extends ConsumerWidget {
  const DashboardView({super.key, this.platform});

  /// The host's platform when null. Kept for callers; the home layout is
  /// the same on every platform now.
  final SupportPlatform? platform;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ink = _Ink.of(context);
    // No Scaffold: its empty floating app bar and contentTopPadding would
    // each reserve the bar's height, leaving a blank band at the top.
    return LiliGlassBackdrop(
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: IntrinsicHeight(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        height: MediaQuery.paddingOf(context).top + 8,
                      ),
                      const _PageHeader(),
                      const LiliAvatarHeader(),
                      const Expanded(child: _ConnectZone()),
                      const _Sheet(),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PageHeader extends StatelessWidget {
  const _PageHeader();

  @override
  Widget build(BuildContext context) {
    final ink = _Ink.of(context);
    final tone = LiliGlassTone.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(26, 4, 26, 0),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  LiliGlowDot(
                    size: 6,
                    color: ink.accent,
                    glow: !tone.monochrome,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'LILI CLASH',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 4,
                      color: ink.fg,
                    ),
                  ),
                ],
              ),
              LiliGlassPill(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                child: Text(
                  'v${installedVersionName(globalState.packageInfo.version)}',
                  style: TextStyle(fontSize: 11, color: ink.muted),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(height: 1, color: ink.line),
          const SizedBox(height: 2),
          Container(height: 1, color: ink.line),
        ],
      ),
    );
  }
}

class _ConnectZone extends ConsumerStatefulWidget {
  const _ConnectZone();

  @override
  ConsumerState<_ConnectZone> createState() => _ConnectZoneState();
}

class _ConnectZoneState extends ConsumerState<_ConnectZone>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _spin;
  Timer? _connectTimer;
  bool _connecting = false;
  bool _foreground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _spin = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (!_foreground) {
      _spin.stop();
    } else if (mounted) {
      // 回前台重建一次，让 build 里的 animate 判断重新启动转动/呼吸动画。
      setState(() {});
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _connectTimer?.cancel();
    _spin.dispose();
    super.dispose();
  }

  void _tap(bool running) {
    setState(() => _connecting = true);
    _connectTimer?.cancel();
    _connectTimer = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) setState(() => _connecting = false);
    });
    ref.read(commonActionProvider.notifier).toggleRunning();
  }

  @override
  Widget build(BuildContext context) {
    final ink = _Ink.of(context);
    final running = ref.watch(isStartProvider);
    final suspended = running && ref.watch(servicePausedProvider);
    // Arc spins while connecting, breathes slowly while connected, and
    // rests when off or backgrounded so it costs no battery at rest.
    final animate = _foreground && (_connecting || (running && !suspended));
    if (animate && !_spin.isAnimating) {
      _spin.repeat();
    } else if (!animate && _spin.isAnimating) {
      _spin.stop();
    }
    final label = _connecting
        ? (running ? '连接中' : '断开中')
        : suspended
        ? '已暂停'
        : running
        ? '已连接'
        : '连接';
    final hint = _connecting
        ? '正在切换…'
        : suspended
        ? '已暂停 · 点按停止'
        : running
        ? '运行中 · 点按停止'
        : '未连接 · 点按启动';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Semantics(
            button: true,
            label: running ? '停止' : '启动',
            child: GestureDetector(
              onTap: () => _tap(running),
              child: AnimatedBuilder(
                animation: _spin,
                builder: (context, child) {
                  final t = _spin.value;
                  final breathe = running && !_connecting
                      ? 1 + 0.012 * math.sin(t * math.pi * 2)
                      : 1.0;
                  final active = running && !suspended;
                  return Transform.scale(
                    scale: breathe,
                    child: LiliHalo(
                      size: 276,
                      intensity: active ? 1.25 : 0.75,
                      child: LiliGlassCard(
                        width: 212,
                        height: 212,
                        borderRadius: BorderRadius.circular(999),
                        blur: 20,
                        padding: EdgeInsets.zero,
                        active: active,
                        glow: active,
                        accent: ink.accent,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            CustomPaint(
                              size: const Size.square(196),
                              painter: _GaugePainter(
                                ink: ink,
                                running: running && !suspended,
                                connecting: _connecting,
                                phase: t,
                              ),
                            ),
                            child!,
                          ],
                        ),
                      ),
                    ),
                  );
                },
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GlyphIcon(AppGlyphs.power, size: 40, color: ink.fg),
                    const SizedBox(height: 7),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      child: Text(
                        label,
                        key: ValueKey(label),
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 5,
                          color: ink.fg,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      running ? 'CONNECTED' : 'TAP TO CONNECT',
                      style: TextStyle(
                        fontSize: 9,
                        letterSpacing: 2.5,
                        color: ink.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: Text(
              hint,
              key: ValueKey(hint),
              style: TextStyle(fontSize: 13, color: ink.muted),
            ),
          ),
        ],
      ),
    );
  }
}

/// Gauge dial from the v3 mockup: tick ring, dashed concentric circle and
/// a progress arc. The arc rotates while connecting and sweeps gently
/// while connected; at rest it is a short static arc.
class _GaugePainter extends CustomPainter {
  const _GaugePainter({
    required this.ink,
    required this.running,
    required this.connecting,
    required this.phase,
  });

  final _Ink ink;
  final bool running;
  final bool connecting;
  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final outer = size.width / 2 - 2;
    final tick = Paint()
      ..color = ink.fg.withValues(alpha: 0.55)
      ..strokeWidth = 1.25
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 60; i++) {
      final angle = i * math.pi / 30;
      final long = i % 5 == 0;
      final r1 = outer - (long ? 12 : 7);
      canvas.drawLine(
        center + Offset(math.cos(angle) * r1, math.sin(angle) * r1),
        center +
            Offset(
              math.cos(angle) * (outer - 2),
              math.sin(angle) * (outer - 2),
            ),
        tick,
      );
    }
    // Dashed concentric circle.
    final dashR = outer - 24;
    final dash = Paint()
      ..color = ink.fg.withValues(alpha: 0.30)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    for (var i = 0; i < 48; i += 2) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: dashR),
        i * math.pi / 24,
        math.pi / 24,
        false,
        dash,
      );
    }
    // Inner solid circle the power glyph sits in.
    canvas.drawCircle(
      center,
      outer - 36,
      Paint()
        ..color = ink.fg.withValues(alpha: 0.9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = running ? 3.0 : 2.0,
    );
    // Progress arc between tick ring and dashed circle.
    final arcR = outer - 17;
    final sweep = connecting
        ? math.pi * 0.9
        : running
        ? math.pi * (1.25 + 0.18 * math.sin(phase * math.pi * 2))
        : math.pi * 0.35;
    final start = connecting ? phase * math.pi * 2 - math.pi / 2 : -math.pi / 2;
    final arcRect = Rect.fromCircle(center: center, radius: arcR);
    // 主题色柔和光晕（墨白时与墨色同色，只做柔边）。
    canvas.drawArc(
      arcRect,
      start,
      sweep,
      false,
      Paint()
        ..color = ink.accent.withValues(alpha: 0.24)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8.5
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawArc(
      arcRect,
      start,
      sweep,
      false,
      Paint()
        ..color = ink.accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_GaugePainter old) =>
      old.ink.fg != ink.fg ||
      old.ink.accent != ink.accent ||
      old.running != running ||
      old.connecting != connecting ||
      old.phase != phase;
}

class _Sheet extends ConsumerStatefulWidget {
  const _Sheet();

  @override
  ConsumerState<_Sheet> createState() => _SheetState();
}

class _SheetState extends ConsumerState<_Sheet> {
  late final OutboundIpProbe _probe;

  @override
  void initState() {
    super.initState();
    _probe = ref.read(outboundIpProbeProvider.notifier)..watch(routedOutbound);
  }

  @override
  void dispose() {
    _probe.unwatch(routedOutbound);
    super.dispose();
  }

  Group? _groupOf(Mode mode) {
    if (mode == Mode.direct) return null;
    final groups = ref.watch(groupsProvider);
    if (groups.isEmpty) return null;
    final preferred = mode == Mode.global
        ? 'GLOBAL'
        : ref.watch(
            currentProfileProvider.select(
              (profile) => profile?.currentGroupName,
            ),
          );
    return groups.getGroup(preferred ?? '') ??
        groups.where((group) => group.hidden != true).firstOrNull ??
        groups.first;
  }

  @override
  Widget build(BuildContext context) {
    final ink = _Ink.of(context);
    final entry = ref.watch(
      outboundIpProbeProvider.select((state) => state.entryOf(routedOutbound)),
    );
    final ipInfo = entry.value;
    final probing = entry.phase == ProbePhase.probing;
    final failed = entry.phase == ProbePhase.failed && ipInfo == null;
    final mode = ref.watch(
      patchClashConfigProvider.select((state) => state.mode),
    );
    final group = _groupOf(mode);
    final selected = group == null
        ? null
        : ref.watch(selectedProxyNameProvider(group.name));
    final delay = group == null
        ? null
        : ref.watch(
            delayProvider(proxyName: group.name, testUrl: group.testUrl),
          );
    final latest = ref.watch(trafficsProvider).list.safeLast(const Traffic());
    final nodeName = mode == Mode.direct
        ? '直连'
        : (selected == null || selected.isEmpty)
        ? (group?.name ?? '—')
        : selected;
    return LiliGlassCard(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(34)),
      blur: 24,
      padding: EdgeInsets.zero,
      child: Padding(
        padding: EdgeInsets.fromLTRB(26, 14, 26, 40 + context.bottomInset),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 5,
                decoration: BoxDecoration(
                  color: ink.fg.withValues(alpha: 0.28),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              spacing: 10,
              children: [
                _Metric(
                  value: ipInfo?.countryCode.isNotEmpty == true
                      ? ipInfo!.countryCode
                      : probing
                      ? '…'
                      : '—',
                  label: '出口 EXIT',
                ),
                _Metric(
                  value: delay == null || delay < 0 ? '—' : '$delay',
                  unit: delay == null || delay < 0 ? null : 'ms',
                  label: '延迟 DELAY',
                ),
                _Metric(
                  value: latest.down.traffic.value,
                  unit: '${latest.down.traffic.unit}/s',
                  label: '速度 SPEED',
                ),
              ],
            ),
            const SizedBox(height: 10),
            LiliGlassCard(
              borderRadius: BorderRadius.circular(16),
              blur: 12,
              shadow: false,
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: _SpeedSparkline(ink: ink),
            ),
            const SizedBox(height: 18),
            Container(height: 1, color: ink.line),
            const SizedBox(height: 4),
            LiliGlassCard(
              borderRadius: BorderRadius.circular(22),
              blur: 14,
              shadow: false,
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
              onTap: group == null
                  ? null
                  : () => showProxiesSheet(context, groupName: group.name),
              child: Row(
                children: [
                  _RegionBadge(name: nodeName, ink: ink),
                  const SizedBox(width: 10),
                  Text(
                    '当前节点  ',
                    style: TextStyle(fontSize: 13, color: ink.muted),
                  ),
                  Expanded(
                    child: Text(
                      nodeName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: ink.fg,
                      ),
                    ),
                  ),
                  if (group != null)
                    LiliGlassPill(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      child: Text(
                        '换一个 ›',
                        style: TextStyle(fontSize: 12, color: ink.muted),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.center,
              child: LiliGlassPill(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 6,
                ),
                onTap: () => _probe.refresh(const [routedOutbound]),
                child: Text(
                  failed
                      ? '出口 IP 获取失败 · 点按重试'
                      : '出口 IP ${ipInfo?.ip ?? (probing ? '查询中…' : '—')} · 点按刷新',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, color: ink.muted),
                ),
              ),
            ),
            const SizedBox(height: 14),
            _ModeSeg(mode: mode),
            const SizedBox(height: 14),
            LiliGlassCard(
              borderRadius: BorderRadius.circular(16),
              blur: 12,
              shadow: false,
              padding: const EdgeInsets.symmetric(vertical: 12),
              onTap: () => unawaited(showLiliRescue()),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  GlyphIcon(AppGlyphs.bolt, size: 16, color: ink.muted),
                  const SizedBox(width: 7),
                  Text(
                    '断网急救',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: ink.muted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.value, required this.label, this.unit});

  final String value;
  final String? unit;
  final String label;

  @override
  Widget build(BuildContext context) {
    final ink = _Ink.of(context);
    return Expanded(
      child: LiliGlassCard(
        borderRadius: BorderRadius.circular(18),
        blur: 12,
        shadow: false,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        child: Column(
          children: [
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: value,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: ink.fg,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  if (unit != null)
                    TextSpan(
                      text: ' $unit',
                      style: TextStyle(fontSize: 11, color: ink.muted),
                    ),
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 3),
            Text(label, style: TextStyle(fontSize: 11, color: ink.muted)),
          ],
        ),
      ),
    );
  }
}

class _SpeedSparkline extends ConsumerWidget {
  const _SpeedSparkline({required this.ink});

  final _Ink ink;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(trafficsProvider).list;
    final values = [for (final t in list) t.down.toDouble()];
    return SizedBox(
      height: 30,
      child: CustomPaint(
        size: Size.infinite,
        painter: _SparklinePainter(values, ink),
      ),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  const _SparklinePainter(this.values, this.ink);

  final List<double> values;
  final _Ink ink;

  @override
  void paint(Canvas canvas, Size size) {
    final base = Paint()
      ..color = ink.fg.withValues(alpha: 0.35)
      ..strokeWidth = 1;
    for (double x = 0; x < size.width; x += 10) {
      canvas.drawLine(
        Offset(x, size.height - 1),
        Offset(math.min(x + 5, size.width), size.height - 1),
        base,
      );
    }
    if (values.length < 2) return;
    final peak = values.reduce(math.max);
    if (peak <= 0) return;
    final path = Path();
    for (var i = 0; i < values.length; i++) {
      final x = size.width * i / (values.length - 1);
      final y = size.height - 3 - (size.height - 8) * values[i] / peak;
      i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = ink.fg
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_SparklinePainter old) =>
      old.values.length != values.length ||
      (values.isNotEmpty && old.values.lastOrNull != values.last) ||
      old.ink.fg != ink.fg;
}

class _RegionBadge extends StatelessWidget {
  const _RegionBadge({required this.name, required this.ink});

  final String name;
  final _Ink ink;

  String get _code {
    // Flag emoji: two regional indicators map back to the country code.
    final runes = name.runes.toList();
    for (var i = 0; i + 1 < runes.length; i++) {
      final a = runes[i], b = runes[i + 1];
      if (a >= 0x1F1E6 && a <= 0x1F1FF && b >= 0x1F1E6 && b <= 0x1F1FF) {
        return String.fromCharCodes([a - 0x1F1E6 + 65, b - 0x1F1E6 + 65]);
      }
    }
    final match = RegExp(r'\b[A-Z]{2}\b').firstMatch(name.toUpperCase());
    if (match != null) return match.group(0)!;
    return name.isEmpty ? '—' : name.characters.first;
  }

  @override
  Widget build(BuildContext context) {
    final tone = LiliGlassTone.of(context);
    final glass = tone.dark
        ? Colors.white.withValues(alpha: 0.12)
        : Colors.white.withValues(alpha: 0.62);
    return Container(
      width: 34,
      height: 34,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: glass,
        border: Border.all(
          color: (tone.monochrome ? ink.fg : ink.accent).withValues(
            alpha: tone.monochrome ? 0.5 : 0.6,
          ),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: ink.accent.withValues(
              alpha: tone.monochrome ? 0.10 : (tone.dark ? 0.28 : 0.18),
            ),
            blurRadius: 12,
          ),
        ],
      ),
      child: Text(
        _code,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.5,
          color: ink.fg,
        ),
      ),
    );
  }
}

class _ModeSeg extends ConsumerWidget {
  const _ModeSeg({required this.mode});

  final Mode mode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ink = _Ink.of(context);
    final tone = LiliGlassTone.of(context);
    final noProfile = ref.watch(
      currentProfileProvider.select((profile) => profile == null),
    );
    if (noProfile) {
      return Text(
        context.appLocalizations.noProfileDirect,
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 13, color: ink.muted),
      );
    }
    final index = Mode.values.indexOf(mode);
    final activeColor = tone.monochrome ? ink.fg : ink.accent;
    return LiliGlassCard(
      borderRadius: BorderRadius.circular(999),
      blur: 14,
      shadow: false,
      padding: const EdgeInsets.all(4),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final cell = constraints.maxWidth / Mode.values.length;
          return Stack(
            children: [
              // Sliding pill indicator follows the selected mode.
              AnimatedPositioned(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                left: cell * index,
                top: 0,
                bottom: 0,
                width: cell,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        activeColor.withValues(
                          alpha: tone.monochrome
                              ? (tone.dark ? 0.18 : 0.10)
                              : (tone.dark ? 0.26 : 0.15),
                        ),
                        activeColor.withValues(
                          alpha: tone.monochrome
                              ? (tone.dark ? 0.10 : 0.05)
                              : (tone.dark ? 0.13 : 0.08),
                        ),
                      ],
                    ),
                    border: Border.all(
                      color: activeColor.withValues(
                        alpha: tone.monochrome
                            ? 0.24
                            : (tone.dark ? 0.55 : 0.35),
                      ),
                      width: 1,
                    ),
                    boxShadow: tone.monochrome
                        ? null
                        : [
                            BoxShadow(
                              color: activeColor.withValues(
                                alpha: tone.dark ? 0.24 : 0.14,
                              ),
                              blurRadius: 14,
                            ),
                          ],
                  ),
                ),
              ),
              Row(
                children: [
                  for (final item in Mode.values)
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => changeOutboundMode(ref, item),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          child: AnimatedDefaultTextStyle(
                            duration: const Duration(milliseconds: 220),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: item == mode
                                  ? FontWeight.w800
                                  : FontWeight.w400,
                              color: item == mode ? ink.fg : ink.muted,
                            ),
                            child: Text(
                              item.label,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}
