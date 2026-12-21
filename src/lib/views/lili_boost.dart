import 'dart:async';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/common/lili_preset.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 「加速与分流」二级页（从「我的」页「订阅覆写」Bento 磁贴进入）：
/// - 订阅覆写总开关 / 真实 IP 模式（redir-host）；
/// - 防 UDP/QUIC 限速（UDP 443 REJECT，回落 TCP/HTTPS）；
/// - 大流量 CDN 直连（Steam / Apple / 国内镜像）；
/// - 连接 / 切网自动测速选最优。
///
/// 全部开关存在 shared_preferences（lili_ 前缀，配置包自动包含），
/// 切换后立刻强制重新生成并应用配置。
class LiliBoostView extends ConsumerStatefulWidget {
  const LiliBoostView({super.key});

  @override
  ConsumerState<LiliBoostView> createState() => _LiliBoostViewState();
}

class _LiliBoostViewState extends ConsumerState<LiliBoostView> {
  @override
  void initState() {
    super.initState();
    liliPresetStore.addListener(_onStoreChanged);
    unawaited(liliPresetStore.ensureLoaded());
  }

  @override
  void dispose() {
    liliPresetStore.removeListener(_onStoreChanged);
    super.dispose();
  }

  void _onStoreChanged() {
    if (mounted) setState(() {});
  }

  /// 改开关立刻重新生成并应用配置（不等下次启动或订阅更新）。
  void _reapply({String? banner}) {
    ref
        .read(setupActionProvider.notifier)
        .applyProfileDebounce(force: true, silence: true);
    if (banner != null) {
      dialogs.showBanner(banner, level: BannerLevel.success);
    }
  }

  Future<void> _setOverrideEnabled(bool value) async {
    await liliPresetStore.setOverrideEnabled(value);
    if (!mounted) return;
    _reapply(
      banner: value ? '已开启订阅覆写，正在重新应用配置' : '已关闭订阅覆写，按订阅原样重新应用',
    );
  }

  Future<void> _setRealIpMode(bool value) async {
    await liliPresetStore.setRealIpMode(value);
    if (!mounted) return;
    _reapply(
      banner: value
          ? '真实 IP 模式已开启（redir-host），正在重新应用配置'
          : '已恢复 fake-ip 模式，正在重新应用配置',
    );
  }

  Future<void> _setBlockQuic(bool value) async {
    await liliPresetStore.setBlockQuic(value);
    if (!mounted) return;
    _reapply(
      banner: value ? '已开启防 QUIC 限速，正在重新应用配置' : '已关闭防 QUIC 限速，正在重新应用配置',
    );
  }

  Future<void> _setCdnDirect(bool value) async {
    await liliPresetStore.setCdnDirect(value);
    if (!mounted) return;
    _reapply(
      banner: value ? '已开启大流量 CDN 直连，正在重新应用配置' : '已关闭大流量 CDN 直连，正在重新应用配置',
    );
  }

  Future<void> _setAutoBestNode(bool value) async {
    await liliPresetStore.setAutoBestNode(value);
    if (!mounted) return;
    _reapply(
      banner: value ? '已开启连接/切网自动测速选最优' : '已关闭连接/切网自动测速选最优',
    );
  }

  String get _summary {
    final store = liliPresetStore;
    final parts = <String>[
      if (!store.overrideEnabled)
        '订阅原样'
      else ...[
        if (store.realIpMode) '真实 IP' else 'fake-ip',
        if (store.blockQuic) '防 QUIC',
        if (store.cdnDirect) 'CDN 直连',
      ],
      if (store.autoBestNode) '自动选优',
    ];
    return parts.join(' · ');
  }

  Widget _toggleRow(
    BuildContext context, {
    required Glyph glyph,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return ListItem.toggle(
      leading: _IconBox(glyph),
      title: _rowTitle(context, title),
      subtitle: _rowSubtitle(context, subtitle),
      value: value,
      onChanged: onChanged,
      padding: const EdgeInsets.symmetric(horizontal: 2),
      minTileHeight: _rowHeight,
    );
  }

  @override
  Widget build(BuildContext context) {
    final tone = LiliGlassTone.of(context);
    final store = liliPresetStore;
    final overrideEnabled = store.overrideEnabled;
    final status = !overrideEnabled
        ? '已关闭'
        : store.realIpMode
        ? '真实 IP'
        : '已启用';
    final accent = overrideEnabled ? tone.accent : null;

    final items = <Widget>[
      LiliGlassCard(
        borderRadius: BorderRadius.circular(26),
        blur: 20,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        child: Row(
          children: [
            const LiliGlassIconBadge(
              glyph: AppGlyphs.sparkle,
              size: 44,
              iconSize: 22,
              radius: 15,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '订阅覆写 · 加速与分流',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: tone.ink,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    _summary,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, color: tone.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            LiliGlassPill(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              accent: accent,
              active: accent != null,
              glow: accent != null,
              child: Text(
                status,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: accent == null ? tone.muted : tone.ink,
                ),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 22),
      const _SectionLabel('订阅覆写'),
      const SizedBox(height: 8),
      _GlassGroup(
        children: [
          _toggleRow(
            context,
            glyph: AppGlyphs.layers,
            title: '订阅覆写',
            subtitle: '每次生成配置时套用狸哩模板；关闭后完全按订阅原样',
            value: overrideEnabled,
            onChanged: (value) => unawaited(_setOverrideEnabled(value)),
          ),
          _toggleRow(
            context,
            glyph: AppGlyphs.lockOpen,
            title: '真实 IP 模式',
            subtitle: 'DNS 用 redir-host 替代 fake-ip，适合部分游戏/App；仅覆写开启时生效',
            value: store.realIpMode,
            onChanged: (value) => unawaited(_setRealIpMode(value)),
          ),
        ],
      ),
      const SizedBox(height: 22),
      const _SectionLabel('加速与分流'),
      if (!overrideEnabled) ...[
        const SizedBox(height: 8),
        _NoteCard(
          text: '订阅覆写已关闭：下面两条分流规则暂不写入配置，开启订阅覆写后自动生效。'
              '链式代理不受影响。',
        ),
      ],
      const SizedBox(height: 8),
      _GlassGroup(
        children: [
          _toggleRow(
            context,
            glyph: AppGlyphs.bolt,
            title: '防 UDP/QUIC 限速',
            subtitle: '拦截 UDP 443 的 QUIC 流量，让视频/网页自动回落 TCP/HTTPS',
            value: store.blockQuic,
            onChanged: (value) => unawaited(_setBlockQuic(value)),
          ),
          _toggleRow(
            context,
            glyph: AppGlyphs.cloudDownload,
            title: '大流量 CDN 直连',
            subtitle: 'Steam、App Store 更新与国内镜像直连，下载不走代理',
            value: store.cdnDirect,
            onChanged: (value) => unawaited(_setCdnDirect(value)),
          ),
        ],
      ),
      const SizedBox(height: 22),
      const _SectionLabel('自动选优'),
      const SizedBox(height: 8),
      _GlassGroup(
        children: [
          _toggleRow(
            context,
            glyph: AppGlyphs.radar,
            title: '自动测速选最优',
            subtitle: '打开代理或 Wi-Fi/移动网络切换后等 15 秒，自动测速并切到当前组最快节点',
            value: store.autoBestNode,
            onChanged: (value) => unawaited(_setAutoBestNode(value)),
          ),
        ],
      ),
      const SizedBox(height: 16),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Text(
          '切换开关会立刻重新生成并应用配置（约 2 秒）。\n'
          '真实 IP 模式只在订阅覆写开启时生效：部分不支持 fake-ip 的 App 或联机游戏可开，'
          '日常建议保持 fake-ip。\n'
          '自动测速选最优在每次连接、或 Wi-Fi 与移动网络互切后跑一次，不会反复测速耗电。',
          style: TextStyle(fontSize: 12.5, height: 1.55, color: tone.muted),
        ),
      ),
      const SizedBox(height: 10),
    ];

    return LiliGlassBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        title: '加速与分流',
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

const _rowHeight = 72.0;

Color _muted(BuildContext context) =>
    context.colorScheme.onSurface.withValues(alpha: 0.55);

Text _rowTitle(BuildContext context, String label) => Text(
  label,
  maxLines: 1,
  overflow: TextOverflow.ellipsis,
  style: AppTextStyle.callout.of(context).copyWith(fontWeight: FontWeight.w600),
);

Text _rowSubtitle(BuildContext context, String label) => Text(
  label,
  maxLines: 2,
  overflow: TextOverflow.ellipsis,
  style: AppTextStyle.footnote.of(context).copyWith(
    color: _muted(context),
    height: 1.35,
  ),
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

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.label);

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

class _NoteCard extends StatelessWidget {
  const _NoteCard({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final tone = LiliGlassTone.of(context);
    return LiliGlassCard(
      borderRadius: BorderRadius.circular(18),
      blur: 14,
      shadow: false,
      padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: GlyphIcon(
              AppGlyphs.warning,
              size: 16,
              color: tone.muted,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 12.5, height: 1.45, color: tone.muted),
            ),
          ),
        ],
      ),
    );
  }
}

/// 玻璃分组卡：几条开关装进同一张磨砂面板，中间用发丝线分隔。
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
