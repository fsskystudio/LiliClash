import 'dart:async';
import 'dart:math' as math;

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/common/lili_node_store.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/custom_proxy_names.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

void selectGroupProxy(
  WidgetRef ref, {
  required String groupName,
  required GroupType groupType,
  required String proxyName,
}) {
  final isComputedSelected = groupType.isComputedSelected;
  if (isComputedSelected || groupType == GroupType.Selector) {
    final currentProxyName = ref.read(proxyNameProvider(groupName));
    final nextProxyName = switch (isComputedSelected) {
      true => currentProxyName == proxyName ? '' : proxyName,
      false => proxyName,
    };
    ref
        .read(proxiesActionProvider.notifier)
        .changeProxyDebounce(groupName, nextProxyName);
    return;
  }
  dialogs.showBanner(
    currentAppLocalizations.notSelectedTip,
    level: BannerLevel.warning,
  );
}

/// Built-ins and groups have no definition, and a custom profile's own proxies
/// are the local proxies already.
bool _isAddableToLocal(Proxy proxy, {required bool isCustomProfile}) {
  return (proxy.providerName != null || !isCustomProfile) &&
      !reservedCustomProxyNames.contains(proxy.name) &&
      GroupTypeExtension.getGroupType(proxy.type) == null;
}

bool _isGroupProxy(Proxy proxy) =>
    GroupTypeExtension.getGroupType(proxy.type) != null;

bool _isProviderProxy(Proxy proxy) => proxy.providerName != null;

/// 只有订阅内联节点才能设 dialer-proxy：proxy-provider 里的节点不在
/// proxies 列表里，策略组上的 dialer-proxy 会被 Concord 忽略。
bool _supportsChainDialer(Proxy proxy) =>
    !_isProviderProxy(proxy) && !_isGroupProxy(proxy);

/// One proxy list row: the row itself, its vertical padding and the margin
/// that lets a selected row stand in its outline clear of its neighbours.
double get proxyListRowExtent {
  final measure = globalState.measure;
  final text =
      measure.textHeight(AppTextStyle.subheadline) +
      2 +
      measure.textHeight(AppTextStyle.footnote);
  return math.max(38, text) + 24 + 8;
}

const _regionKeywords = <String, String>{
  '\u9999\u6e2f': 'HK',
  '\u53f0\u6e7e': 'TW',
  '\u53f0\u5317': 'TW',
  '\u65e5\u672c': 'JP',
  '\u4e1c\u4eac': 'JP',
  '\u5927\u962a': 'JP',
  '\u65b0\u52a0\u5761': 'SG',
  '\u7f8e\u56fd': 'US',
  '\u6d1b\u6749\u77f6': 'US',
  '\u7ebd\u7ea6': 'US',
  '\u7845\u8c37': 'US',
  '\u897f\u96c5\u56fe': 'US',
  '\u82b1\u76db\u987f': 'US',
  '\u97e9\u56fd': 'KR',
  '\u9996\u5c14': 'KR',
  '\u82f1\u56fd': 'GB',
  '\u4f26\u6566': 'GB',
  '\u5fb7\u56fd': 'DE',
  '\u6cd5\u5170\u514b\u798f': 'DE',
  '\u6cd5\u56fd': 'FR',
  '\u5df4\u9ece': 'FR',
  '\u8377\u5170': 'NL',
  '\u963f\u59c6\u65af\u7279\u4e39': 'NL',
  '\u52a0\u62ff\u5927': 'CA',
  '\u6fb3\u5927\u5229\u4e9a': 'AU',
  '\u6089\u5c3c': 'AU',
  '\u5370\u5ea6': 'IN',
  '\u6cf0\u56fd': 'TH',
  '\u66fc\u8c37': 'TH',
  '\u8d8a\u5357': 'VN',
  '\u9a6c\u6765\u897f\u4e9a': 'MY',
  '\u5409\u9686\u5761': 'MY',
  '\u83f2\u5f8b\u5bbe': 'PH',
  '\u5370\u5c3c': 'ID',
  '\u571f\u8033\u5176': 'TR',
  '\u4fc4\u7f57\u65af': 'RU',
  '\u5df4\u897f': 'BR',
  '\u963f\u6839\u5ef7': 'AR',
  '\u58a8\u897f\u54e5': 'MX',
  '\u897f\u73ed\u7259': 'ES',
  '\u610f\u5927\u5229': 'IT',
  '\u745e\u58eb': 'CH',
  '\u745e\u5178': 'SE',
  '\u632a\u5a01': 'NO',
  '\u82ac\u5170': 'FI',
  '\u4e39\u9ea6': 'DK',
  '\u6ce2\u5170': 'PL',
  '\u4e4c\u514b\u5170': 'UA',
  '\u8fea\u62dc': 'AE',
  '\u5357\u975e': 'ZA',
  '\u65b0\u897f\u5170': 'NZ',
  '\u7231\u5c14\u5170': 'IE',
  '\u5965\u5730\u5229': 'AT',
  '\u6bd4\u5229\u65f6': 'BE',
  '\u8461\u8404\u7259': 'PT',
  '\u5e0c\u814a': 'GR',
  '\u6377\u514b': 'CZ',
  '\u5308\u7259\u5229': 'HU',
  '\u4e2d\u56fd': 'CN',
  '\u4e0a\u6d77': 'CN',
  '\u5317\u4eac': 'CN',
  '\u5e7f\u5dde': 'CN',
  '\u6df1\u5733': 'CN',
};

const _regionCodes = {
  'HK',
  'TW',
  'JP',
  'SG',
  'US',
  'KR',
  'GB',
  'UK',
  'DE',
  'FR',
  'NL',
  'CA',
  'AU',
  'IN',
  'TH',
  'VN',
  'MY',
  'PH',
  'ID',
  'TR',
  'RU',
  'BR',
  'AR',
  'MX',
  'ES',
  'IT',
  'CH',
  'SE',
  'NO',
  'FI',
  'DK',
  'PL',
  'UA',
  'AE',
  'ZA',
  'NZ',
  'IE',
  'AT',
  'BE',
  'PT',
  'GR',
  'CZ',
  'HU',
  'CN',
  'MO',
};

/// The two-letter region for a proxy's round badge: a flag emoji's country
/// code first, then a region keyword or standalone code in the name, else
/// the name's first meaningful character.
String _regionCodeOf(String name) {
  final runes = name.runes.toList();
  for (var i = 0; i + 1 < runes.length; i++) {
    final a = runes[i];
    final b = runes[i + 1];
    if (a >= 0x1F1E6 && a <= 0x1F1FF && b >= 0x1F1E6 && b <= 0x1F1FF) {
      return String.fromCharCodes([a - 0x1F1E6 + 0x41, b - 0x1F1E6 + 0x41]);
    }
  }
  for (final entry in _regionKeywords.entries) {
    if (name.contains(entry.key)) {
      return entry.value;
    }
  }
  for (final token in name.toUpperCase().split(RegExp(r'[^A-Z]+'))) {
    if (_regionCodes.contains(token)) {
      return token == 'UK' ? 'GB' : token;
    }
  }
  for (final rune in runes) {
    final isLetterOrDigit =
        (rune >= 0x30 && rune <= 0x39) ||
        (rune >= 0x41 && rune <= 0x5A) ||
        (rune >= 0x61 && rune <= 0x7A) ||
        (rune >= 0x4E00 && rune <= 0x9FFF) ||
        (rune >= 0x3040 && rune <= 0x30FF) ||
        (rune >= 0xAC00 && rune <= 0xD7AF);
    if (isLetterOrDigit) {
      return String.fromCharCode(rune).toUpperCase();
    }
  }
  return '\u00b7';
}

/// Five-cell delay scale: more filled cells, a faster node. Pure ink, the
/// count alone carries the judgement.
int _delayCells(int delay) => switch (delay) {
  <= 0 => 0,
  <= 80 => 5,
  <= 150 => 4,
  <= 250 => 3,
  <= 400 => 2,
  _ => 1,
};

/// Favorites first, the group's own order kept inside each half, so the
/// chosen sort still decides among favorites and among the rest.
List<Proxy> favoritesFirst(List<Proxy> proxies, Set<String> favorites) {
  if (favorites.isEmpty ||
      !proxies.any((proxy) => favorites.contains(proxy.name))) {
    return proxies;
  }
  return [
    for (final proxy in proxies)
      if (favorites.contains(proxy.name)) proxy,
    for (final proxy in proxies)
      if (!favorites.contains(proxy.name)) proxy,
  ];
}

void showDelayHistorySheet(BuildContext context, String proxyName) {
  unawaited(
    showNestedSheet<void>(
      context,
      builder: (_) => _DelayHistorySheet(proxyName: proxyName),
    ),
  );
}

class _DelayHistorySheet extends StatelessWidget {
  const _DelayHistorySheet({required this.proxyName});

  final String proxyName;

  @override
  Widget build(BuildContext context) {
    final ink = context.colorScheme.onSurface;
    final muted = ink.opacity60;
    return DetailSheet(
      title: proxyName,
      child: FutureBuilder<void>(
        future: LiliNodeStore.instance.ensureLoaded(),
        builder: (context, snapshot) {
          final samples = LiliNodeStore.instance.historyOf(proxyName);
          return Padding(
            padding: EdgeInsets.fromLTRB(
              24,
              context.contentTopPadding,
              24,
              24 + context.bottomInset,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '延迟历史 · 近 24 小时',
                  style: AppTextStyle.custom(
                    context,
                    size: 13,
                    leading: 18,
                    weight: FontWeight.w700,
                  ).copyWith(color: ink, letterSpacing: 2),
                ),
                const SizedBox(height: 16),
                if (samples.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 32),
                    child: Center(
                      child: Text(
                        '暂无延迟记录，先测速一次',
                        style: AppTextStyle.footnote
                            .of(context)
                            .copyWith(color: muted),
                      ),
                    ),
                  )
                else ...[
                  _DelayStats(samples: samples),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 140,
                    width: double.infinity,
                    child: CustomPaint(
                      painter: _DelayCurvePainter(
                        samples: samples,
                        ink: ink,
                        faint: ink.opacity38,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _clockOf(samples.first.timeMs),
                        style: AppTextStyle.footnote
                            .of(context)
                            .copyWith(color: muted),
                      ),
                      Text(
                        _clockOf(samples.last.timeMs),
                        style: AppTextStyle.footnote
                            .of(context)
                            .copyWith(color: muted),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

String _clockOf(int timeMs) {
  final time = DateTime.fromMillisecondsSinceEpoch(timeMs);
  String two(int value) => value.toString().padLeft(2, '0');
  return '${two(time.hour)}:${two(time.minute)}';
}

class _DelayStats extends StatelessWidget {
  const _DelayStats({required this.samples});

  final List<LiliDelaySample> samples;

  @override
  Widget build(BuildContext context) {
    final ink = context.colorScheme.onSurface;
    final muted = ink.opacity60;
    var lowest = samples.first.delay;
    var highest = samples.first.delay;
    for (final sample in samples) {
      lowest = math.min(lowest, sample.delay);
      highest = math.max(highest, sample.delay);
    }
    Widget stat(String label, int value, {bool unit = true}) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTextStyle.footnote.of(context).copyWith(color: muted),
        ),
        const SizedBox(height: 2),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: '$value',
                style: AppTextStyle.custom(
                  context,
                  size: 22,
                  leading: 27,
                  weight: FontWeight.w200,
                ).copyWith(color: ink),
              ),
              if (unit)
                TextSpan(
                  text: ' MS',
                  style: AppTextStyle.custom(
                    context,
                    size: 9,
                    leading: 11,
                    weight: FontWeight.w600,
                  ).copyWith(color: muted, letterSpacing: 1.2),
                ),
            ],
          ),
        ),
      ],
    );
    return Row(
      spacing: 32,
      children: [
        stat('最新', samples.last.delay),
        stat('最低', lowest),
        stat('最高', highest),
        stat('样本', samples.length, unit: false),
      ],
    );
  }
}

/// A thin ink line over a faint baseline; one sample is a lone dot.
class _DelayCurvePainter extends CustomPainter {
  const _DelayCurvePainter({
    required this.samples,
    required this.ink,
    required this.faint,
  });

  final List<LiliDelaySample> samples;
  final Color ink;
  final Color faint;

  @override
  void paint(Canvas canvas, Size size) {
    const pad = 6.0;
    final width = size.width - pad * 2;
    final height = size.height - pad * 2;
    final baseline = Paint()
      ..color = faint
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(pad, pad + height),
      Offset(pad + width, pad + height),
      baseline,
    );
    var lowest = samples.first.delay;
    var highest = samples.first.delay;
    for (final sample in samples) {
      lowest = math.min(lowest, sample.delay);
      highest = math.max(highest, sample.delay);
    }
    final span = math.max(highest - lowest, 1);
    final firstMs = samples.first.timeMs;
    final timeSpan = math.max(samples.last.timeMs - firstMs, 1);
    Offset pointOf(LiliDelaySample sample) {
      final x = samples.length == 1
          ? pad + width / 2
          : pad + width * (sample.timeMs - firstMs) / timeSpan;
      final y = pad + height - height * (sample.delay - lowest) / span * 0.92;
      return Offset(x, y);
    }

    if (samples.length > 1) {
      final path = Path()
        ..moveTo(pointOf(samples.first).dx, pointOf(samples.first).dy);
      for (final sample in samples.skip(1)) {
        final point = pointOf(sample);
        path.lineTo(point.dx, point.dy);
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = ink
          ..strokeWidth = 1.5
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round,
      );
    }
    final dot = Paint()..color = ink;
    canvas.drawCircle(pointOf(samples.last), 3, dot);
    if (samples.length == 1) {
      canvas.drawCircle(pointOf(samples.first), 3, dot);
    }
  }

  @override
  bool shouldRepaint(_DelayCurvePainter oldDelegate) =>
      oldDelegate.samples != samples ||
      oldDelegate.ink != ink ||
      oldDelegate.faint != faint;
}

class ProxyCard extends ConsumerWidget {
  final String groupName;
  final Proxy proxy;
  final GroupType groupType;
  final ProxyCardType type;
  final String? testUrl;

  const ProxyCard({
    super.key,
    required this.groupName,
    required this.testUrl,
    required this.proxy,
    required this.groupType,
    required this.type,
  });

  void _handleSelect(WidgetRef ref) {
    selectGroupProxy(
      ref,
      groupName: groupName,
      groupType: groupType,
      proxyName: proxy.name,
    );
  }

  void _handleAddToLocalProxies(WidgetRef ref) {
    final proxiesAction = ref.read(proxiesActionProvider.notifier);
    globalState.safeRun(() => proxiesAction.addToLocalProxies(proxy.name));
  }

  List<PopupMenuItem> _menuItems(
    BuildContext context,
    WidgetRef ref, {
    required bool inUse,
    required bool pinned,
    required bool addable,
  }) {
    final appLocalizations = context.appLocalizations;
    return [
      if (groupType == GroupType.Selector)
        PopupMenuItem(
          glyph: AppGlyphs.checkCircle,
          label: appLocalizations.select,
          checked: inUse,
          onPressed: () => _handleSelect(ref),
        )
      else if (groupType.isComputedSelected)
        PopupMenuItem(
          glyph: AppGlyphs.pin,
          label: appLocalizations.preferred,
          checked: pinned,
          onPressed: () => _handleSelect(ref),
        ),
      if (addable)
        PopupMenuItem(
          glyph: AppGlyphs.listAdd,
          label: appLocalizations.addToLocalProxies,
          onPressed: () => _handleAddToLocalProxies(ref),
        ),
      PopupMenuItem(
        glyph: AppGlyphs.star,
        label: LiliNodeStore.instance.isFavorite(proxy.name) ? '取消收藏' : '收藏节点',
        checked: LiliNodeStore.instance.isFavorite(proxy.name),
        section: const PopupMenuSection(),
        onPressed: () {
          unawaited(LiliNodeStore.instance.toggleFavorite(proxy.name));
        },
      ),
      PopupMenuItem(
        glyph: AppGlyphs.clock,
        label: '延迟历史',
        onPressed: () => showDelayHistorySheet(context, proxy.name),
      ),
      if (_supportsChainDialer(proxy))
        PopupMenuItem(
          glyph: AppGlyphs.link,
          label: '前置中转',
          checked: liliPresetStore.chainDialerOf(proxy.name) != null,
          onPressed: () => showChainDialerSheet(
            context,
            ref,
            groupName: groupName,
            proxyName: proxy.name,
          ),
        ),
      PopupMenuItem(
        glyph: AppGlyphs.bolt,
        label: appLocalizations.delayTest,
        onPressed: () {
          ref
              .read(proxiesActionProvider.notifier)
              .proxyDelayTest(proxy, testUrl);
        },
      ),
    ];
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ink = context.colorScheme.onSurface;
    final muted = ink.opacity60;
    return Consumer(
      builder: (context, ref, _) {
        final inUse = ref.watch(
          selectedProxyNameProvider(
            groupName,
          ).select((name) => name == proxy.name),
        );
        final pinned =
            groupType.isComputedSelected &&
            ref.watch(
              proxyNameProvider(groupName).select((name) => name == proxy.name),
            );
        final isCustomProfile = ref.watch(
          currentProfileProvider.select(
            (profile) => profile?.type == ProfileType.custom,
          ),
        );
        return AnimatedBuilder(
          animation: Listenable.merge([
            LiliNodeStore.instance.favorites,
            liliPresetStore,
          ]),
          builder: (context, _) => ContextMenuRegion(
            menuItems: _menuItems(
              context,
              ref,
              inUse: inUse,
              pinned: pinned,
              addable: _isAddableToLocal(
                proxy,
                isCustomProfile: isCustomProfile,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Stack(
                children: [
                  LiliGlassCard(
                    borderRadius: BorderRadius.circular(20),
                    blur: 14,
                    active: inUse,
                    padding: EdgeInsets.zero,
                    child: Card(
                      fill: const Color(0x00000000),
                      shape: AppShape.all(20),
                      enterActionsOnRight: true,
                      key: key,
                      onPressed: () => _handleSelect(ref),
                      isSelected: inUse,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      child: Row(
                        spacing: 14,
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            alignment: Alignment.center,
                            decoration: ShapeDecoration(
                              shape: AppShape.full.copyWith(
                                side: BorderSide(
                                  color: inUse
                                      ? context.colorScheme.primary
                                            .withValues(alpha: 0.7)
                                      : ink.withValues(alpha: 0.35),
                                  width: 1.3,
                                ),
                              ),
                              color: ink.withValues(alpha: 0.05),
                            ),
                            child: Text(
                              _regionCodeOf(proxy.name),
                              maxLines: 1,
                              style: AppTextStyle.custom(
                                context,
                                size: 11,
                                leading: 14,
                                weight: FontWeight.w800,
                              ).copyWith(color: ink, letterSpacing: 0.8),
                            ),
                          ),
                          Expanded(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  spacing: 8,
                                  children: [
                                    Flexible(
                                      child: EmojiText(
                                        proxy.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTextStyle.custom(
                                          context,
                                          size: 15,
                                          leading: 20,
                                          weight: inUse
                                              ? FontWeight.w800
                                              : FontWeight.w700,
                                        ).copyWith(color: ink),
                                      ),
                                    ),
                                    LiliGlassPill(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      blur: 8,
                                      child: Text(
                                        proxy.type.toUpperCase(),
                                        maxLines: 1,
                                        style:
                                            AppTextStyle.custom(
                                              context,
                                              size: 8.5,
                                              leading: 11,
                                              weight: FontWeight.w800,
                                            ).copyWith(
                                              color: ink.opacity80,
                                              letterSpacing: 1.6,
                                            ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                _ProxyDesc(
                                  proxy: proxy,
                                  style: AppTextStyle.footnote
                                      .of(context)
                                      .copyWith(
                                        overflow: TextOverflow.ellipsis,
                                        color: muted,
                                      ),
                                ),
                              ],
                            ),
                          ),
                          if (pinned)
                            GlyphIcon(Glyphs.pin, size: 18, color: ink),
                          _FavoriteStar(proxyName: proxy.name),
                          _DelayText(
                            proxy: proxy,
                            testUrl: testUrl,
                            alignment: Alignment.centerRight,
                          ),
                          AnimatedSize(
                            duration: midDuration,
                            curve: Curves.easeOutCubic,
                            child: AnimatedSwitcher(
                              duration: midDuration,
                              transitionBuilder: (child, animation) =>
                                  ScaleTransition(
                                    scale: animation,
                                    child: FadeTransition(
                                      opacity: animation,
                                      child: child,
                                    ),
                                  ),
                              child: inUse
                                  ? Container(
                                      key: const ValueKey('check'),
                                      width: 19,
                                      height: 19,
                                      alignment: Alignment.center,
                                      decoration: ShapeDecoration(
                                        shape: AppShape.full.copyWith(
                                          side: BorderSide(
                                            color: context
                                                .colorScheme
                                                .primary,
                                            width: 1.4,
                                          ),
                                        ),
                                        color: context.colorScheme.primary
                                            .withValues(alpha: 0.12),
                                      ),
                                      child: GlyphIcon(
                                        AppGlyphs.check,
                                        size: 11,
                                        color: context.colorScheme.primary,
                                      ),
                                    )
                                  : const SizedBox.shrink(
                                      key: ValueKey('no-check'),
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ProxyDesc extends ConsumerWidget {
  const _ProxyDesc({required this.proxy, required this.style});

  final Proxy proxy;
  final TextStyle style;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isGroup = GroupType.values.any((type) => type.name == proxy.type);
    final nodeName = isGroup
        ? ref.watch(
            realSelectedProxyStateProvider(
              proxy.name,
            ).select((state) => state.proxyName),
          )
        : proxy.name;
    final desc = isGroup && nodeName != proxy.name
        ? nodeName
        : proxy.providerName ?? '';
    final front = liliPresetStore.chainDialerOf(proxy.name);
    final text = front == null
        ? desc
        : desc.isEmpty
        ? '⛓︎ 前置 $front'
        : '⛓︎ 前置 $front · $desc';
    if (text.isEmpty) {
      return const SizedBox(height: 18);
    }
    return EmojiText(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
  }
}

class _DelayText extends ConsumerStatefulWidget {
  const _DelayText({
    required this.proxy,
    required this.testUrl,
    required this.alignment,
  });

  final Proxy proxy;
  final String? testUrl;
  final Alignment alignment;

  @override
  ConsumerState<_DelayText> createState() => _DelayTextState();
}

class _DelayTextState extends ConsumerState<_DelayText> {
  final FocusNode _focusNode = SkipTraversalFocusNode();
  bool _isFocused = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_handleFocusChange);
  }

  @override
  void dispose() {
    _focusNode.removeListener(_handleFocusChange);
    _focusNode.dispose();
    super.dispose();
  }

  void _handleFocusChange() {
    final isFocused = _focusNode.hasPrimaryFocus;
    if (isFocused == _isFocused) {
      return;
    }
    setState(() {
      _isFocused = isFocused;
    });
  }

  void _handleTestCurrentDelay() {
    ref
        .read(proxiesActionProvider.notifier)
        .proxyDelayTest(widget.proxy, widget.testUrl);
  }

  Widget _withFocusRing(BuildContext context, Widget child) {
    if (!_isFocused) {
      return child;
    }
    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        Positioned(
          top: -2,
          right: -3,
          bottom: -2,
          left: -3,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: ShapeDecoration(
                shape: AppShape.xs.copyWith(
                  side: focusRingSide(context.colorScheme),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final ink = context.colorScheme.onSurface;
    final delay = ref.watch(
      delayProvider(proxyName: widget.proxy.name, testUrl: widget.testUrl),
    );
    final phase = ref.watch(
      delayTestPhaseProvider(
        proxyName: widget.proxy.name,
        testUrl: widget.testUrl,
      ),
    );
    final cells = delay == null ? 0 : _delayCells(delay);
    final delayColor = liliDelayColor(context, delay);
    final scale = Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 2.5,
      children: [
        for (var i = 0; i < 5; i++)
          Container(
            width: 3,
            height: 9,
            decoration: ShapeDecoration(
              color: i < cells ? delayColor : null,
              shape: AppShape.none.copyWith(
                side: BorderSide(
                  color: i < cells ? delayColor : ink.withValues(alpha: 0.30),
                  width: 1,
                ),
              ),
            ),
          ),
      ],
    );
    final Widget value;
    if (phase != null || delay == null) {
      value = SizedBox(
        height: 23,
        width: 23,
        child: _withFocusRing(context, switch (phase) {
          DelayTestPhase.running => const ActivityIndicator(size: 20),
          DelayTestPhase.queued => GlyphIcon(
            AppGlyphs.clock,
            size: 20,
            color: ink.opacity38,
          ),
          null => HoverTooltip(
            message: context.appLocalizations.delayTest,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _handleTestCurrentDelay,
              child: GlyphIcon(AppGlyphs.bolt, size: 20, color: ink.opacity60),
            ),
          ),
        }),
      );
    } else if (delay > 0) {
      value = _withFocusRing(
        context,
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: '$delay',
                style: AppTextStyle.custom(
                  context,
                  size: 19,
                  leading: 23,
                  weight: FontWeight.w600,
                ).copyWith(color: delayColor),
              ),
              TextSpan(
                text: ' MS',
                style: AppTextStyle.custom(
                  context,
                  size: 9,
                  leading: 11,
                  weight: FontWeight.w600,
                ).copyWith(color: ink.opacity60, letterSpacing: 1.2),
              ),
            ],
          ),
          maxLines: 1,
        ),
      );
    } else {
      value = _withFocusRing(
        context,
        Text(
          delayFailureText(delay, context.appLocalizations),
          maxLines: 1,
          style: AppTextStyle.custom(
            context,
            size: 15,
            leading: 23,
            weight: FontWeight.w700,
          ).copyWith(color: delayColor, overflow: TextOverflow.ellipsis),
        ),
      );
    }
    return Actions(
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            _handleTestCurrentDelay();
            return null;
          },
        ),
      },
      child: Focus(
        focusNode: _focusNode,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: phase != null
              ? null
              : delay == null
              ? _handleTestCurrentDelay
              : () => showDelayHistorySheet(context, widget.proxy.name),
          child: FadeBox(
            alignment: widget.alignment,
            child: delay != null && phase == null && delay > 0
                ? LiliGlassPill(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 1.5,
                    ),
                    blur: 10,
                    accent: delayColor,
                    active: true,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      spacing: 2,
                      children: [value, scale],
                    ),
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    spacing: 2,
                    children: [value, scale],
                  ),
          ),
        ),
      ),
    );
  }
}

/// Outline star; a favorite fills solid in the page ink (black on white,
/// white on black), so the state reads without any color.
class _FavoriteStar extends StatelessWidget {
  const _FavoriteStar({required this.proxyName});

  final String proxyName;

  @override
  Widget build(BuildContext context) {
    final ink = context.colorScheme.onSurface;
    return ValueListenableBuilder<Set<String>>(
      valueListenable: LiliNodeStore.instance.favorites,
      builder: (context, favorites, _) {
        final isFavorite = favorites.contains(proxyName);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            unawaited(LiliNodeStore.instance.toggleFavorite(proxyName));
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
            child: GlyphIcon(
              AppGlyphs.star,
              size: 18,
              fill: isFavorite ? 1 : 0,
              color: isFavorite ? ink : ink.opacity38,
            ),
          ),
        );
      },
    );
  }
}

/// 链式代理选择：给节点设一个前置中转（先连前置，再经它连本节点）。
/// 选择存在 shared_preferences，模板每次生成配置时写 dialer-proxy，
/// 订阅更新不会冲掉；选完立刻重新应用配置。
void showChainDialerSheet(
  BuildContext context,
  WidgetRef ref, {
  required String groupName,
  required String proxyName,
}) {
  unawaited(
    showNestedSheet<void>(
      context,
      builder: (_) =>
          _ChainDialerSheet(groupName: groupName, proxyName: proxyName),
    ),
  );
}

class _ChainDialerSheet extends ConsumerWidget {
  const _ChainDialerSheet({required this.groupName, required this.proxyName});

  final String groupName;
  final String proxyName;

  Future<void> _pick(BuildContext context, WidgetRef ref, String? front) async {
    if (front != null) {
      if (front == proxyName) {
        dialogs.showBanner('不能把节点自己设为前置', level: BannerLevel.warning);
        return;
      }
      if (liliChainSettingCreatesCycle(
        liliPresetStore.chainDialers,
        proxyName,
        front,
      )) {
        dialogs.showBanner(
          '不能设为 $front：会形成链式循环（$proxyName → $front → …）',
          level: BannerLevel.warning,
        );
        return;
      }
    }
    await liliPresetStore.setChainDialer(proxyName, front);
    final saved = liliPresetStore.chainDialerOf(proxyName);
    if (front != null && saved != front) {
      dialogs.showBanner('前置中转保存失败，请重试', level: BannerLevel.error);
      return;
    }
    // 立刻重新生成并应用配置，不用等下次启动/切换订阅。
    ref
        .read(setupActionProvider.notifier)
        .applyProfileDebounce(force: true, silence: true);
    if (context.mounted) {
      Navigator.of(context).pop();
    }
    dialogs.showBanner(
      front == null ? '已清除前置中转，正在重新应用配置' : '前置中转已设为 $front，正在重新应用配置',
      level: BannerLevel.success,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ink = context.colorScheme.onSurface;
    final muted = ink.opacity60;
    final groups = ref.watch(groupsProvider);
    final currentGroup = groups.getGroup(groupName);
    final front = liliPresetStore.chainDialerOf(proxyName);
    // 候选：当前组其他内联节点 + 其他策略组。排除自己、proxy-provider
    // 节点（不在内联 proxies 里）和嵌套组；并用完整环检测（含 3 节点
    // 以上的环）把会绕回本节点的候选提前去掉。
    final dialers = liliPresetStore.chainDialers;
    final nodeCandidates = <String>[
      for (final proxy in currentGroup?.all ?? const <Proxy>[])
        if (proxy.name != proxyName &&
            _supportsChainDialer(proxy) &&
            !liliChainSettingCreatesCycle(dialers, proxyName, proxy.name))
          proxy.name,
    ];
    final groupCandidates = <String>[
      for (final group in groups)
        if (group.name != groupName &&
            group.name != proxyName &&
            group.hidden != true &&
            !liliChainSettingCreatesCycle(dialers, proxyName, group.name))
          group.name,
    ];

    Widget sectionTitle(String title) => Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 6),
      child: Text(
        title,
        style: AppTextStyle.footnote
            .of(context)
            .copyWith(color: muted, letterSpacing: 1.2),
      ),
    );

    Widget candidateRow(String name, {String? subtitle}) {
      final selected = front == name;
      return ListItem(
        leading: Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: ShapeDecoration(
            shape: AppShape.full.copyWith(
              side: BorderSide(color: ink, width: selected ? 2 : 1.2),
            ),
          ),
          child: GlyphIcon(AppGlyphs.link, size: 15, color: ink),
        ),
        title: EmojiText(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyle.subheadline
              .of(context)
              .copyWith(
                color: ink,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
              ),
        ),
        subtitle: subtitle == null
            ? null
            : Text(
                subtitle,
                style: AppTextStyle.footnote.of(context).copyWith(color: muted),
              ),
        trailing: selected
            ? GlyphIcon(AppGlyphs.check, size: 18, color: ink)
            : null,
        onTap: () => unawaited(_pick(context, ref, name)),
      );
    }

    return DetailSheet(
      title: '前置中转',
      child: ListView(
        padding: context.listInsets.page(
          top: context.sectionsTopPadding,
          bottom: 20 + context.bottomInset,
        ),
        children: [
          Text(
            proxyName,
            style: AppTextStyle.custom(
              context,
              size: 16,
              leading: 22,
              weight: FontWeight.w800,
            ).copyWith(color: ink),
          ),
          const SizedBox(height: 6),
          Text(
            front == null
                ? '还没设前置。选一个节点或策略组后，流量会先连它、再经它连这个节点（链式代理）。'
                : '当前前置：$front。点其他候选可更换，点下面可清除。',
            style: AppTextStyle.footnote
                .of(context)
                .copyWith(color: muted, height: 1.5),
          ),
          if (front != null) ...[
            sectionTitle('清除'),
            ListItem(
              leading: Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: ShapeDecoration(
                  shape: AppShape.full.copyWith(
                    side: BorderSide(color: ink, width: 1.2),
                  ),
                ),
                child: GlyphIcon(AppGlyphs.close, size: 15, color: ink),
              ),
              title: Text(
                '清除前置中转',
                style: AppTextStyle.subheadline
                    .of(context)
                    .copyWith(color: ink, fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                '恢复直连这个节点',
                style: AppTextStyle.footnote.of(context).copyWith(color: muted),
              ),
              onTap: () => unawaited(_pick(context, ref, null)),
            ),
          ],
          if (groupCandidates.isNotEmpty) ...[
            sectionTitle('策略组'),
            for (final name in groupCandidates)
              candidateRow(name, subtitle: '经这个策略组当前选中的节点中转'),
          ],
          if (nodeCandidates.isNotEmpty) ...[
            sectionTitle('当前组节点'),
            for (final name in nodeCandidates) candidateRow(name),
          ],
          const SizedBox(height: 18),
          Text(
            '说明：前置设置按节点名保存，订阅更新后自动重新合并，不会被冲掉。'
            '如果节点来自 proxy-provider（不在订阅的 proxies 列表里），'
            '内核配置里没有它的定义，前置不会生效。',
            style: AppTextStyle.footnote
                .of(context)
                .copyWith(color: muted, height: 1.5),
          ),
        ],
      ),
    );
  }
}
