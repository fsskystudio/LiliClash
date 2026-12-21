import 'dart:async';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/common/lili_preset.dart';
import 'package:fl_clash/common/lili_trusted_wifi.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/plugins/wifi_ssid.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:fl_clash/plugins/app.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rust_api/rust_api.dart' show NetworkState, networkChanges;

typedef SsidReader = Future<String?> Function();

class ConnectivityManager extends ConsumerStatefulWidget {
  final Function(NetworkState state)? onConnectivityChanged;
  final Stream<NetworkState>? connectivityStream;
  final SsidReader? readSsid;
  final Widget child;

  const ConnectivityManager({
    super.key,
    this.onConnectivityChanged,
    this.connectivityStream,
    this.readSsid,
    required this.child,
  });

  @override
  ConsumerState<ConnectivityManager> createState() =>
      _ConnectivityManagerState();
}

class _ConnectivityManagerState extends ConsumerState<ConnectivityManager> {
  late final StreamSubscription subscription;
  late final SsidReader _readSsid = widget.readSsid ?? wifiSsidManager.getSsid;

  int _ssidRequestId = 0;
  bool _onWifi = false;

  late final _trustedWifi = LiliTrustedWifiController(
    isRunning: () => ref.read(isStartProvider),
    setRunning: (running) =>
        unawaited(ref.read(setupActionProvider.notifier).setRunning(running)),
  );
  bool _trustedWasEnabled = false;
  Timer? _widgetSnapshotTimer;
  String? _lastWidgetSnapshot;

  // 自动测速选最优（lili_auto_best_node）：连接启动 / Wi-Fi 与移动网络切换
  // 后防抖 15 秒再测；运行中跳过，且两次运行至少隔 15 秒，不会来回循环。
  static const _autoBestDelay = Duration(seconds: 15);
  Timer? _autoBestTimer;
  DateTime? _autoBestLastRun;
  bool _autoBestRunning = false;
  bool? _lastWifi;

  @override
  void initState() {
    super.initState();
    final stream =
        widget.connectivityStream ??
        (system.isAndroid ? app!.networkChanges : networkChanges());
    subscription = stream.listen(_handleResults);
    ref.listenManual(excludeSSIDsProvider.select((state) => state.isNotEmpty), (
      previous,
      next,
    ) {
      if (previous != next) {
        unawaited(_updateSsid());
      }
    });
    ref.listenManual(
      locationPermissionsProvider.select(
        (permission) => permission == WifiSsidPermission.granted,
      ),
      (previous, next) {
        if (previous != next) {
          unawaited(_updateSsid());
        }
      },
    );
    // 可信 Wi-Fi：设置变化时同步判定；手动开关代理时通知状态机别抢。
    // 只在 Android 上启用（「我的」页的入口也仅 Android 显示）；桌面端
    // 不启动这个状态机，避免按 Wi-Fi 名自动关代理。
    if (system.isAndroid) {
      liliTrustedWifi.addListener(_syncTrustedWifi);
      unawaited(liliTrustedWifi.load());
    }
    unawaited(liliPresetStore.ensureLoaded());
    ref.listenManual(isStartProvider, (previous, next) {
      if (previous != next) {
        if (system.isAndroid) {
          _trustedWifi.onRunningChanged(next);
        }
        // 连接启动（false -> true）后安排一次自动测速选最优。
        if (previous == false && next) {
          _scheduleAutoBest();
        }
      }
      _scheduleWidgetSnapshot();
    });
    // 桌面小组件快照：节点/延迟/模式变化时写一份给原生小组件读。
    if (system.isAndroid) {
      ref.listenManual(groupsProvider, (_, _) => _scheduleWidgetSnapshot());
      ref.listenManual(
        selectedMapProvider,
        (_, _) => _scheduleWidgetSnapshot(),
      );
      ref.listenManual(
        delayDataSourceProvider,
        (_, _) => _scheduleWidgetSnapshot(),
      );
      ref.listenManual(
        patchClashConfigProvider.select((state) => state.mode),
        (_, _) => _scheduleWidgetSnapshot(),
      );
      _scheduleWidgetSnapshot();
    }
  }

  void _syncTrustedWifi() {
    if (!system.isAndroid || !mounted) return;
    final enabled = liliTrustedWifi.enabled;
    if (!enabled) {
      if (_trustedWasEnabled) {
        _trustedWifi.onDisabled();
      }
      _trustedWasEnabled = false;
      return;
    }
    if (!_trustedWasEnabled) {
      _trustedWasEnabled = true;
      // 刚开启：立刻读一次当前 SSID 判定，不等下一次网络变化。
      unawaited(_updateSsid());
    } else {
      // 名单增删：按当前 SSID 立刻重判。
      _trustedWifi.reevaluate(liliTrustedWifi.ssids);
    }
  }

  void _scheduleWidgetSnapshot() {
    if (!system.isAndroid) return;
    _widgetSnapshotTimer?.cancel();
    _widgetSnapshotTimer = Timer(
      const Duration(milliseconds: 400),
      () => unawaited(_writeWidgetSnapshot()),
    );
  }

  Future<void> _writeWidgetSnapshot() async {
    if (!mounted) return;
    final mode = ref.read(
      patchClashConfigProvider.select((state) => state.mode),
    );
    // 代理停掉后清空节点/延迟快照，小组件不要继续显示上次的节点和延迟。
    if (!ref.read(isStartProvider)) {
      if (_lastWidgetSnapshot == '__stopped__') return;
      _lastWidgetSnapshot = '__stopped__';
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove('lili_widget_node');
        await prefs.remove('lili_widget_delay');
        await const MethodChannel(
          '$packageName/lili_widget',
        ).invokeMethod<void>('refresh');
      } catch (_) {
        // 小组件刷新失败不影响代理本身。
      }
      return;
    }
    var node = '—';
    int? delay;
    if (mode == Mode.direct) {
      node = '直连';
    } else {
      final groups = ref.read(groupsProvider);
      final preferred = mode == Mode.global
          ? 'GLOBAL'
          : ref.read(
              currentProfileProvider.select(
                (profile) => profile?.currentGroupName,
              ),
            );
      final group =
          groups.getGroup(preferred ?? '') ??
          groups.where((item) => item.hidden != true).firstOrNull ??
          groups.firstOrNull;
      if (group != null) {
        final selectedMap = ref.read(selectedMapProvider);
        final selected = group.getCurrentSelectedName(
          selectedMap[group.name] ?? '',
        );
        node = selected.isEmpty ? group.name : selected;
        final testUrl = ref.read(
          patchClashConfigProvider.select((state) => state.testUrl),
        );
        final delayState = computeProxyDelayState(
          proxyName: group.name,
          testUrl: testUrl,
          groups: groups,
          selectedMap: selectedMap,
          delayMap: ref.read(delayDataSourceProvider),
        );
        // 0 表示没测过/测不到，小组件显示 —，不编造。
        delay = delayState.delay > 0 ? delayState.delay : null;
      }
    }
    final snapshot = '$node|${delay ?? ''}';
    if (snapshot == _lastWidgetSnapshot) return;
    _lastWidgetSnapshot = snapshot;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('lili_widget_node', node);
      if (delay == null) {
        await prefs.remove('lili_widget_delay');
      } else {
        await prefs.setInt('lili_widget_delay', delay);
      }
      await const MethodChannel(
        '$packageName/lili_widget',
      ).invokeMethod<void>('refresh');
    } catch (_) {
      // 小组件刷新失败不影响代理本身。
    }
  }

  void _handleResults(NetworkState state) {
    final previousWifi = _lastWifi;
    _lastWifi = state.wifi;
    _onWifi = state.wifi;
    unawaited(_updateSsid());
    // Wi-Fi <-> 移动网络/其他切换：只在代理运行中安排自动测速选最优。
    if (previousWifi != null &&
        previousWifi != state.wifi &&
        ref.read(isStartProvider)) {
      _scheduleAutoBest();
    }
    widget.onConnectivityChanged?.call(state);
  }

  /// 15 秒防抖：切网/连接抖动期间重复触发会重置计时器，最终只测一次。
  void _scheduleAutoBest() {
    if (_autoBestRunning) return;
    _autoBestTimer?.cancel();
    _autoBestTimer = Timer(_autoBestDelay, () {
      _autoBestTimer = null;
      unawaited(_runAutoBest());
    });
  }

  Future<void> _runAutoBest() async {
    if (!mounted || _autoBestRunning) return;
    await liliPresetStore.ensureLoaded();
    if (!mounted || !liliPresetStore.autoBestNode) return;
    if (!ref.read(isStartProvider)) return;
    final now = DateTime.now();
    final last = _autoBestLastRun;
    if (last != null && now.difference(last) < _autoBestDelay) return;
    final groupName = _activeSelectorGroupName();
    if (groupName == null) return;
    _autoBestRunning = true;
    _autoBestLastRun = now;
    try {
      await ref
          .read(proxiesActionProvider.notifier)
          .delayTestAndSelectBest(groupName);
    } catch (error) {
      commonPrint.log(
        'auto best node failed: $error',
        logLevel: LogLevel.warning,
      );
    } finally {
      _autoBestRunning = false;
    }
  }

  /// 当前生效的 Selector 组：全局模式是 GLOBAL；规则模式取订阅页当前页签，
  /// 不是 Selector（例如 url-test）时退回第一个可见的 Selector 组。
  String? _activeSelectorGroupName() {
    final mode = ref.read(
      patchClashConfigProvider.select((state) => state.mode),
    );
    if (mode == Mode.direct) return null;
    final groups = ref.read(groupsProvider);
    if (groups.isEmpty) return null;
    final profileGroup = ref.read(
      currentProfileProvider.select((profile) => profile?.currentGroupName),
    );
    final preferred = mode == Mode.global ? GroupName.GLOBAL.name : profileGroup;
    Group? group = preferred == null ? null : groups.getGroup(preferred);
    if (group == null || group.type != GroupType.Selector) {
      group = groups
          .where(
            (item) => item.hidden != true && item.type == GroupType.Selector,
          )
          .firstOrNull;
    }
    if (group == null || group.type != GroupType.Selector) return null;
    return group.name;
  }

  Future<void> _updateSsid() async {
    final requestId = ++_ssidRequestId;
    // The SSID costs a blocking platform call and a location permission on
    // Android, macOS and Windows, and nothing reads it until a network is
    // excluded or trusted Wi-Fi is on.
    if (!_onWifi ||
        ref.read(safeModeProvider) ||
        (ref.read(excludeSSIDsProvider).isEmpty &&
            !(system.isAndroid && liliTrustedWifi.enabled))) {
      _publishSsid(requestId, null);
      return;
    }
    try {
      final ssid = await _readSsid();
      if (_publishSsid(requestId, ssid)) {
        commonPrint.log('Wi-fi SSID: $ssid', logLevel: LogLevel.info);
      }
    } catch (error) {
      commonPrint.log(
        'Unable to read the Wi-Fi SSID: $error',
        logLevel: LogLevel.warning,
      );
      _publishSsid(requestId, null);
    }
  }

  bool _publishSsid(int requestId, String? ssid) {
    if (requestId != _ssidRequestId || !mounted) {
      return false;
    }
    ref.read(currentSSIDProvider.notifier).value = ssid;
    if (system.isAndroid && liliTrustedWifi.enabled) {
      _trustedWifi.onSsidChanged(ssid, liliTrustedWifi.ssids);
    }
    return true;
  }

  @override
  void dispose() {
    subscription.cancel();
    liliTrustedWifi.removeListener(_syncTrustedWifi);
    _trustedWifi.dispose();
    _widgetSnapshotTimer?.cancel();
    _autoBestTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return widget.child;
  }
}
