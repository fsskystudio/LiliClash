// 狸哩配置包：把订阅链接、分应用黑名单、覆写自定义规则、收藏节点、
// 主题模式和 lili 前缀的本地设置打包成一个 JSON，换机/重装时一键恢复。
//
// 安全边界：只导出上面这些。密码/token 类东西一律不进包（设置收集时
// 按键名再拦一道）；订阅链接本身含凭据，按用户要求包含在内，导出前
// 由界面弹窗提醒保管。导入同样只接受 lili 前缀的设置键，包里塞别的
// 键会被忽略，不会写进 shared_preferences。

import 'dart:convert';

import 'package:fl_clash/common/lili_node_store.dart';
import 'package:fl_clash/common/lili_preset.dart';
import 'package:fl_clash/common/lili_trusted_wifi.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:prism_ui/prism_ui.dart' show ThemeMode;
import 'package:shared_preferences/shared_preferences.dart';

const liliBackupKind = 'lili-config-pack';
const liliBackupVersion = 1;

/// 不进配置包的 lili 设置键：收藏/延迟历史有专门字段或太占地方，
/// 小组件状态和提醒时间戳是运行态，恢复了反而是错的。
const _excludedSettingKeys = <String>{
  'lili.favoriteProxies',
  'lili.delayHistory',
};

const _excludedSettingPrefixes = <String>[
  'lili_widget_',
  'lili_sub_reminder_last_',
  // 更新检查的节流/跳过时间戳是运行态，换机恢复旧值会打乱更新提示。
  'lili_update_',
];

// 「加速与分流」的开关（lili_block_quic / lili_auto_best_node /
// lili_cdn_direct / lili_override_enabled / lili_real_ip_mode）都以 lili_
// 开头且不在上面的排除名单里，所以会随「本地设置」一起导出；
// 导入写完 prefs 后的 liliPresetStore.reload() 会把内存缓存同步成新值。

bool _isSensitiveKey(String key) {
  final lower = key.toLowerCase();
  return lower.contains('password') ||
      lower.contains('token') ||
      lower.contains('secret') ||
      lower.contains('passwd') ||
      lower.contains('credential');
}

bool _isExportableSettingKey(String key) {
  if (!key.startsWith('lili_') && !key.startsWith('lili.')) return false;
  if (_excludedSettingKeys.contains(key)) return false;
  if (_excludedSettingPrefixes.any(key.startsWith)) return false;
  if (_isSensitiveKey(key)) return false;
  return true;
}

/// 导入结果：恢复了几项、跳过几项（订阅已存在）、失败几项，
/// [lines] 是逐项明细，给界面弹窗直接展示。
class LiliBackupImportResult {
  const LiliBackupImportResult({
    required this.restored,
    required this.skipped,
    required this.failed,
    required this.lines,
  });

  final int restored;
  final int skipped;
  final int failed;
  final List<String> lines;
}

/// 收集当前全部可导出内容，返回可直接 jsonEncode 的 Map。
Future<Map<String, dynamic>> buildLiliBackup() async {
  final container = globalState.container;
  await liliPresetStore.ensureLoaded();
  await LiliNodeStore.instance.ensureLoaded();

  final profiles = container.read(profilesProvider);
  final accessControl = container.read(vpnSettingProvider).accessControlProps;
  final themeMode = container.read(themeSettingProvider).themeMode;

  final prefs = await SharedPreferences.getInstance();
  final settings = <String, dynamic>{};
  for (final key in prefs.getKeys()) {
    if (!_isExportableSettingKey(key)) continue;
    final value = prefs.get(key);
    // 只收 JSON 能原样往返的类型。
    if (value is bool || value is int || value is double || value is String) {
      settings[key] = value;
    } else if (value is List) {
      settings[key] = [for (final item in value) item.toString()];
    }
  }

  return {
    'app': 'lili-clash',
    'kind': liliBackupKind,
    'version': liliBackupVersion,
    'exportedAt': DateTime.now().toIso8601String(),
    'subscriptions': [
      for (final profile in profiles)
        if (profile.type == ProfileType.url && profile.url.isNotEmpty)
          {'label': profile.label, 'url': profile.url},
    ],
    'accessControl': {
      'enable': accessControl.enable,
      'mode': accessControl.mode.name,
      'acceptList': accessControl.acceptList,
      'rejectList': accessControl.rejectList,
    },
    'customRules': liliPresetStore.effectiveCustomRules,
    'favorites': LiliNodeStore.instance.favorites.value.toList()..sort(),
    'themeMode': themeMode.name,
    'settings': settings,
  };
}

String liliBackupFileName() {
  final now = DateTime.now();
  String two(int value) => value.toString().padLeft(2, '0');
  return 'lili-clash-config-${now.year}${two(now.month)}${two(now.day)}'
      '-${two(now.hour)}${two(now.minute)}.json';
}

/// 解析并校验配置包。格式不对抛 [FormatException]，message 可直接给用户看。
Map<String, dynamic> decodeLiliBackup(List<int> bytes) {
  final Object? decoded;
  try {
    decoded = jsonDecode(utf8.decode(bytes));
  } catch (_) {
    throw const FormatException('这个文件不是有效的 JSON，选错文件了？');
  }
  if (decoded is! Map<String, dynamic>) {
    throw const FormatException('这个文件不是狸哩配置包。');
  }
  if (decoded['kind'] != liliBackupKind) {
    throw const FormatException('这个文件不是狸哩配置包（kind 对不上）。');
  }
  final version = decoded['version'];
  if (version is! num || version > liliBackupVersion) {
    throw const FormatException('配置包版本太新，先升级狸哩clash 再导入。');
  }
  return decoded;
}

/// 导入前的概览文案，界面拿去做确认弹窗。
String liliBackupSummary(Map<String, dynamic> pack) {
  int countOf(String key) {
    final value = pack[key];
    return value is List ? value.length : 0;
  }

  final settings = pack['settings'];
  return '订阅 ${countOf('subscriptions')} 条 · '
      '收藏节点 ${countOf('favorites')} 个 · '
      '自定义规则 ${countOf('customRules')} 条 · '
      '本地设置 ${settings is Map ? settings.length : 0} 项\n'
      '分应用黑名单、主题模式会覆盖当前设置；'
      '已存在的订阅链接会跳过，不会重复添加。';
}

List<String> _stringList(Object? value) {
  if (value is! List) return const [];
  return [
    for (final item in value)
      if (item is String && item.isNotEmpty) item,
  ];
}

/// 执行恢复。逐项计数，单项失败不挡其他项；订阅放最后逐个添加
/// （addProfileFromLink 会跳到配置页，所以前面都用 container 读状态，
/// 不依赖当前页面还活着）。
Future<LiliBackupImportResult> importLiliBackup(
  Map<String, dynamic> pack,
) async {
  final container = globalState.container;
  var restored = 0;
  var skipped = 0;
  var failed = 0;
  final lines = <String>[];

  void ok(String line) {
    restored++;
    lines.add('✓ $line');
  }

  void fail(String line) {
    failed++;
    lines.add('✗ $line');
  }

  // 分应用黑名单
  final accessControl = pack['accessControl'];
  if (accessControl != null) {
    try {
      if (accessControl is! Map) throw const FormatException('格式不对');
      final mode = AccessControlMode.values.firstWhere(
        (value) => value.name == accessControl['mode'],
        orElse: () => AccessControlMode.rejectSelected,
      );
      container
          .read(vpnSettingProvider.notifier)
          .update(
            (state) => state.copyWith(
              accessControlProps: state.accessControlProps.copyWith(
                enable: accessControl['enable'] == true,
                mode: mode,
                acceptList: _stringList(accessControl['acceptList']),
                rejectList: _stringList(accessControl['rejectList']),
              ),
            ),
          );
      ok('分应用黑名单');
    } catch (_) {
      fail('分应用黑名单');
    }
  }

  // 覆写自定义规则
  if (pack.containsKey('customRules')) {
    try {
      final rules = _stringList(pack['customRules']);
      await liliPresetStore.setCustomRules(rules);
      ok('覆写自定义规则 ${rules.length} 条');
    } catch (_) {
      fail('覆写自定义规则');
    }
  }

  // 收藏节点：写 prefs 的同时更新内存 notifier，节点页立刻生效。
  if (pack.containsKey('favorites')) {
    try {
      final favorites = _stringList(pack['favorites']);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('lili.favoriteProxies', favorites);
      LiliNodeStore.instance.favorites.value = Set.unmodifiable(favorites);
      ok('收藏节点 ${favorites.length} 个');
    } catch (_) {
      fail('收藏节点');
    }
  }

  // 主题模式
  final themeModeName = pack['themeMode'];
  if (themeModeName != null) {
    final mode = ThemeMode.values
        .where((value) => value.name == themeModeName)
        .firstOrNull;
    if (mode == null) {
      fail('主题模式（不认识的值）');
    } else {
      container
          .read(themeSettingProvider.notifier)
          .update((state) => state.copyWith(themeMode: mode));
      ok('主题模式');
    }
  }

  // lili 前缀本地设置（速度/提醒/可信 WiFi/链式代理等）
  final settings = pack['settings'];
  if (settings != null) {
    if (settings is! Map) {
      fail('本地设置（格式不对）');
    } else {
      final prefs = await SharedPreferences.getInstance();
      var settingOk = 0;
      var settingFail = 0;
      for (final entry in settings.entries) {
        final key = entry.key;
        final value = entry.value;
        // 只认自己导出的键范围，包里塞的别的键一律不写。
        if (key is! String || !_isExportableSettingKey(key)) {
          settingFail++;
          continue;
        }
        try {
          if (value is bool) {
            await prefs.setBool(key, value);
          } else if (value is int) {
            await prefs.setInt(key, value);
          } else if (value is double) {
            await prefs.setDouble(key, value);
          } else if (value is String) {
            await prefs.setString(key, value);
          } else if (value is List) {
            await prefs.setStringList(key, _stringList(value));
          } else {
            settingFail++;
            continue;
          }
          settingOk++;
        } catch (_) {
          settingFail++;
        }
      }
      restored += settingOk;
      failed += settingFail;
      lines.add(
        settingFail == 0
            ? '✓ 本地设置 $settingOk 项'
            : '△ 本地设置 $settingOk 项恢复、$settingFail 项失败/忽略',
      );
      // 让各 store 的内存缓存跟上刚写进 prefs 的值。
      await liliPresetStore.reload();
      await _syncTrustedWifi(prefs);
      final autoSample = prefs.getBool('lili.delayAutoSample');
      if (autoSample != null) {
        await LiliNodeStore.instance.setAutoSample(autoSample);
      }
    }
  }

  // 订阅：逐个添加，同 url 已存在跳过。成败以添加后列表里有没有为准
  // （addProfileFromLink 内部吞异常只弹横幅，不抛错）。
  final subscriptions = pack['subscriptions'];
  if (subscriptions != null) {
    if (subscriptions is! List) {
      fail('订阅列表（格式不对）');
    } else {
      final profilesAction = container.read(profilesActionProvider.notifier);
      for (final item in subscriptions) {
        final url = item is Map ? item['url'] : null;
        final label = item is Map ? item['label'] : null;
        if (url is! String || url.isEmpty) {
          fail('一条订阅（链接为空）');
          continue;
        }
        final exists = container
            .read(profilesProvider)
            .any((profile) => profile.url == url);
        if (exists) {
          skipped++;
          lines.add(
            '– 订阅已存在，跳过：${label is String && label.isNotEmpty ? label : url}',
          );
          continue;
        }
        await profilesAction.addProfileFromLink(
          url,
          label: label is String && label.isNotEmpty ? label : null,
        );
        final added = container
            .read(profilesProvider)
            .any((profile) => profile.url == url);
        if (added) {
          ok('订阅：${label is String && label.isNotEmpty ? label : url}');
        } else {
          fail('订阅添加失败：${label is String && label.isNotEmpty ? label : url}');
        }
      }
    }
  }

  // 黑名单/规则/链式代理都进了生成配置，重新应用一次让它们立刻生效。
  container
      .read(setupActionProvider.notifier)
      .applyProfileDebounce(force: true, silence: true);

  return LiliBackupImportResult(
    restored: restored,
    skipped: skipped,
    failed: failed,
    lines: lines,
  );
}

/// 可信 WiFi store 的内存缓存不会自己重读 prefs，导入后按新值对齐。
Future<void> _syncTrustedWifi(SharedPreferences prefs) async {
  try {
    await liliTrustedWifi.load();
    final enabled = prefs.getBool(liliTrustedWifiEnabledKey);
    if (enabled != null && enabled != liliTrustedWifi.enabled) {
      await liliTrustedWifi.setEnabled(enabled);
    }
    final wanted = prefs.getStringList(liliTrustedWifiListKey);
    if (wanted != null) {
      for (final ssid in liliTrustedWifi.ssids.toList()) {
        if (!wanted.contains(ssid)) {
          await liliTrustedWifi.removeSsid(ssid);
        }
      }
      for (final ssid in wanted) {
        await liliTrustedWifi.addSsid(ssid);
      }
    }
  } catch (_) {
    // 对齐失败不影响已写入的 prefs，重启后自然生效。
  }
}
