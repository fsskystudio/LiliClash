import 'dart:async';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/core/core.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/features/features.dart';
import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'connection_poller.dart';
import 'requests_memory.dart';

String connectionDetailTitle(BuildContext context) {
  final appLocalizations = context.appLocalizations;
  return appLocalizations.details(appLocalizations.connection);
}

class ConnectionsSegmentController {
  final WidgetRef _ref;
  final bool Function() _isMounted;
  final bool Function() _isShowing;
  final void Function(VoidCallback) _updateWhenRouteSettled;
  final VoidCallback _onSelectionGone;

  final rows = ConnectionRows();
  final filters = connectionFilters();
  final selected = ValueNotifier<int?>(null);
  late final menuActions = TrackerMenuActions(
    close: closeConnection,
    onlyApp: _onlyApp,
    hideHost: _hideHost,
  );

  /// The dashboard's sheet can show over this page, each refreshing its own.
  late final _refreshTag = (FunctionTag.requests, this);
  ProviderSubscription<int>? _requestsSubscription;

  var _query = '';
  var _rowsQuery = '';
  var _behind = false;

  ConnectionsSegmentController({
    required WidgetRef ref,
    required RequestsEntry? entry,
    required bool Function() isMounted,
    required bool Function() isShowing,
    required void Function(VoidCallback) updateWhenRouteSettled,
    required VoidCallback onSelectionGone,
  }) : _ref = ref,
       _isMounted = isMounted,
       _isShowing = isShowing,
       _updateWhenRouteSettled = updateWhenRouteSettled,
       _onSelectionGone = onSelectionGone {
    rows
      ..addListener(_offerCounts)
      ..addListener(_dropGone);
    filters.addListener(_showWhere);
    rememberFilters(ref, RequestsSegment.connections, filters, entry: entry);
    follow();
    _requestsSubscription = _ref.listenManual(
      requestsProvider.select((state) => state.revision),
      (_, _) {
        _dropGone();
        _scheduleRefresh();
      },
    );
  }

  CoreController get _core => _ref.read(coreHandlerProvider);

  bool get isSearching =>
      SearchQuery(_query).isNotEmpty || filters.narrowsPastStatus;

  void poll() => pollConnections(_ref);

  void follow() => rows.follow(_ref.read(requestsProvider));

  void catchUpIfBehind() {
    if (!_behind) {
      return;
    }
    _behind = false;
    rows.catchUp(_ref.read(requestsProvider));
  }

  void search(String query) {
    _query = query;
    if (_rowsQuery != _query) {
      _showWhere();
    }
  }

  /// Beside the list, choosing the selected row again empties the pane.
  bool select(TrackerInfo trackerInfo, {required bool split}) {
    if (split && selected.value == trackerInfo.id) {
      selected.value = null;
      return false;
    }
    selected.value = trackerInfo.id;
    return true;
  }

  void selectId(int id) => selected.value = id;

  void clearSelection() => selected.value = null;

  Future<void> closeConnection(TrackerInfo trackerInfo) =>
      _close(() => _core.api.closeConnections(ids: [trackerInfo.id]));

  Future<void> closeActiveConnections(AppLocalizations appLocalizations) async {
    final count = _ref.read(requestsProvider).activeCount;
    if (count == 0) {
      return;
    }
    final confirmed = await dialogs.showMessage(
      title: appLocalizations.closeActiveConnections,
      message: TextSpan(
        text: appLocalizations.closeActiveConnectionsTip(count),
      ),
      confirmText: appLocalizations.close,
      destructive: true,
    );
    if (confirmed == true && _isMounted()) {
      await _close(() => _core.api.closeConnections());
    }
  }

  void dispose() {
    throttler.cancel(_refreshTag);
    _requestsSubscription?.close();
    _requestsSubscription = null;
    rows
      ..removeListener(_offerCounts)
      ..removeListener(_dropGone)
      ..dispose();
    filters
      ..removeListener(_showWhere)
      ..dispose();
    selected.dispose();
  }

  void _scheduleRefresh() {
    throttler.call(_refreshTag, () {
      if (!_isMounted()) {
        return;
      }
      _updateWhenRouteSettled(() {
        if (!_isMounted()) {
          return;
        }
        final log = _ref.read(requestsProvider);
        _behind = !_isShowing() && rows.canDeferUpdate(log);
        if (!_behind) {
          rows.update(log);
        }
      });
    }, duration: renderThrottleDuration);
  }

  void _offerCounts() => filters.offerCounts(rows.counts, () => rows.held);

  void _showWhere() {
    _rowsQuery = _query;
    final searched = trackerInfoQueryMatcher(_query);
    final filtered = filters.shows;
    rows.showWhere(
      searched == null
          ? filtered
          : filtered == null
          ? searched
          : (trackerInfo) => searched(trackerInfo) && filtered(trackerInfo),
      repeatKeyOf: filters.mergesRepeats ? trackerRepeatKeyOf : null,
      order: filters.shownOrder,
    );
  }

  Future<void> _close(Future<void> Function() close) async {
    await globalState.safeRun(close, title: 'close connections');
    if (_isMounted()) {
      _scheduleRefresh();
    }
  }

  /// A filtered-out connection stays selected, as the log or the rows still
  /// hold it.
  void _dropGone() {
    final id = selected.value;
    if (id != null && _infoOf(id) == null) {
      selected.value = null;
      _onSelectionGone();
    }
  }

  TrackerInfo? _infoOf(int id) =>
      _ref.read(requestsProvider)[id] ?? rows.heldInfoOf(id);

  void _onlyApp(TrackerInfo trackerInfo) {
    filters.only(RecordFacetKind.app, trackerInfo.metadata.process);
  }

  void _hideHost(TrackerInfo trackerInfo) {
    final host = trackerInfo.metadata.host;
    filters.addCondition(
      ConnectionCondition(
        ConnectionField.host,
        host.isNotEmpty ? host : trackerInfo.title,
        excludes: true,
      ),
    );
  }
}

class ConnectionsSegmentList extends StatelessWidget {
  final ConnectionsSegmentController controller;
  final ScrollController scrollController;

  const ConnectionsSegmentList({
    super.key,
    required this.controller,
    required this.scrollController,
  });

  @override
  Widget build(BuildContext context) {
    return TrackerClock(
      child: RecordFilterScope(
        onFilter: controller.filters.add,
        child: ListenableBuilder(
          listenable: controller.rows,
          builder: (context, _) {
            final appLocalizations = context.appLocalizations;
            return TrackerRepeats(
              counts: controller.rows.repeats,
              child: RecordFeedView<int>(
                rows: controller.rows,
                isEmpty: controller.rows.shownCount == 0,
                isSearching: controller.isSearching,
                nullStatus: NullStatus(
                  label: controller.filters.status.emptyLabel(appLocalizations),
                  illustration: NullStatusIllustration.connections,
                ),
                controller: scrollController,
                hintAt: (fraction) => switch (controller.rows.atFraction(
                  fraction,
                )) {
                  null => '',
                  final trackerInfo => switch (controller.filters.shownOrder) {
                    ConnectionOrder.time => trackerInfo.start.showFull,
                    ConnectionOrder.total => trackerTotalText(trackerInfo),
                    ConnectionOrder.speed => trackerSpeedText(trackerInfo),
                  },
                },
                following: controller.rows.following,
                onStopFollowing: controller.rows.stopFollowing,
                onFollow: controller.follow,
                onHover: (hovered) => controller.rows.hovered = hovered,
                onPress: (pressed) => controller.rows.pressed = pressed,
                itemBuilder: (id) => _HumanConnectionRow(
                  key: ValueKey(id),
                  rows: controller.rows,
                  id: id,
                  detailTitle: connectionDetailTitle(context),
                  onClose: controller.closeConnection,
                ),
                addAutomaticKeepAlives: false,
              ),
            );
          },
        ),
      ),
    );
  }
}

/// 分流人话版行：一眼看清谁在连、走代理还是直连、命中哪条规则、经过哪个节点。
/// 点按进原详情，长按菜单保留关闭连接/复制/只看此应用等原有入口。
class _HumanConnectionRow extends StatefulWidget {
  final ConnectionRows rows;
  final int id;
  final String detailTitle;
  final ValueChanged<TrackerInfo> onClose;

  const _HumanConnectionRow({
    super.key,
    required this.rows,
    required this.id,
    required this.detailTitle,
    required this.onClose,
  });

  @override
  State<_HumanConnectionRow> createState() => _HumanConnectionRowState();
}

class _HumanConnectionRowState extends State<_HumanConnectionRow> {
  late var _details = widget.rows.detailsOf(widget.id);
  var _due = false;

  @override
  void initState() {
    super.initState();
    widget.rows.rowBuilt(widget.id);
  }

  @override
  void dispose() {
    widget.rows.rowDropped(widget.id);
    super.dispose();
  }

  @override
  void didUpdateWidget(_HumanConnectionRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    final details = widget.rows.detailsOf(widget.id);
    if (identical(details, _details)) return;
    if (!widget.rows.staggersDetails) {
      _details = details;
    } else if (!_due) {
      _due = true;
      widget.rows.later(() {
        _due = false;
        if (mounted) {
          setState(() => _details = widget.rows.detailsOf(widget.id));
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final selection = TrackerSelection.maybeOf(context);
    if (selection == null) return _buildRow(context, selected: false);
    return TrackerSelected(
      id: widget.id,
      builder: (context, selected) => _buildRow(context, selected: selected),
    );
  }

  Widget _buildRow(BuildContext context, {required bool selected}) {
    final colorScheme = context.colorScheme;
    final trackerInfo = _details;
    final metadata = trackerInfo.metadata;
    final muted = colorScheme.onSurface.withValues(alpha: 0.55);
    final route = _routeOf(trackerInfo);
    final host = metadata.host.isNotEmpty
        ? metadata.host
        : trackerEndpointText(metadata.destinationIP, metadata.destinationPort);
    final app = metadata.process.trim();
    final rule = trackerRuleText(context.appLocalizations, trackerInfo);
    final chain = trackerInfo.chains.reversed
        .where((name) => name.isNotEmpty)
        .join(' → ');
    TrackerInfo latest() => widget.rows.heldInfoOf(widget.id) ?? trackerInfo;

    final subtitle = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 3,
      children: [
        Row(
          spacing: 6,
          children: [
            _RouteBadge(route: route),
            if (app.isNotEmpty)
              Flexible(
                child: Text(
                  app,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyle.caption1
                      .of(context)
                      .copyWith(color: muted),
                ),
              ),
          ],
        ),
        Text(
          [
            if (rule.isNotEmpty) '规则 $rule',
            if (chain.isNotEmpty) chain,
            if (!trackerInfo.isActive) '已结束',
            if (trackerInfo.failure != null) '连接失败',
          ].join(' · '),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyle.caption1.of(context).copyWith(color: muted),
        ),
      ],
    );

    final row = DecorationListItem(
      isSelected: selected,
      leading: TrackerAppWell(trackerInfo: trackerInfo, size: 40),
      title: Text(
        host,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTextStyle.subheadline
            .of(context)
            .copyWith(fontWeight: FontWeight.w600),
      ),
      subtitle: subtitle,
      trailing: ListenableBuilder(
        listenable: widget.rows.traffic,
        builder: (context, _) => TrackerTraffic(trackerInfo: latest()),
      ),
      onPressed: () => openTrackerInfo(context, latest(), widget.detailTitle),
    );
    return ContextMenuRegion(
      menuBuilder: (context) =>
          trackerInfoMenuItems(context, latest(), onClose: widget.onClose),
      child: selected ? RecordSelectedRow(child: row) : row,
    );
  }
}

enum _Route { proxy, direct, blocked, unknown }

_Route _routeOf(TrackerInfo trackerInfo) {
  final chains = trackerInfo.chains;
  if (chains.isEmpty) return _Route.unknown;
  if (chains.any((name) => name == 'REJECT' || name == 'REJECT-DROP')) {
    return _Route.blocked;
  }
  if (chains.any((name) => name == 'DIRECT' || name == 'COMPATIBLE')) {
    return _Route.direct;
  }
  return _Route.proxy;
}

/// 黑白描边徽标：实心=走代理，空心=直连，叉=拦截。只用黑白，不上色。
class _RouteBadge extends StatelessWidget {
  final _Route route;

  const _RouteBadge({required this.route});

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final (glyph, label, filled) = switch (route) {
      _Route.proxy => (AppGlyphs.vpn, '走代理', true),
      _Route.direct => (AppGlyphs.send, '直连', false),
      _Route.blocked => (AppGlyphs.block, '已拦截', false),
      _Route.unknown => (AppGlyphs.info, '未知', false),
    };
    final foreground = filled ? colorScheme.surface : colorScheme.onSurface;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: filled ? colorScheme.onSurface : null,
        shape: AppShape.full.copyWith(
          side: BorderSide(color: colorScheme.onSurface, width: 1.2),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 4,
          children: [
            GlyphIcon(glyph, size: 11, color: foreground),
            Text(
              label,
              style: AppTextStyle.caption2
                  .of(context)
                  .copyWith(color: foreground, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}
