import 'dart:async';
import 'dart:io';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/common/lili_subscription_watch.dart';
import 'package:fl_clash/common/lili_trusted_wifi.dart';
import 'package:fl_clash/core/desktop/privilege.dart';
import 'package:fl_clash/plugins/wifi_ssid.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/views/about.dart';
import 'package:fl_clash/views/access.dart';
import 'package:fl_clash/views/backup_and_restore.dart';
import 'package:fl_clash/views/config/general.dart';
import 'package:fl_clash/views/hotkey.dart';
import 'package:fl_clash/views/lili_boost.dart';
import 'package:fl_clash/views/lili_requests_logs.dart';
import 'package:fl_clash/views/lili_tools_extra.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' show dirname, join;
import 'package:shared_preferences/shared_preferences.dart';

import 'config/advanced.dart';
import 'dashboard/widgets/lili_avatar.dart';
import 'developer.dart';
import 'disclaimer.dart';
import 'theme.dart';

Color _muted(BuildContext context) =>
    context.colorScheme.onSurface.withValues(alpha: 0.55);

Text _rowTitle(BuildContext context, String label) => Text(
  label,
  maxLines: 1,
  overflow: TextOverflow.ellipsis,
  style: AppTextStyle.callout.of(context).copyWith(fontWeight: FontWeight.w600),
);

Widget _rowValue(BuildContext context, String value) => Text(
  value,
  maxLines: 1,
  style: AppTextStyle.subheadline.of(context).copyWith(color: _muted(context)),
);

Text _rowSubtitle(BuildContext context, String label) => Text(
  label,
  maxLines: 1,
  overflow: TextOverflow.ellipsis,
  style: AppTextStyle.footnote.of(context).copyWith(color: _muted(context)),
);

Widget _chevronTrailing(BuildContext context, [String? value]) => Row(
  mainAxisSize: MainAxisSize.min,
  spacing: 6,
  children: [
    if (value != null) _rowValue(context, value),
    GlyphIcon(AppGlyphs.chevronForward, size: 20, color: _muted(context)),
  ],
);

class _IconBox extends StatelessWidget {
  const _IconBox(this.glyph);

  final Glyph glyph;

  @override
  Widget build(BuildContext context) {
    return LiliGlassIconBadge(
      glyph: glyph,
      size: 36,
      iconSize: 19,
      radius: 12,
    );
  }
}

const _rowPadding = EdgeInsets.symmetric(horizontal: 2);
const _rowHeight = 72.0;

Widget _openRow(
  BuildContext context, {
  required Glyph glyph,
  required String label,
  String? value,
  String? subtitle,
  required Widget page,
  bool forceFull = true,
}) {
  return ListItem.open(
    leading: _IconBox(glyph),
    title: _rowTitle(context, label),
    subtitle: subtitle == null ? null : _rowSubtitle(context, subtitle),
    trailing: _chevronTrailing(context, value),
    padding: _rowPadding,
    minTileHeight: _rowHeight,
    forceFull: forceFull,
    widget: page,
  );
}

/// Bento 快捷磁贴点按后按与列表行相同的整页方式打开二级页。
Future<void> _openToolPage(BuildContext context, Widget page) async {
  await showNestedExtend<dynamic>(
    context,
    props: const ExtendProps(forceFull: true),
    builder: (_) => page,
  );
}

class ToolsView extends ConsumerStatefulWidget {
  const ToolsView({super.key});

  @override
  ConsumerState<ToolsView> createState() => _ToolViewState();
}

class _ToolViewState extends ConsumerState<ToolsView> {
  late final ScrollController _controller;

  @override
  void initState() {
    super.initState();
    _controller = sheetScrollController(context);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.appLocalizations;
    final items = <Widget>[
      const SizedBox(height: 2),
      const _MeHeader(),
      const SizedBox(height: 16),
      const _BentoGrid(),
      const SizedBox(height: 26),
      const _SectionHeader('外观与守护'),
      const SizedBox(height: 10),
      _GlassGroup(
        children: [
          const _ThemeModeRow(),
          // 通知栏快捷开关与可信 Wi-Fi（读当前 Wi-Fi 名自动关代理）是
          // Android 侧能力；桌面端不显示，对应位置由上面的
          // 系统代理 / TUN 网卡 / 开机自启 / 回环豁免磁贴接管。
          if (system.isAndroid) ...const [_TileItem(), _TrustedWifiItem()],
          const _SubReminderItem(),
        ],
      ),
      const SizedBox(height: 26),
      const _SectionHeader('日志与系统'),
      const SizedBox(height: 10),
      _GlassGroup(
        children: [
          _openRow(
            context,
            glyph: AppGlyphs.warning,
            label: '请求/日志',
            subtitle: '报错抽屉 · 完整日志 · 连接',
            page: const LiliRequestsLogsView(),
          ),
          _openRow(
            context,
            glyph: AppGlyphs.backupRestore,
            label: l.backupAndRestore,
            subtitle: '导出与恢复配置',
            page: const BackupAndRestore(),
          ),
          ListItem(
            leading: const _IconBox(AppGlyphs.refresh),
            title: _rowTitle(context, '检查更新'),
            subtitle: _rowSubtitle(context, '有新版会提示去官网下载'),
            trailing: _chevronTrailing(
              context,
              installedVersionLabel(globalState.packageInfo.version),
            ),
            padding: _rowPadding,
            minTileHeight: _rowHeight,
            onTap: () => unawaited(checkLiliUpdate(manual: true)),
          ),
          _openRow(
            context,
            glyph: AppGlyphs.cpu,
            label: '系统与内核',
            subtitle: '常规 · 进阶配置 · 资源 · 语言 · 关于',
            page: const _SystemKernelView(),
          ),
        ],
      ),
      const SizedBox(height: 26),
      Text(
        'LILI CLASH · '
        '${installedVersionLabel(globalState.packageInfo.version)}',
        textAlign: TextAlign.center,
        style: AppTextStyle.footnote
            .of(context)
            .copyWith(
              fontSize: 9.5,
              letterSpacing: 3.4,
              color: _muted(context),
            ),
      ),
      const SizedBox(height: 10),
    ];
    return LiliGlassBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        title: l.tools,
        body: Builder(
          builder: (context) => PrismListView(
            key: toolsStoreKey,
            controller: _controller,
            itemCount: items.length,
            itemBuilder: (_, index) => items[index],
            padding: context.listInsets.page(
              // 首项是顶部 Hero 展示卡而非分组标题，用 contentTopPadding
              // 让内容从浮动标题栏下方开始，不再被标题压住。
              top: context.contentTopPadding,
              bottom: 20 + context.bottomInset,
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    final tone = LiliGlassTone.of(context);
    final accent = tone.monochrome
        ? tone.scheme.onSurface
        : tone.scheme.primary;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          LiliGlowDot(size: 5, color: accent, glow: !tone.pureBlack),
          const SizedBox(width: 8),
          Text(
            label,
            style: AppTextStyle.footnote.of(context).copyWith(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.6,
              color: _muted(context),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Container(
              height: 1,
              color: tone.scheme.onSurface.withValues(
                alpha: tone.dark ? 0.12 : 0.08,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BentoGrid extends StatelessWidget {
  const _BentoGrid();

  @override
  Widget build(BuildContext context) {
    // Android：分应用代理 / 订阅覆写 / 局域网共享 / 断网急救。
    // 桌面（Windows / macOS / Linux）：分应用、通知栏磁贴与可信 Wi-Fi 只在
    // Android 上有意义，换成现有的桌面开关——系统代理、TUN 网卡、开机自启，
    // Windows 另有 UWP 回环豁免（EnableLoopback.exe）；订阅覆写、局域网共享、
    // 断网急救保持一致。
    final tiles = system.isAndroid
        ? const <Widget>[
            _AccessTile(),
            _OverrideTile(),
            _LanShareTile(),
            _RescueTile(),
          ]
        : <Widget>[
            const _SystemProxyTile(),
            if (system.isWindows) const _LoopbackTile(),
            const _TunTile(),
            const _AutoLaunchTile(),
            const _OverrideTile(),
            const _LanShareTile(),
            const _RescueTile(),
          ];
    final rows = <Widget>[];
    for (var i = 0; i < tiles.length; i += 2) {
      final hasSecond = i + 1 < tiles.length;
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: tiles[i]),
              if (hasSecond) ...[
                const SizedBox(width: 12),
                Expanded(child: tiles[i + 1]),
              ],
            ],
          ),
        ),
      );
      if (i + 2 < tiles.length) rows.add(const SizedBox(height: 12));
    }
    return Column(children: rows);
  }
}

/// Bento 磨砂快捷磁贴：图标徽章 + 标题 + 状态胶囊。
class _BentoTile extends StatelessWidget {
  const _BentoTile({
    required this.glyph,
    required this.title,
    required this.status,
    required this.onTap,
    this.accent,
  });

  final Glyph glyph;
  final String title;
  final String status;
  final VoidCallback onTap;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final tone = LiliGlassTone.of(context);
    return LiliGlassCard(
      borderRadius: BorderRadius.circular(26),
      blur: 18,
      padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              LiliGlassIconBadge(
                glyph: glyph,
                size: 38,
                iconSize: 20,
                radius: 13,
              ),
              const Spacer(),
              GlyphIcon(
                AppGlyphs.chevronForward,
                size: 18,
                color: tone.ink.withValues(alpha: 0.35),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.1,
              color: tone.ink,
            ),
          ),
          const SizedBox(height: 8),
          LiliGlassPill(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            accent: accent,
            active: accent != null,
            glow: accent != null,
            child: Text(
              status,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: accent == null ? tone.muted : tone.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AccessTile extends ConsumerWidget {
  const _AccessTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final access = ref.watch(
      accessControlStateProvider.select(
        (state) => (
          enable: state.enable,
          mode: state.mode,
          count: state.currentList.length,
        ),
      ),
    );
    final enabled = access.enable;
    final status = !enabled
        ? '未启用'
        : access.mode == AccessControlMode.rejectSelected
        ? '已排除 ${access.count} 个'
        : '已选 ${access.count} 个';
    return _BentoTile(
      glyph: AppGlyphs.appsList,
      title: '分应用代理',
      status: status,
      accent: enabled ? LiliGlassTone.of(context).accent : null,
      onTap: () => _openToolPage(context, const AccessView()),
    );
  }
}

/// 桌面快捷开关：系统代理（与 网络设置 → 系统代理 同一个 provider）。
class _SystemProxyTile extends ConsumerWidget {
  const _SystemProxyTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(
      networkSettingProvider.select((state) => state.systemProxy),
    );
    return _BentoTile(
      glyph: AppGlyphs.swap,
      title: '系统代理',
      status: enabled ? '已开启' : '已关闭',
      accent: enabled ? LiliGlassTone.of(context).accent : null,
      onTap: () => ref
          .read(networkSettingProvider.notifier)
          .update((state) => state.copyWith(systemProxy: !enabled)),
    );
  }
}

/// 桌面快捷开关：TUN 网卡（与 网络设置 → TUN 同一个 setTun）。
class _TunTile extends ConsumerWidget {
  const _TunTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(effectiveTunProvider);
    return _BentoTile(
      glyph: AppGlyphs.layers,
      title: 'TUN 网卡',
      status: enabled ? '已开启' : '已关闭',
      accent: enabled ? LiliGlassTone.of(context).accent : null,
      onTap: () => ref.read(setupActionProvider.notifier).setTun(!enabled),
    );
  }
}

/// 桌面快捷开关：开机自启（窗口管理器监听 appSettingProvider.autoLaunch）。
class _AutoLaunchTile extends ConsumerWidget {
  const _AutoLaunchTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(
      appSettingProvider.select((state) => state.autoLaunch),
    );
    return _BentoTile(
      glyph: AppGlyphs.power,
      title: '开机自启',
      status: enabled ? '已开启' : '已关闭',
      accent: enabled ? LiliGlassTone.of(context).accent : null,
      onTap: () => ref
          .read(appSettingProvider.notifier)
          .update((state) => state.copyWith(autoLaunch: !enabled)),
    );
  }
}

/// Windows 专用：拉起安装目录里的 EnableLoopback.exe 打开 UWP 回环豁免，
/// 与 网络设置 → UWP 回环解锁 走同一条路径。
class _LoopbackTile extends StatelessWidget {
  const _LoopbackTile();

  @override
  Widget build(BuildContext context) {
    return _BentoTile(
      glyph: AppGlyphs.lockOpen,
      title: 'UWP 回环豁免',
      status: '点按打开',
      onTap: () => unawaited(_openLoopback()),
    );
  }
}

Future<void> _openLoopback() async {
  final win = windows;
  if (win == null) return;
  final result = await win.runas(
    '"${join(dirname(Platform.resolvedExecutable), "EnableLoopback.exe")}"',
    '',
  );
  if (result == null) {
    dialogs.showBanner(
      '没能打开回环豁免工具，可能是取消了管理员授权',
      level: BannerLevel.warning,
    );
  }
}

class _OverrideTile extends StatefulWidget {
  const _OverrideTile();

  @override
  State<_OverrideTile> createState() => _OverrideTileState();
}

class _OverrideTileState extends State<_OverrideTile> {
  @override
  void initState() {
    super.initState();
    liliPresetStore.addListener(_onChanged);
    unawaited(liliPresetStore.ensureLoaded());
  }

  @override
  void dispose() {
    liliPresetStore.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final store = liliPresetStore;
    final enabled = store.overrideEnabled;
    final status = !enabled
        ? '已关闭'
        : store.realIpMode
        ? '真实 IP'
        : '已启用';
    return _BentoTile(
      glyph: AppGlyphs.sparkle,
      title: '订阅覆写',
      status: status,
      accent: enabled ? LiliGlassTone.of(context).accent : null,
      onTap: () => _openToolPage(context, const LiliBoostView()),
    );
  }
}

class _LanShareTile extends StatelessWidget {
  const _LanShareTile();

  @override
  Widget build(BuildContext context) {
    return _BentoTile(
      glyph: AppGlyphs.devices,
      title: '局域网共享',
      status: '同 Wi-Fi 共用',
      onTap: () => _openToolPage(context, const LiliLanShareView()),
    );
  }
}

class _RescueTile extends StatelessWidget {
  const _RescueTile();

  @override
  Widget build(BuildContext context) {
    return _BentoTile(
      glyph: AppGlyphs.bolt,
      title: '断网急救',
      status: '一键清 DNS 重启',
      accent: LiliGlassTone.of(context).accent,
      onTap: () => unawaited(showLiliRescue()),
    );
  }
}

/// 玻璃分组卡：一页里的几条入口装进同一张磨砂面板，中间用发丝线分隔。
class _GlassGroup extends StatelessWidget {
  const _GlassGroup({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final line = context.colorScheme.outlineVariant.withValues(alpha: 0.5);
    return LiliGlassCard(
      borderRadius: BorderRadius.circular(26),
      blur: 16,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      child: Column(
        children: [
          for (final (index, child) in children.indexed) ...[
            child,
            if (index < children.length - 1)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Container(height: 1, color: line),
              ),
          ],
        ],
      ),
    );
  }
}

class _SystemKernelView extends ConsumerWidget {
  const _SystemKernelView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.appLocalizations;
    final developerMode = ref.watch(
      appSettingProvider.select((state) => state.developerMode),
    );
    final moreItems = ref
        .watch(moreToolsSelectorStateProvider)
        .navigationItems
        .where(
          (item) =>
              item.label != PageLabel.logs && item.label != PageLabel.requests,
        );
    final rows = <Widget>[
      _openRow(
        context,
        glyph: AppGlyphs.settings,
        label: l.general,
        subtitle: '常用设置项',
        page: const GeneralView(),
      ),
      _openRow(
        context,
        glyph: AppGlyphs.wrench,
        label: l.advancedConfig,
        subtitle: '内核与进阶参数',
        page: const AdvancedConfigView(),
      ),
      for (final item in moreItems)
        ListItem.open(
          leading: _IconBox(item.glyph),
          title: _rowTitle(context, item.label.label),
          subtitle: switch (item.label) {
            PageLabel.resources => _rowSubtitle(context, '资源文件与规则集'),
            PageLabel.dns => _rowSubtitle(context, 'DNS 解析设置'),
            PageLabel.usage => _rowSubtitle(context, '流量用量统计'),
            _ => null,
          },
          trailing: _chevronTrailing(context),
          padding: _rowPadding,
          minTileHeight: _rowHeight,
          builder: item.builder,
          forceFull: item.modes.contains(NavigationItemMode.moreFull),
        ),
      const _LocaleItem(),
      if (system.isDesktop)
        _openRow(
          context,
          glyph: AppGlyphs.keyboard,
          label: l.hotkeyManagement,
          subtitle: '快捷键绑定',
          page: const HotKeyView(),
        ),
      if (developerMode)
        _openRow(
          context,
          glyph: AppGlyphs.cpu,
          label: l.developerMode,
          subtitle: '调试工具',
          page: const DeveloperView(),
        ),
      _openRow(
        context,
        glyph: AppGlyphs.gavel,
        label: l.disclaimer,
        subtitle: '使用前请阅读',
        page: const DisclaimerView(),
      ),
      _openRow(
        context,
        glyph: AppGlyphs.info,
        label: l.about,
        subtitle: '版本与开源许可',
        value: installedVersionLabel(globalState.packageInfo.version),
        page: const AboutView(),
      ),
    ];
    return LiliGlassBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        title: '系统与内核',
        body: Builder(
          builder: (context) => ListView(
            padding: context.listInsets.page(
              top: context.contentTopPadding,
              bottom: 20 + context.bottomInset,
            ),
            children: [_GlassGroup(children: rows)],
          ),
        ),
      ),
    );
  }
}

class _MeHeader extends StatelessWidget {
  const _MeHeader();

  @override
  Widget build(BuildContext context) {
    final tone = LiliGlassTone.of(context);
    final versionLabel = installedVersionLabel(globalState.packageInfo.version);
    return LiliGlassCard(
      borderRadius: BorderRadius.circular(32),
      blur: 22,
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 18),
      child: Stack(
        children: [
          const SizedBox(
            width: double.infinity,
            child: Center(child: LiliAvatarHeader(size: 96)),
          ),
          Positioned(
            top: 0,
            right: 0,
            child: LiliGlassPill(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  LiliGlowDot(
                    size: 4,
                    color: tone.monochrome
                        ? tone.scheme.onSurface
                        : tone.scheme.primary,
                    glow: !tone.pureBlack,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    versionLabel,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                      color: tone.ink,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ThemeModeRow extends ConsumerWidget {
  const _ThemeModeRow();

  static const _segmentWidth = 42.0;
  static const _segmentHeight = 28.0;
  static const _modes = [ThemeMode.light, ThemeMode.dark, ThemeMode.system];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.appLocalizations;
    final themeMode = ref.watch(
      themeSettingProvider.select((state) => state.themeMode),
    );
    final colorScheme = context.colorScheme;
    final tone = LiliGlassTone.of(context);
    final isChinese = Localizations.localeOf(context).languageCode == 'zh';
    final labels = isChinese
        ? const ['浅', '深', '自动']
        : [l.light, l.dark, l.auto];
    final selectedIndex = _modes.indexOf(themeMode).clamp(0, 2);

    Widget segment(int index) {
      final selected = index == selectedIndex;
      return Semantics(
        button: true,
        selected: selected,
        label: labels[index],
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => ref
              .read(themeSettingProvider.notifier)
              .update((state) => state.copyWith(themeMode: _modes[index])),
          child: SizedBox(
            width: _segmentWidth,
            height: _segmentHeight,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 250),
                  style: AppTextStyle.footnote
                      .of(context)
                      .copyWith(
                        fontSize: 11,
                        fontWeight:
                            selected ? FontWeight.w800 : FontWeight.w500,
                        color: colorScheme.onSurface.withValues(
                          alpha: selected ? 1 : 0.5,
                        ),
                      ),
                  child: Text(labels[index], maxLines: 1, softWrap: false),
                ),
              ),
            ),
          ),
        ),
      );
    }

    final pillFill = tone.dark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.white.withValues(alpha: 0.55);
    final selectedColor = tone.monochrome
        ? colorScheme.onSurface
        : colorScheme.primary;
    final selectedFill = tone.monochrome
        ? colorScheme.onSurface.withValues(alpha: tone.dark ? 0.18 : 0.10)
        : selectedColor.withValues(alpha: tone.dark ? 0.24 : 0.16);
    final selectedBorder = tone.monochrome
        ? selectedColor.withValues(alpha: tone.dark ? 0.40 : 0.28)
        : selectedColor.withValues(alpha: 0.6);

    final modePill = DecoratedBox(
      decoration: ShapeDecoration(
        color: pillFill,
        shape: AppShape.full.copyWith(
          side: BorderSide(
            color: tone.monochrome || !tone.dark
                ? colorScheme.onSurface.withValues(alpha: 0.10)
                : Colors.white.withValues(alpha: 0.16),
          ),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(2.5),
        child: Stack(
          children: [
            AnimatedPositioned(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOutCubic,
              left: selectedIndex * _segmentWidth,
              top: 0,
              width: _segmentWidth,
              height: _segmentHeight,
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  color: selectedFill,
                  shape: AppShape.full.copyWith(
                    side: BorderSide(color: selectedBorder, width: 1.2),
                  ),
                ),
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [for (var i = 0; i < 3; i++) segment(i)],
            ),
          ],
        ),
      ),
    );

    return ListItem.open(
      leading: const _IconBox(AppGlyphs.paintbrush),
      title: _rowTitle(context, l.theme),
      subtitle: _rowSubtitle(context, '明暗 · 狸色 · 底栏'),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          modePill,
          GlyphIcon(
            AppGlyphs.chevronForward,
            size: 20,
            color: _muted(context),
          ),
        ],
      ),
      padding: _rowPadding,
      minTileHeight: _rowHeight,
      forceFull: true,
      widget: const ThemeView(),
    );
  }
}

class _TileItem extends StatelessWidget {
  const _TileItem();

  @override
  Widget build(BuildContext context) {
    return ListItem(
      leading: const _IconBox(AppGlyphs.toggle),
      title: _rowTitle(context, '通知栏快捷开关'),
      subtitle: _rowSubtitle(context, '下拉通知栏编辑磁贴，添加「$displayAppName」即可一键开关代理'),
      trailing: _rowValue(context, '已内置'),
      padding: _rowPadding,
      minTileHeight: _rowHeight,
    );
  }
}

class _LocaleItem extends ConsumerWidget {
  const _LocaleItem();

  String _getLocaleString(BuildContext context, Locale? locale) {
    if (locale == null) return context.appLocalizations.defaultText;
    return locale.label;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(
      appSettingProvider.select((state) => state.locale),
    );
    final currentLocale = getLocaleForString(locale);
    return ListItem<Locale?>.options(
      leading: const _IconBox(AppGlyphs.language),
      title: _rowTitle(context, context.appLocalizations.language),
      subtitle: _rowSubtitle(context, '界面显示语言'),
      padding: _rowPadding,
      minTileHeight: _rowHeight,
      options: [null, ...AppLocalizations.supportedLocales],
      onChanged: (Locale? locale) {
        ref
            .read(appSettingProvider.notifier)
            .update((state) => state.copyWith(locale: locale?.toString()));
      },
      textBuilder: (locale) => _getLocaleString(context, locale),
      value: currentLocale == null
          ? null
          : basicLocaleListResolution([
              currentLocale,
            ], AppLocalizations.supportedLocales),
    );
  }
}

class _TrustedWifiItem extends StatefulWidget {
  const _TrustedWifiItem();

  @override
  State<_TrustedWifiItem> createState() => _TrustedWifiItemState();
}

class _TrustedWifiItemState extends State<_TrustedWifiItem> {
  @override
  void initState() {
    super.initState();
    liliTrustedWifi.addListener(_onChanged);
    unawaited(liliTrustedWifi.load());
  }

  @override
  void dispose() {
    liliTrustedWifi.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final enabled = liliTrustedWifi.enabled;
    final count = liliTrustedWifi.ssids.length;
    return _openRow(
      context,
      glyph: AppGlyphs.wifi,
      label: '可信 Wi-Fi',
      subtitle: '连上家里 Wi-Fi 自动关代理，离开自动恢复',
      value: !enabled ? '已关闭' : (count == 0 ? '未添加' : '$count 个'),
      page: const _TrustedWifiView(),
    );
  }
}

class _SubReminderItem extends StatefulWidget {
  const _SubReminderItem();

  @override
  State<_SubReminderItem> createState() => _SubReminderItemState();
}

class _SubReminderItemState extends State<_SubReminderItem> {
  bool _enabled = true;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => _enabled = prefs.getBool(liliSubReminderEnabledKey) ?? true);
  }

  Future<void> _set(bool value) async {
    setState(() => _enabled = value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(liliSubReminderEnabledKey, value);
  }

  @override
  Widget build(BuildContext context) {
    return ListItem.toggle(
      leading: const _IconBox(AppGlyphs.clock),
      title: _rowTitle(context, '订阅到期提醒'),
      subtitle: _rowSubtitle(context, '订阅快到期/流量快用完时提醒你'),
      value: _enabled,
      onChanged: (value) => unawaited(_set(value)),
      padding: _rowPadding,
      minTileHeight: _rowHeight,
    );
  }
}

class _TrustedWifiView extends ConsumerStatefulWidget {
  const _TrustedWifiView();

  @override
  ConsumerState<_TrustedWifiView> createState() => _TrustedWifiViewState();
}

class _TrustedWifiViewState extends ConsumerState<_TrustedWifiView> {
  @override
  void initState() {
    super.initState();
    liliTrustedWifi.addListener(_onChanged);
    unawaited(liliTrustedWifi.load());
    unawaited(ref.read(locationPermissionsProvider.notifier).refresh());
  }

  @override
  void dispose() {
    liliTrustedWifi.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _setEnabled(bool value) async {
    if (value &&
        ref.read(locationPermissionsProvider) != WifiSsidPermission.granted) {
      final agreed = await dialogs.showMessage(
        title: '需要定位权限',
        message: const TextSpan(
          text:
              '安卓规定：读取当前 Wi-Fi 名字（SSID）必须有定位权限。'
              '狸哩clash 只用它判断你是不是连上了可信 Wi-Fi，'
              '不会记录或上传你的位置。',
        ),
        confirmText: '去授权',
      );
      if (agreed == true) {
        await ref.read(locationPermissionsProvider.notifier).request();
      }
    }
    await liliTrustedWifi.setEnabled(value);
  }

  Future<void> _addCurrent() async {
    if (ref.read(locationPermissionsProvider) != WifiSsidPermission.granted) {
      await _setEnabled(true);
      if (ref.read(locationPermissionsProvider) != WifiSsidPermission.granted) {
        return;
      }
    }
    final ssid = await wifiSsidManager.getSsid();
    if (!mounted) return;
    if (ssid == null || ssid.isEmpty) {
      await dialogs.showAlert(
        title: '没读到当前 Wi-Fi',
        message: const TextSpan(
          text: '请先连上 Wi-Fi 再添加；如果已连上仍读不到，检查定位权限和系统定位开关。',
        ),
      );
      return;
    }
    await liliTrustedWifi.addSsid(ssid);
  }

  Future<void> _addManual() async {
    final ssids = liliTrustedWifi.ssids;
    final name = await dialogs.showCommonDialog<String>(
      child: InputDialog(
        title: '添加可信 Wi-Fi',
        value: '',
        maxLength: 32,
        validator: (value) {
          if (value == null || value.trim().isEmpty) {
            return '名字不能为空';
          }
          if (ssids.contains(value.trim())) {
            return '已经添加过了';
          }
          return null;
        },
      ),
    );
    if (name != null) {
      await liliTrustedWifi.addSsid(name);
    }
  }

  @override
  Widget build(BuildContext context) {
    final enabled = liliTrustedWifi.enabled;
    final ssids = liliTrustedWifi.ssids;
    final permission = ref.watch(locationPermissionsProvider);
    final currentSsid = ref.watch(currentSSIDProvider);
    final mainRows = <Widget>[
      ListItem.toggle(
        leading: const _IconBox(AppGlyphs.wifi),
        title: _rowTitle(context, '可信 Wi-Fi 自动关代理'),
        subtitle: _rowSubtitle(context, '连上名单里的 Wi-Fi 自动关，离开自动恢复'),
        value: enabled,
        onChanged: (value) => unawaited(_setEnabled(value)),
        padding: _rowPadding,
        minTileHeight: _rowHeight,
      ),
      if (enabled && permission != WifiSsidPermission.granted)
        ListItem(
          leading: const _IconBox(AppGlyphs.warning),
          title: _rowTitle(context, '定位权限没开，功能暂不可用'),
          subtitle: _rowSubtitle(context, '读不到 Wi-Fi 名字就没法判断，其他功能不受影响'),
          trailing: _rowValue(context, '去授权'),
          padding: _rowPadding,
          minTileHeight: _rowHeight,
          onTap: () => unawaited(_setEnabled(true)),
        ),
      if (currentSsid != null && currentSsid.isNotEmpty)
        ListItem(
          leading: const _IconBox(AppGlyphs.locate),
          title: _rowTitle(context, '当前 Wi-Fi'),
          subtitle: _rowSubtitle(context, currentSsid),
          trailing: _rowValue(
            context,
            ssids.contains(currentSsid) ? '已在名单' : '点按添加',
          ),
          padding: _rowPadding,
          minTileHeight: _rowHeight,
          onTap: ssids.contains(currentSsid)
              ? null
              : () => unawaited(liliTrustedWifi.addSsid(currentSsid)),
        ),
      ListItem(
        leading: const _IconBox(AppGlyphs.add),
        title: _rowTitle(context, '添加当前 Wi-Fi'),
        subtitle: _rowSubtitle(context, '把现在连着的这个加进名单'),
        padding: _rowPadding,
        minTileHeight: _rowHeight,
        onTap: () => unawaited(_addCurrent()),
      ),
      ListItem(
        leading: const _IconBox(AppGlyphs.edit),
        title: _rowTitle(context, '手动输入 Wi-Fi 名字'),
        subtitle: _rowSubtitle(context, '不在家时也能先把名字填好'),
        padding: _rowPadding,
        minTileHeight: _rowHeight,
        onTap: () => unawaited(_addManual()),
      ),
    ];
    final listRows = <Widget>[
      if (ssids.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
          child: Text(
            '还没有添加。连上家里的 Wi-Fi 后点「添加当前 Wi-Fi」就行。',
            style: AppTextStyle.subheadline
                .of(context)
                .copyWith(color: _muted(context)),
          ),
        )
      else
        for (final ssid in ssids)
          ListItem(
            leading: const _IconBox(AppGlyphs.wifi),
            title: _rowTitle(context, ssid),
            subtitle: _rowSubtitle(
              context,
              ssid == currentSsid ? '现在连着这个' : '连上后自动关代理',
            ),
            trailing: GlyphIcon(
              AppGlyphs.delete,
              size: 20,
              color: _muted(context),
            ),
            padding: _rowPadding,
            minTileHeight: _rowHeight,
            onTap: () => unawaited(liliTrustedWifi.removeSsid(ssid)),
          ),
    ];
    final items = <Widget>[
      _GlassGroup(children: mainRows),
      const SizedBox(height: 18),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Text(
          '可信名单',
          style: AppTextStyle.footnote
              .of(context)
              .copyWith(color: _muted(context), letterSpacing: 1.2),
        ),
      ),
      const SizedBox(height: 6),
      _GlassGroup(children: listRows),
      const SizedBox(height: 16),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Text(
          '说明：只有「连上可信 Wi-Fi 时代理正开着」才会自动关，离开时才恢复；'
          '你在可信 Wi-Fi 下手动开关代理，狸哩不会抢。',
          style: AppTextStyle.footnote
              .of(context)
              .copyWith(color: _muted(context), height: 1.5),
        ),
      ),
    ];
    return LiliGlassBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        title: '可信 Wi-Fi',
        body: Builder(
          builder: (context) => ListView(
            padding: context.listInsets.page(
              top: context.contentTopPadding,
              bottom: 20 + context.bottomInset,
            ),
            children: items,
          ),
        ),
      ),
    );
  }
}
