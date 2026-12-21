import 'dart:async';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/common/lili_node_store.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'tab.dart';

class ProxiesView extends ConsumerStatefulWidget {
  const ProxiesView({super.key, this.picker = false});

  /// Leaves the bar only its search and delay test, for picking a proxy from a
  /// sheet.
  final bool picker;

  @override
  ConsumerState<ProxiesView> createState() => _ProxiesViewState();
}

class _ProxiesViewState extends ConsumerState<ProxiesView> {
  final GlobalKey<ProxiesTabViewState> _proxiesTabKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    LiliNodeStore.instance.autoSample.addListener(_handleAutoSample);
  }

  @override
  void dispose() {
    LiliNodeStore.instance.autoSample.removeListener(_handleAutoSample);
    super.dispose();
  }

  void _handleAutoSample() {
    if (mounted) {
      setState(() {});
    }
  }

  // The same instance on every build, so the bar changing with the current
  // group or its delay test leaves the page alone.
  late final _tabView = ProxiesTabView(key: _proxiesTabKey);

  void _updateStyle(
    ProxiesStyleProps Function(ProxiesStyleProps state) update,
  ) {
    ref.read(proxiesStyleSettingProvider.notifier).update(update);
  }

  List<PopupMenuItem> _buildMenuItems(
    BuildContext context,
    ProxiesStyleProps style,
  ) {
    final appLocalizations = context.appLocalizations;
    return [
      _optionsMenuItem(
        glyph: AppGlyphs.sort,
        label: appLocalizations.sort,
        section: const PopupMenuSection(),
        options: ProxiesSortType.values,
        value: style.sortType,
        textOf: (type) => switch (type) {
          ProxiesSortType.none => appLocalizations.defaultText,
          ProxiesSortType.delay => appLocalizations.delay,
          ProxiesSortType.name => appLocalizations.name,
        },
        onSelected: (type) =>
            _updateStyle((state) => state.copyWith(sortType: type)),
      ),
      PopupMenuItem(
        glyph: AppGlyphs.eyeOff,
        label: appLocalizations.hideTimeoutProxies,
        checked: style.hideTimeoutProxies,
        section: const PopupMenuSection(),
        onPressed: () => _updateStyle(
          (state) =>
              state.copyWith(hideTimeoutProxies: !state.hideTimeoutProxies),
        ),
      ),
      PopupMenuItem(
        glyph: AppGlyphs.bolt,
        label: '仅测速当前组（不切换）',
        section: const PopupMenuSection(),
        onPressed: () {
          _proxiesTabKey.currentState?.delayTestCurrentGroup();
        },
      ),
      PopupMenuItem(
        glyph: AppGlyphs.clock,
        label: '定时采样选中节点（30分钟）',
        checked: LiliNodeStore.instance.autoSample.value,
        onPressed: () {
          unawaited(
            LiliNodeStore.instance.setAutoSample(
              !LiliNodeStore.instance.autoSample.value,
            ),
          );
        },
      ),
    ];
  }

  void _onSearch(String value) {
    ref.read(queryProvider(QueryTag.proxies).notifier).value = value;
  }

  @override
  Widget build(BuildContext context) {
    final style = ref.watch(proxiesStyleSettingProvider);
    final isLoading = ref.watch(loadingProvider(LoadingTag.proxies));
    final isInit = ref.watch(initProvider);
    final isUnlisted =
        !isInit &&
        ref.watch(
          currentGroupsStateProvider.select((state) => state.value.isEmpty),
        );
    final picker = widget.picker;
    final locateAction = IconButtonData(
      glyph: AppGlyphs.locate,
      onPressed: () {
        _proxiesTabKey.currentState?.scrollToGroupSelected();
      },
      tooltip: context.appLocalizations.scrollToSelected,
    );
    return LiliGlassBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        isLoading: isLoading || !isInit,
      resizeToAvoidBottomInset: false,
      searchActions: [if (!picker) locateAction],
      iconActions: [if (!picker) locateAction],
      menuItems: picker ? const [] : _buildMenuItems(context, style),
      title: picker ? context.appLocalizations.proxies : null,
      titleWidget: picker
          ? null
          : Text(
              context.appLocalizations.proxies,
              style: AppTextStyle.custom(
                context,
                size: 34,
                leading: 41,
                weight: FontWeight.w800,
              ).copyWith(color: context.colorScheme.onSurface),
            ),
      searchState: AppBarSearchState(onSearch: _onSearch),
      body: isUnlisted
          ? const SizedBox.shrink()
          : Builder(
              builder: (context) => AppBarClearance(
                child: Column(
                  children: [
                    if (!picker) const _LiliDelayRecorder(),
                    const _ProxiesHeader(),
                    Expanded(child: _tabView),
                    _DelayTestButton(
                      onPressed: () {
                        _proxiesTabKey.currentState
                            ?.delayTestAndSelectBestCurrentGroup();
                      },
                    ),
                  ],
                ),
              ),
            ),
      ),
    );
  }
}

/// The English subtitle and current selection on the left, the total node
/// count in large thin numerals on the right, under the page title.
class _ProxiesHeader extends ConsumerWidget {
  const _ProxiesHeader();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ink = context.colorScheme.onSurface;
    final muted = ink.opacity60;
    final state = ref.watch(proxiesTabStateProvider);
    final groups = state.groups;
    final count = ref.watch(
      groupsProvider.select((all) {
        final names = <String>{};
        for (final group in all) {
          for (final proxy in group.all) {
            final type = proxy.type.toLowerCase();
            if (GroupTypeExtension.getGroupType(proxy.type) == null &&
                type != 'direct' &&
                type != 'reject') {
              names.add(proxy.name);
            }
          }
        }
        return names.length;
      }),
    );
    String? currentLine;
    if (groups.isNotEmpty) {
      final group = groups.firstWhere(
        (group) => group.name == state.currentGroupName,
        orElse: () => groups.first,
      );
      final selected = ref.watch(selectedProxyNameProvider(group.name));
      final delay = selected == null || selected.isEmpty
          ? null
          : ref.watch(
              delayProvider(proxyName: selected, testUrl: group.testUrl),
            );
      currentLine = [
        group.name,
        if (selected != null && selected.isNotEmpty) selected,
        if (delay != null && delay > 0) '$delay ms',
      ].join(' \u00b7 ');
    }
    final tone = LiliGlassTone.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        context.contentTopPadding - context.appBarInset,
        24,
        2,
      ),
      child: LiliGlassCard(
        borderRadius: BorderRadius.circular(22),
        blur: 14,
        shadow: false,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          spacing: 16,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      LiliGlowDot(
                        size: 5,
                        color: ink,
                        glow: !tone.monochrome,
                      ),
                      const SizedBox(width: 7),
                      Text(
                        'PROXIES',
                        maxLines: 1,
                        style: AppTextStyle.custom(
                          context,
                          size: 10,
                          leading: 13,
                          weight: FontWeight.w700,
                        ).copyWith(color: muted, letterSpacing: 4.4),
                      ),
                    ],
                  ),
                  if (currentLine != null) ...[
                    const SizedBox(height: 4),
                    EmojiText(
                      currentLine,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyle.footnote
                          .of(context)
                          .copyWith(color: muted),
                    ),
                  ],
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  context.appLocalizations.proxies,
                  maxLines: 1,
                  style: AppTextStyle.custom(
                    context,
                    size: 10,
                    leading: 13,
                    weight: FontWeight.w700,
                  ).copyWith(color: muted, letterSpacing: 3),
                ),
                Text(
                  '$count',
                  maxLines: 1,
                  style: AppTextStyle.custom(
                    context,
                    size: 30,
                    leading: 34,
                    weight: FontWeight.w200,
                  ).copyWith(color: ink),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DelayTestButton extends ConsumerWidget {
  const _DelayTestButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasGroups = ref.watch(
      proxiesTabStateProvider.select((state) => state.groups.isNotEmpty),
    );
    if (!hasGroups) {
      return const SizedBox.shrink();
    }
    final isTesting = ref.watch(currentGroupDelayTestingProvider);
    final pending = ref.watch(
      pendingDelayTestsProvider.select((state) => state.length),
    );
    final total = ref.watch(
      proxiesTabStateProvider.select((state) {
        for (final group in state.groups) {
          if (group.name == state.currentGroupName) {
            return group.all.length;
          }
        }
        return 0;
      }),
    );
    final ink = context.colorScheme.onSurface;
    final label = !isTesting
        ? '测速并选最优'
        : total > 0
        ? '测速中 ${(total - pending).clamp(0, total)}/$total'
        : '测速中…';
    return Padding(
      padding: EdgeInsets.fromLTRB(24, 10, 24, 16 + context.bottomInset),
      child: LiliGlassCard(
        borderRadius: BorderRadius.circular(999),
        blur: 16,
        active: true,
        glow: !isTesting,
        padding: const EdgeInsets.symmetric(vertical: 15),
        onTap: isTesting ? null : onPressed,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 10,
          children: [
            if (isTesting) const ActivityIndicator(size: 18),
            Text(
              label,
              style: AppTextStyle.callout
                  .of(context, emphasized: true)
                  .copyWith(color: ink, letterSpacing: 3),
            ),
          ],
        ),
      ),
    );
  }
}

PopupMenuItem _optionsMenuItem<T>({
  required Glyph glyph,
  required String label,
  required List<T> options,
  required T value,
  required String Function(T option) textOf,
  required ValueSetter<T> onSelected,
  PopupMenuSection? section,
}) {
  return PopupMenuItem(
    glyph: glyph,
    label: label,
    section: section,
    subItems: [
      for (final option in options)
        PopupMenuItem(
          label: textOf(option),
          checked: option == value,
          onPressed: () => onSelected(option),
        ),
    ],
  );
}

/// Feeds the delay-history store from the delay map and, when the menu
/// switch is on, re-tests the selected node every 30 minutes while this
/// page is alive and the app is in the foreground. The record hook lives
/// here because the proxies action is a part file and cannot import the
/// store; every probe result lands in the delay map either way.
class _LiliDelayRecorder extends ConsumerStatefulWidget {
  const _LiliDelayRecorder();

  @override
  ConsumerState<_LiliDelayRecorder> createState() => _LiliDelayRecorderState();
}

class _LiliDelayRecorderState extends ConsumerState<_LiliDelayRecorder>
    with WidgetsBindingObserver {
  Timer? _timer;
  bool _wasSampling = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(LiliNodeStore.instance.ensureLoaded());
    ref.listenManual(delayDataSourceProvider, _recordDiff);
    LiliNodeStore.instance.autoSample.addListener(_syncTimer);
    _wasSampling = LiliNodeStore.instance.autoSample.value;
    _syncTimer();
  }

  @override
  void dispose() {
    LiliNodeStore.instance.autoSample.removeListener(_syncTimer);
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _recordDiff(DelayMap? previous, DelayMap next) {
    for (final entry in next.entries) {
      final before = previous?[entry.key];
      for (final delay in entry.value.entries) {
        final value = delay.value;
        if (value != null && value > 0 && before?[delay.key] != value) {
          LiliNodeStore.instance.recordDelay(delay.key, value);
        }
      }
    }
  }

  void _syncTimer() {
    final sampling = LiliNodeStore.instance.autoSample.value;
    _timer?.cancel();
    _timer = null;
    if (sampling) {
      _timer = Timer.periodic(
        const Duration(minutes: 30),
        (_) => _sampleSelected(),
      );
      if (!_wasSampling) {
        _sampleSelected();
      }
    }
    _wasSampling = sampling;
  }

  void _sampleSelected() {
    if (!mounted ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    final groupName = ref.read(
      proxiesTabControllerStateProvider.select(
        (state) => state.currentGroupName,
      ),
    );
    if (groupName == null) {
      return;
    }
    final group = ref.read(groupsProvider).getGroup(groupName);
    final selected = ref.read(selectedProxyNameProvider(groupName));
    if (group == null || selected == null || selected.isEmpty) {
      return;
    }
    for (final proxy in group.all) {
      if (proxy.name == selected) {
        unawaited(
          ref
              .read(proxiesActionProvider.notifier)
              .proxyDelayTest(proxy, group.testUrl),
        );
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
