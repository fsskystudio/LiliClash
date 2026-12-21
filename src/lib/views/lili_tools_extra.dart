import 'dart:async';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 狸哩clash 附加工具：局域网共享、断网急救、报错抽屉。
/// 纯白全白 / 纯黑全黑，只描边不填色（二维码除外，扫码需要白底）。

class _Ink {
  const _Ink(this.bg, this.fg);

  factory _Ink.of(BuildContext context) {
    final scheme = context.colorScheme;
    return _Ink(SurfaceLevel.page.colorOf(scheme), scheme.onSurface);
  }

  final Color bg;
  final Color fg;

  Color get muted => fg.withValues(alpha: 0.55);
  Color get line => fg.withValues(alpha: 0.35);
  Color get faint => fg.withValues(alpha: 0.12);
}

Future<void> _copy(BuildContext context, String text, String tip) async {
  await Clipboard.setData(ClipboardData(text: text));
  if (context.mounted) {
    dialogs.showBanner(tip, level: BannerLevel.success);
  }
}

class _OutlineButton extends StatelessWidget {
  const _OutlineButton({
    required this.label,
    this.glyph,
    this.onTap,
    this.strong = false,
  });

  final String label;
  final Glyph? glyph;
  final VoidCallback? onTap;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final ink = _Ink.of(context);
    final tone = LiliGlassTone.of(context);
    final enabled = onTap != null;
    final color = enabled ? ink.fg : ink.muted;
    final accent = strong && enabled
        ? (tone.monochrome ? ink.fg : tone.accent)
        : null;
    return LiliGlassCard(
      borderRadius: BorderRadius.circular(16),
      blur: 14,
      active: strong && enabled,
      glow: strong && enabled,
      accent: tone.accent,
      shadow: false,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      onTap: onTap,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (glyph != null) ...[
            GlyphIcon(glyph!, size: 17, color: accent ?? color),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14,
                fontWeight: strong ? FontWeight.w800 : FontWeight.w600,
                color: accent ?? color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 描边开关：关=空心轨道+空心钮，开=实心钮靠右。不用系统彩色开关。
class _OutlineSwitch extends StatelessWidget {
  const _OutlineSwitch({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final ink = _Ink.of(context);
    final tone = LiliGlassTone.of(context);
    final accent = tone.monochrome ? ink.fg : tone.accent;
    return Semantics(
      toggled: value,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onChanged(!value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          width: 52,
          height: 30,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            gradient: LinearGradient(
              colors: value
                  ? [
                      accent.withValues(alpha: 0.30),
                      accent.withValues(alpha: 0.16),
                    ]
                  : [
                      Colors.white.withValues(alpha: tone.dark ? 0.08 : 0.55),
                      Colors.white.withValues(alpha: tone.dark ? 0.04 : 0.35),
                    ],
            ),
            border: Border.all(
              color: value
                  ? accent.withValues(alpha: 0.65)
                  : ink.fg.withValues(alpha: 0.30),
              width: 1.2,
            ),
            boxShadow: value && !tone.monochrome
                ? [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.30),
                      blurRadius: 12,
                    ),
                  ]
                : null,
          ),
          child: AnimatedAlign(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            alignment: value ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: value ? accent : Colors.white.withValues(alpha: tone.dark ? 0.22 : 0.9),
                border: Border.all(
                  color: value
                      ? accent
                      : ink.fg.withValues(alpha: 0.45),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.18),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Widget _pageBody(BuildContext context, List<Widget> children) {
  return Builder(
    builder: (context) => ListView(
      padding: context.listInsets.page(
        // 这些页首屏都是卡片而不是分组标题，用 contentTopPadding 免得被
        // 浮动标题栏压住。
        top: context.contentTopPadding,
        bottom: 20 + context.bottomInset,
      ),
      children: children,
    ),
  );
}

Text _hint(_Ink ink, String text) =>
    Text(text, style: TextStyle(fontSize: 13, height: 1.55, color: ink.muted));

// ---------------------------------------------------------------------------
// 1) 局域网共享
// ---------------------------------------------------------------------------

class LiliLanShareView extends ConsumerStatefulWidget {
  const LiliLanShareView({super.key});

  @override
  ConsumerState<LiliLanShareView> createState() => _LiliLanShareViewState();
}

class _LiliLanShareViewState extends ConsumerState<LiliLanShareView> {
  @override
  void initState() {
    super.initState();
    unawaited(ref.read(systemActionProvider.notifier).updateLocalIp());
  }

  Future<void> _setAllowLan(bool value) async {
    // 新系统（Android 16+）监听本地网络需要用户授权，先要到许可再开共享。
    // 桌面端（Windows / macOS / Linux）没有这一权限，跳过 Android 专用申请。
    if (value && system.isAndroid) {
      final systemAction = ref.read(systemActionProvider.notifier);
      final granted = await systemAction.requestLocalNetworkPermission();
      if (!mounted) return;
      if (!granted) {
        final res = await dialogs.showMessage(
          title: '需要本地网络权限',
          message: const TextSpan(
            text: '开启局域网共享需要允许访问本地网络。到系统设置里打开权限后再试。',
          ),
          confirmText: '去设置',
          cancelText: '取消',
        );
        if (res == true) {
          await systemAction.openAppSettings();
        }
        return;
      }
    }
    // 与通用设置页 / 首页内网卡同一条路：改 patchClashConfig，
    // core_manager 监听 updateParams 自动 debounce 下发内核 apply，
    // 不需要重启内核。
    ref
        .read(patchClashConfigProvider.notifier)
        .update((state) => state.copyWith(allowLan: value));
    dialogs.showBanner(
      value ? '已开启，正在应用到内核' : '已关闭，正在应用到内核',
      level: BannerLevel.success,
    );
  }

  @override
  Widget build(BuildContext context) {
    final ink = _Ink.of(context);
    final isDesktop = system.isDesktop;
    final device = isDesktop ? '电脑' : '手机';
    final allowLan = ref.watch(
      patchClashConfigProvider.select((state) => state.allowLan),
    );
    final port = ref.watch(
      patchClashConfigProvider.select((state) => state.mixedPort),
    );
    final localIp = ref.watch(localIpProvider);
    final hasIp = localIp != null && localIp.isNotEmpty;
    final address = hasIp ? '$localIp:$port' : null;
    final qrData = hasIp ? 'http://$localIp:$port' : null;
    return LiliGlassBackdrop(
      child: Scaffold(
        title: '局域网共享',
        backgroundColor: Colors.transparent,
        body: _pageBody(context, [
          LiliGlassCard(
            borderRadius: BorderRadius.circular(22),
            blur: 16,
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '允许局域网连接',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: ink.fg,
                        ),
                      ),
                      const SizedBox(height: 4),
                      _hint(
                        ink,
                        allowLan
                            ? '开着：同一 Wi-Fi 下的设备能用这台${device}的代理'
                            : '关着：只有这台${device}自己能用（默认）',
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                _OutlineSwitch(
                  value: allowLan,
                  onChanged: (value) => unawaited(_setAllowLan(value)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          Text(
            '这台${device}的地址',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
              color: ink.muted,
            ),
          ),
          const SizedBox(height: 8),
          LiliGlassCard(
            borderRadius: BorderRadius.circular(24),
            blur: 16,
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  address ?? (localIp == null ? '正在读取…' : '没读到局域网 IP'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                    color: ink.fg,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  hasIp ? 'IP $localIp · 端口 $port（混合端口）' : '先连上 Wi-Fi 再回来看看',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: ink.muted),
                ),
                if (qrData != null) ...[
                  const SizedBox(height: 18),
                  Center(child: QrCodeView(data: qrData, size: 196)),
                  const SizedBox(height: 8),
                  Text(
                    qrData,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: ink.muted),
                  ),
                ],
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: _OutlineButton(
                        label: '复制 IP:端口',
                        glyph: AppGlyphs.copy,
                        onTap: address == null
                            ? null
                            : () => unawaited(
                                _copy(context, address, '已复制 $address'),
                              ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _OutlineButton(
                        label: '刷新 IP',
                        glyph: AppGlyphs.refresh,
                        onTap: () => unawaited(
                          ref
                              .read(systemActionProvider.notifier)
                              .updateLocalIp(),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          _hint(
            ink,
            allowLan
                ? '用法：另一台设备连同一个 Wi-Fi，在它的 Wi-Fi 代理设置里填上面的 IP 和端口，'
                      '就能借这台${device}的节点上网。${isDesktop ? '电脑休眠' : '手机息屏'}、切网或关掉开关，共享就停。'
                      '用完记得关：开着的时候，同网络里任何设备都能连进来。'
                : '打开开关后，同一 Wi-Fi 下的电脑、平板、电视可以填这台${device}的 IP:端口，'
                      '借狸哩的节点上网。开关改动会自动应用到内核，不用重启。',
          ),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 2) 假死急救（断网急救）
// ---------------------------------------------------------------------------

enum _StepState { pending, running, done, failed, skipped }

class _RescueStep {
  _RescueStep(this.label);

  final String label;
  _StepState state = _StepState.pending;
  String? detail;
}

bool _rescueOpen = false;

/// 打开急救面板。已开着时重复调用直接忽略，防重复点击叠面板。
Future<void> showLiliRescue() async {
  if (_rescueOpen) return;
  _rescueOpen = true;
  try {
    await dialogs.showCommonDialog<void>(
      dismissible: false,
      child: const _RescueDialog(),
    );
  } finally {
    _rescueOpen = false;
  }
}

class _RescueDialog extends ConsumerStatefulWidget {
  const _RescueDialog();

  @override
  ConsumerState<_RescueDialog> createState() => _RescueDialogState();
}

class _RescueDialogState extends ConsumerState<_RescueDialog> {
  final _steps = <_RescueStep>[
    _RescueStep('断开所有旧连接'),
    _RescueStep('清 DNS 缓存'),
    _RescueStep('重启内核'),
    _RescueStep('恢复当前节点'),
  ];
  bool _running = false;
  bool _finished = false;
  String? _summary;

  Future<void> _runStep(
    int index,
    Future<String?> Function() action, {
    Duration timeout = const Duration(seconds: 12),
  }) async {
    final step = _steps[index];
    setState(() => step.state = _StepState.running);
    try {
      final detail = await action().timeout(timeout);
      if (!mounted) return;
      setState(() {
        step.state = _StepState.done;
        step.detail = detail;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        step.state = _StepState.failed;
        step.detail = error is TimeoutException ? '超时没响应' : '$error';
      });
    }
  }

  Future<void> _run() async {
    if (_running) return;
    setState(() {
      _running = true;
      _finished = false;
      _summary = null;
      for (final step in _steps) {
        step.state = _StepState.pending;
        step.detail = null;
      }
    });
    final api = ref.read(coreHandlerProvider).api;
    // 前两步失败也继续：内核假死时它们本来就可能没响应，
    // 真正的救命步是重启内核，不能因为前面失败就停。
    await _runStep(0, () async {
      await api.closeConnections();
      return null;
    });
    await _runStep(1, () async {
      await api.clearDnsCache();
      return null;
    });
    var restarted = false;
    await _runStep(2, () async {
      restarted = await ref.read(coreActionProvider.notifier).restartCore();
      if (!restarted) {
        throw StateError('重启没成功，可能被更新的操作顶掉了');
      }
      return null;
    }, timeout: const Duration(seconds: 90));
    await _runStep(3, () async {
      // 重启走 setup apply，选中节点（selectedMap）随配置一起重新下发，
      // 这里核对当前选中还在不在，并报出节点名。
      final mode = ref.read(patchClashConfigProvider).mode;
      if (mode == Mode.direct) return '直连模式，不用恢复节点';
      final groupName = mode == Mode.global
          ? 'GLOBAL'
          : ref.read(currentProfileProvider)?.currentGroupName;
      if (groupName == null || groupName.isEmpty) {
        return restarted ? '没有当前分组，节点按配置恢复' : '内核没起来，节点待恢复';
      }
      final selected = ref.read(selectedProxyNameProvider(groupName));
      if (selected == null || selected.isEmpty) {
        return '分组「$groupName」暂无选中，内核会按默认走';
      }
      return '还是「$selected」';
    });
    if (!mounted) return;
    final failed = _steps.where((s) => s.state == _StepState.failed).toList();
    setState(() {
      _running = false;
      _finished = true;
      _summary = failed.isEmpty
          ? '急救完成，试试能不能上网了。'
          : '有 ${failed.length} 步没成功（${failed.map((s) => s.label).join('、')}）。'
                '还不行的话，关掉代理开关再打开，或换个节点试试。';
    });
  }

  Widget _stepRow(_Ink ink, _RescueStep step) {
    final (mark, color) = switch (step.state) {
      _StepState.pending => ('○', ink.muted),
      _StepState.running => ('◌', ink.fg),
      _StepState.done => ('✓', ink.fg),
      _StepState.failed => ('✕', ink.fg),
      _StepState.skipped => ('–', ink.muted),
    };
    final status = switch (step.state) {
      _StepState.pending => '待执行',
      _StepState.running => '执行中…',
      _StepState.done => step.detail ?? '完成',
      _StepState.failed => '失败：${step.detail ?? '未知错误'}',
      _StepState.skipped => '跳过',
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 26,
            child: Text(
              mark,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  step.label,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: step.state == _StepState.pending
                        ? ink.muted
                        : ink.fg,
                  ),
                ),
                Text(
                  status,
                  style: TextStyle(fontSize: 12.5, color: ink.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ink = _Ink.of(context);
    return LiliGlassCard(
      margin: const EdgeInsets.symmetric(horizontal: 22),
      borderRadius: BorderRadius.circular(26),
      blur: 20,
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '断网急救',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: ink.fg,
            ),
          ),
          const SizedBox(height: 6),
          _hint(ink, '代理开着却上不了网时用：断旧连接、清 DNS、重启内核，节点保持不变。'),
          const SizedBox(height: 10),
          Container(height: 1, color: ink.faint),
          for (final step in _steps) _stepRow(ink, step),
          Container(height: 1, color: ink.faint),
          if (_summary != null) ...[
            const SizedBox(height: 12),
            Text(
              _summary!,
              style: TextStyle(fontSize: 13.5, height: 1.5, color: ink.fg),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _OutlineButton(
                  label: _running ? '急救中…' : (_finished ? '再来一次' : '开始急救'),
                  glyph: AppGlyphs.bolt,
                  strong: true,
                  onTap: _running ? null : () => unawaited(_run()),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _OutlineButton(
                  label: '关闭',
                  onTap: _running ? null : () => Navigator.of(context).pop(),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 3) 极简报错抽屉
// ---------------------------------------------------------------------------

enum _ErrorKind { timeout, dns, refused, rule, other }

extension on _ErrorKind {
  String get label => switch (this) {
    _ErrorKind.timeout => '超时',
    _ErrorKind.dns => 'DNS失败',
    _ErrorKind.refused => '连接被拒',
    _ErrorKind.rule => '规则命中',
    _ErrorKind.other => '其他',
  };
}

_ErrorKind _classify(Log log) {
  final text = log.payload.toLowerCase();
  final isProblemLevel =
      log.logLevel == LogLevel.error || log.logLevel == LogLevel.warning;
  // 只看明确的失败措辞；裸的 dns/resolve/rule 在正常 info 日志里
  // 随处可见（DNS 解析、规则命中），会把抽屉刷爆。
  if (text.contains('no such host') ||
      text.contains('server misbehaving') ||
      text.contains('resolve failed') ||
      text.contains('failed to resolve') ||
      text.contains('could not resolve') ||
      text.contains('dns failed') ||
      text.contains('dns error') ||
      (isProblemLevel &&
          (text.contains('dns') || text.contains('resolve')))) {
    return _ErrorKind.dns;
  }
  if (text.contains('timeout') ||
      text.contains('timed out') ||
      text.contains('deadline exceeded')) {
    return _ErrorKind.timeout;
  }
  if (text.contains('connection refused') ||
      text.contains('actively refused') ||
      text.contains('refused')) {
    return _ErrorKind.refused;
  }
  if (isProblemLevel &&
      (text.contains('rule') ||
          text.contains('match ') ||
          text.contains('matched'))) {
    return _ErrorKind.rule;
  }
  return _ErrorKind.other;
}

bool _isDrawerLog(Log log) {
  final level = log.logLevel;
  if (level == LogLevel.error || level == LogLevel.warning) {
    return true;
  }
  if (level != LogLevel.info) return false;
  // 普通 info 日志（规则命中、DNS 解析等）不进报错抽屉；只有带明确
  // 失败措辞的 info 才算。
  final text = log.payload.toLowerCase();
  final hasFailureWord =
      text.contains('fail') ||
      text.contains('error') ||
      text.contains('timeout') ||
      text.contains('timed out') ||
      text.contains('deadline exceeded') ||
      text.contains('refused') ||
      text.contains('no such host') ||
      text.contains('server misbehaving');
  return hasFailureWord && _classify(log) != _ErrorKind.other;
}

String _timeOf(Log log) {
  final space = log.dateTime.lastIndexOf(' ');
  return space < 0 ? log.dateTime : log.dateTime.substring(space + 1);
}

class LiliErrorDrawerView extends ConsumerWidget {
  const LiliErrorDrawerView({super.key, this.embedded = false});

  /// Inside the requests/logs hub the hub owns the app bar.
  final bool embedded;

  static const _maxShown = 50;

  Future<void> _clear(BuildContext context, WidgetRef ref) async {
    final agreed = await dialogs.showMessage(
      title: '清空报错抽屉',
      message: const TextSpan(text: '日志会全部清掉（包括完整日志页里的），确定吗？'),
      confirmText: '清空',
      destructive: true,
    );
    if (agreed != true) return;
    // 与 setup 里重置日志同一写法。
    ref.read(logsProvider.notifier).value = FixedList(maxLogsLength);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ink = _Ink.of(context);
    // 只订 revision，日志刷屏时也只重建这一页的 50 条上限列表。
    ref.watch(logsProvider.select((state) => state.revision));
    final all = ref.read(logsProvider).list;
    final entries = <({Log log, _ErrorKind kind})>[];
    for (final log in all.reversed) {
      if (!_isDrawerLog(log)) continue;
      entries.add((log: log, kind: _classify(log)));
      if (entries.length >= _maxShown) break;
    }
    final body = _pageBody(context, [
      Row(
        children: [
          Expanded(
            child: _OutlineButton(
              label: '复制全部',
              glyph: AppGlyphs.copy,
              onTap: entries.isEmpty
                  ? null
                  : () => unawaited(
                      _copy(
                        context,
                        entries
                            .map(
                              (e) =>
                                  '[${e.log.dateTime}] [${e.kind.label}] '
                                  '${e.log.payload}',
                            )
                            .join('\n'),
                        '已复制 ${entries.length} 条',
                      ),
                    ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _OutlineButton(
              label: '清空',
              glyph: AppGlyphs.broom,
              onTap: all.isEmpty ? null : () => unawaited(_clear(context, ref)),
            ),
          ),
        ],
      ),
      const SizedBox(height: 14),
      _hint(
        ink,
        entries.isEmpty
            ? '最近没有报错。超时、DNS 失败、连接被拒和规则命中会出现在这里，最新在最上面，最多 50 条。'
            : '最新在最上面，最多显示 $_maxShown 条。规则命中要日志等级调到 info 才看得到（通用设置里）。',
      ),
      const SizedBox(height: 10),
      if (entries.isEmpty)
        LiliGlassCard(
          borderRadius: BorderRadius.circular(20),
          blur: 14,
          padding: const EdgeInsets.symmetric(vertical: 34),
          child: Text(
            '干干净净，没报错',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15, color: ink.muted),
          ),
        )
      else
        for (final entry in entries) ...[
          LiliGlassCard(
            borderRadius: BorderRadius.circular(18),
            blur: 14,
            shadow: false,
            padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    LiliGlassPill(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      blur: 8,
                      child: Text(
                        entry.kind.label,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: ink.fg,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _timeOf(entry.log),
                      style: TextStyle(fontSize: 12, color: ink.muted),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      entry.log.logLevel.name.toUpperCase(),
                      style: TextStyle(fontSize: 11, color: ink.muted),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                SelectableText(
                  entry.log.payload,
                  style: TextStyle(fontSize: 12.5, height: 1.45, color: ink.fg),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
    ]);
    if (embedded) return body;
    return LiliGlassBackdrop(
      child: Scaffold(
        title: '报错抽屉',
        backgroundColor: Colors.transparent,
        body: body,
      ),
    );
  }
}
