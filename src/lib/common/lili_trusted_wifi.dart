import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 可信 Wi-Fi：连上名单里的 SSID 自动关代理，离开后恢复关之前的状态。
/// 默认关；设置存在 shared_preferences，键名固定，别改。
const liliTrustedWifiEnabledKey = 'lili_trusted_wifi_enabled';
const liliTrustedWifiListKey = 'lili_trusted_wifi_list';

/// 用户手动打开代理的时间戳：可信 Wi-Fi 状态机据此区分「手动打开」
/// 与「开机/自动恢复拉起」，30 秒窗口只对后者生效。
DateTime? _manualProxyToggleAt;

/// 用户主动切换代理时调用（首页大按钮、托盘、磁贴等）。
void markLiliManualProxyToggle() {
  _manualProxyToggleAt = DateTime.now();
}

bool _consumeManualProxyToggle() {
  final at = _manualProxyToggleAt;
  _manualProxyToggleAt = null;
  if (at == null) return false;
  return DateTime.now().difference(at) <= const Duration(seconds: 15);
}

class LiliTrustedWifiStore extends ChangeNotifier {
  LiliTrustedWifiStore._();

  static final instance = LiliTrustedWifiStore._();

  bool _enabled = false;
  List<String> _ssids = const [];
  bool _loaded = false;
  Future<void>? _loading;

  bool get enabled => _enabled;
  List<String> get ssids => _ssids;
  bool get loaded => _loaded;

  Future<void> load() {
    return _loading ??= () async {
      try {
        final prefs = await SharedPreferences.getInstance();
        _enabled = prefs.getBool(liliTrustedWifiEnabledKey) ?? false;
        _ssids = List.unmodifiable(
          prefs.getStringList(liliTrustedWifiListKey) ?? const <String>[],
        );
      } catch (_) {
        _enabled = false;
        _ssids = const [];
      }
      _loaded = true;
      notifyListeners();
    }();
  }

  Future<void> setEnabled(bool value) async {
    if (_enabled == value && _loaded) return;
    _enabled = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(liliTrustedWifiEnabledKey, value);
  }

  Future<void> addSsid(String ssid) async {
    final name = ssid.trim();
    if (name.isEmpty || _ssids.contains(name)) return;
    await _saveList([..._ssids, name]);
  }

  Future<void> removeSsid(String ssid) async {
    if (!_ssids.contains(ssid)) return;
    await _saveList(_ssids.where((item) => item != ssid).toList());
  }

  Future<void> _saveList(List<String> list) async {
    _ssids = List.unmodifiable(list);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(liliTrustedWifiListKey, list);
  }
}

final liliTrustedWifi = LiliTrustedWifiStore.instance;

/// 边沿触发的状态机：只在「进入可信 SSID」那一刻自动关、离开那一刻恢复。
/// 用户在可信 Wi-Fi 下手动开关不会被抢：手动重新打开后清掉「是我关的」标记，
/// 离开时不再动；手动打开（进网时本来关着）离开时也不会被关掉。
class LiliTrustedWifiController {
  LiliTrustedWifiController({
    required bool Function() isRunning,
    required void Function(bool running) setRunning,
    Duration debounce = const Duration(milliseconds: 1500),
  }) : _isRunning = isRunning,
       _setRunning = setRunning,
       _debounce = debounce;

  final bool Function() _isRunning;
  final void Function(bool running) _setRunning;
  final Duration _debounce;

  Timer? _timer;
  String? _pendingSsid;
  bool _hasPending = false;

  /// 上次已判定的 SSID；null 表示不在 Wi-Fi / 读不到。
  String? _lastSsid;
  bool _evaluated = false;
  bool _onTrusted = false;
  bool _weTurnedOff = false;

  /// 进入可信网时代理还没起来（如开机恢复中）：它在窗口内起来也要关。
  /// 用户手动打开不算自动恢复，不抢。
  DateTime? _enteredTrustedAt;
  static const _autoOffWindow = Duration(seconds: 30);

  /// 最近一次 SSID 判定时拿到的可信名单，用来识别「刚进可信网、
  /// 判定还在防抖中」时的手动打开。
  List<String> _trustedSsids = const [];

  /// 当前这次运行是用户在可信网下手动打开的，不自动关。
  bool _manualOnTrusted = false;

  bool get weTurnedOff => _weTurnedOff;
  bool get onTrusted => _onTrusted;

  /// 网络变化时喂当前 SSID（读不到传 null）。防抖 + 同值去重，
  /// 避免 Wi-Fi 漫游/重连时反复开关。
  void onSsidChanged(String? ssid, List<String> trustedSsids) {
    _trustedSsids = trustedSsids;
    if (_evaluated && ssid == _lastSsid && !_hasPending) return;
    _pendingSsid = ssid;
    _hasPending = true;
    _timer?.cancel();
    _timer = Timer(_debounce, () {
      _timer = null;
      if (!_hasPending) return;
      _hasPending = false;
      _evaluate(_pendingSsid, trustedSsids);
    });
  }

  /// 名单变化后立刻按当前 SSID 重判（不等下一次网络变化）。
  void reevaluate(List<String> trustedSsids) {
    _trustedSsids = trustedSsids;
    _timer?.cancel();
    _timer = null;
    _hasPending = false;
    _evaluate(_lastSsid, trustedSsids, force: true);
  }

  void _evaluate(
    String? ssid,
    List<String> trustedSsids, {
    bool force = false,
  }) {
    if (!force && _evaluated && ssid == _lastSsid) return;
    _evaluated = true;
    _lastSsid = ssid;
    final trusted = ssid != null && trustedSsids.contains(ssid);
    if (trusted && !_onTrusted) {
      _onTrusted = true;
      if (_manualOnTrusted) {
        // 判定还在防抖时用户已经手动打开：不抢，也不留自动关窗口。
        _manualOnTrusted = false;
        _enteredTrustedAt = null;
      } else if (_isRunning()) {
        _enteredTrustedAt = DateTime.now();
        _weTurnedOff = true;
        _setRunning(false);
      } else {
        // 等开机/自动恢复拉起（只有这种自动启动才在窗口内被关掉）。
        _enteredTrustedAt = DateTime.now();
      }
    } else if (!trusted && _onTrusted) {
      _onTrusted = false;
      _enteredTrustedAt = null;
      _manualOnTrusted = false;
      if (_weTurnedOff) {
        _weTurnedOff = false;
        if (!_isRunning()) {
          _setRunning(true);
        }
      }
    }
  }

  /// 代理开关状态变化：我们在可信网下关掉后用户手动打开，清标记不抢；
  /// 用户手动打开时清掉自动关窗口，只有自动恢复拉起才在窗口内被关。
  void onRunningChanged(bool running) {
    final manual = _consumeManualProxyToggle();
    if (!running) {
      _manualOnTrusted = false;
      return;
    }
    if (manual) {
      _enteredTrustedAt = null;
      _weTurnedOff = false;
      final pending = _pendingSsid;
      if (_onTrusted ||
          (pending != null && _trustedSsids.contains(pending))) {
        _manualOnTrusted = true;
      }
      return;
    }
    if (!_onTrusted) return;
    if (_weTurnedOff) {
      // 我们关掉后代理又被拉起（非手动兜底）：清标记，不抢。
      _weTurnedOff = false;
      return;
    }
    final enteredAt = _enteredTrustedAt;
    if (enteredAt != null &&
        DateTime.now().difference(enteredAt) <= _autoOffWindow) {
      _weTurnedOff = true;
      _enteredTrustedAt = null;
      _setRunning(false);
    }
  }

  /// 功能关闭：是我们关的就当场恢复，并重置边沿，下次开启重新判定。
  void onDisabled() {
    _timer?.cancel();
    _timer = null;
    _hasPending = false;
    _evaluated = false;
    _lastSsid = null;
    _onTrusted = false;
    _enteredTrustedAt = null;
    _manualOnTrusted = false;
    _trustedSsids = const [];
    if (_weTurnedOff) {
      _weTurnedOff = false;
      if (!_isRunning()) {
        _setRunning(true);
      }
    }
  }

  void dispose() {
    _timer?.cancel();
    _timer = null;
  }
}
