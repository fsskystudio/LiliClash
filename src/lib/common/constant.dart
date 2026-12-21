// ignore_for_file: constant_identifier_names

import 'dart:io';
import 'dart:math';

import 'package:collection/collection.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:flutter/widgets.dart';

import 'layout.dart';
import 'system.dart';

/// Subscription servers match it in the User-Agent and the Helper accepts a
/// Core socket only under a directory of this name.
const appName = 'FlClash';

/// User-visible name of this build; [appName] stays the internal
/// identifier subscription servers and the Helper match on.
const displayAppName = '狸哩clash';

/// The status card's glow while su is granted stays off until the card shows
/// something that needs root again.
const suAccessGlowShown = false;

const appHelperService = 'FlClashHelperService';
const coreManifestName = 'manifest.json';
const browserUa =
    'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36';
const packageName = 'com.follow.clash';
final unixSocketPath = _privateSocketPath();
final windowsPipeName = '\\\\.\\pipe\\FlClashCore_${_randomId()}';
const helperPort = 47890;
const helperServiceKey =
    'SYSTEM\\CurrentControlSet\\Services\\$appHelperService';
const helperPortKey = '$helperServiceKey\\Runtime';
const helperPortValue = 'Port';
const helperSocketPath = '/run/flclash/helper.sock';
const helperUnitName = 'flclash-helper.service';
const helperUnitPath = '/etc/systemd/system/$helperUnitName';
const linuxUrlHandlerDesktopId = 'flclash-url-handler.desktop';
const helperProtocolVersionHeader = 'x-flclash-helper-protocol';
final helperProtocolVersion = Platform.isWindows ? '10' : '7';
const maxTextScale = 1.4;
const minTextScale = 0.8;

const safeModeBuild = bool.fromEnvironment('SAFE_MODE');

const disclaimerVersion = 1;

String _privateSocketPath() {
  final runtime = Platform.environment['XDG_RUNTIME_DIR'];
  final String base;
  if (Platform.isLinux) {
    base = runtime != null && RegExp(r'^/run/user/\d{1,10}$').hasMatch(runtime)
        ? runtime
        : '/tmp';
  } else {
    base = runtime == null || runtime.isEmpty
        ? Directory.systemTemp.path
        : runtime;
  }
  return '$base/$appName/${_randomId()}.sock';
}

String _randomId() {
  final random = Random.secure();
  return List.generate(
    16,
    (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
}

/// Depends on [context]'s text scaler, so the caller rebuilds when the system
/// font scale changes.
double systemTextScaleOf(BuildContext context) {
  MediaQuery.textScalerOf(context);
  return WidgetsBinding.instance.platformDispatcher.textScaleFactor;
}

/// Milliseconds one manual delay test may take. The Core uses the longest
/// health-check timeout the config declares for the address instead, so a probe
/// can outlast the guard below.
const delayTestTimeoutOptions = [500, 1000, 2000, 5000, 8000];

const defaultDelayTestTimeout = 8000;

const delayTestGuardDuration = Duration(seconds: 30);

const delayTimedOutValue = -1;

const probeTimeoutDuration = Duration(seconds: 10);

/// Spans a config load, whose providers, rule sets and url-test picks land
/// over a few seconds, so a route moving with each costs one probe more.
const probeThrottleDuration = Duration(seconds: 5);

/// Covers a burst of route changes: a network switch reports more than once,
/// a launch applies the config and starts the listeners back to back, and
/// groups re-pick one after another.
const probeMoveSettleDuration = Duration(milliseconds: 300);

/// How long after a failure that came back early a watched probe target is
/// asked the once more that confirms it.
const probeConfirmDelay = Duration(seconds: 1);

const downloadTimeoutDuration = Duration(seconds: 20);

/// A healthy source answers within a second; past this the outbound is down.
const outboundIpTimeoutDuration = Duration(seconds: 6);

/// Each test in flight holds one of the 200 requests the Core admits at once.
const maxConcurrentDelayTests = 32;
const maxConcurrentImports = 4;
const maxConcurrentIconLoads = 8;

/// The largest well an app's icon fills: a desktop detail header's.
const appIconExtent = 52.0;

const renderThrottleDuration = Duration(milliseconds: 300);
const defaultUpdateDuration = Duration(days: 1);
const MMDB = 'GEOIP.metadb';
const ASN = 'ASN.mmdb';
const GEOSITE = 'GEOSITE.dat';

final double kHeaderHeight = getWindowHeaderHeight(
  isDesktop: system.isDesktop,
  isMacOS: system.isMacOS,
);
const profilesDirectoryName = 'profiles';
const coreTempDirectoryName = 'temp';
const providersDirectoryName = 'providers';
const proxiesProviderDirectoryName = 'proxies';
const rulesProviderDirectoryName = 'rules';

/// The Core reads the CA here, and map-local files only from [mitmResourcesDirectoryName].
const mitmDirectoryName = 'mitm';
const mitmModulesDirectoryName = 'modules';
const mitmResourcesDirectoryName = 'resources';

const localhost = '127.0.0.1';
const clashConfigKey = 'clash_config';
const configKey = 'config';
const systemDnsRecordKey = 'system_dns_record';
const bootRecordKey = 'boot_record';
const appliedConfigMd5Key = 'applied_config_md5';
const hostCredentialKey = 'host_credential';
const repository = 'concord-net/FlClash';
const maxMobileWidth = 600;
const maxLaptopWidth = 840;
const defaultTestUrl = 'https://www.gstatic.com/generate_204';

const shareLinkSchemes = {
  'hysteria',
  'hysteria2',
  'hy2',
  'hysteria2+realm',
  'hy2+realm',
  'tuic',
  'trojan',
  'vless',
  'vmess',
  'ss',
  'ssr',
  'socks',
  'socks5',
  'socks5h',
  'anytls',
  'mierus',
};

const stringListEquality = ListEquality<String>();
const intListEquality = ListEquality<int>();
const ruleListEquality = ListEquality<Rule>();
const scriptListEquality = ListEquality<Script>();
const mitmModuleListEquality = ListEquality<MitmModule>();
const profileListEquality = ListEquality<Profile>();
const proxyGroupsEquality = ListEquality<ProxyGroup>();
const customProxiesEquality = ListEquality<CustomProxy>();
const clashProviderListEquality = ListEquality<ClashProvider>();
const iconSetListEquality = ListEquality<IconSet>();
const hotKeyActionListEquality = ListEquality<HotKeyAction>();
const stringAndStringMapEntryListEquality =
    ListEquality<MapEntry<String, String>>();
const keyboardModifierListEquality = SetEquality<KeyboardModifier>();

const proxiesListStoreKey = PageStorageKey<String>('proxies_list');
const toolsStoreKey = PageStorageKey<String>('tools');
const profilesStoreKey = PageStorageKey<String>('profiles');

/// 狸哩clash 的默认主题色：墨白（纯白 / 纯黑），不掺任何色相。
const defaultPrimaryColor = 0xFF000000;

// 狸色：取自狸哩头像上的紫发、眼睛、鱼鳍和身边的海水，加上腮红与日常小物。
// 与 lib/common/lili_theme.dart 的 LiliAccent 一一对应，改动时两边一起改。
const liliInkColor = 0xFF000000;
const liliLilacColor = 0xFFA98BFA;
const liliVioletColor = 0xFF7C4DFF;
const liliFinColor = 0xFF5D8BF4;
const liliTideColor = 0xFF2FA8B8;
const liliBlushColor = 0xFFFF8FB3;
const liliCoralColor = 0xFFFF7A66;
const liliHoneyColor = 0xFFFFC24B;
const liliMintColor = 0xFF2FCB86;
const liliStarColor = 0xFF8E93A3;

const maxLogsLength = 1024;
const maxRequestsLength = 2000;
const maxDnsQueriesLength = 1024;
const pausedMaxLogsLength = maxLogsLength * 2;
const pausedMaxDnsQueriesLength = maxDnsQueriesLength * 2;

const trafficSampleLength = 30;

/// 狸色预设：墨白在前（默认），其余按头像从头发到背景的顺序排。
const defaultPrimaryColors = <int>[
  liliInkColor,
  liliLilacColor,
  liliVioletColor,
  liliFinColor,
  liliTideColor,
  liliBlushColor,
  liliCoralColor,
  liliHoneyColor,
  liliMintColor,
  liliStarColor,
];

/// 0.9.8 及以前的墨白只有两个色点（黑、白）。
const legacyLiliPrimaryColors = <int>[liliInkColor, 0xFFFFFFFF];

const scriptTemplate = '''
const main = (config) => {
  return config;
}''';

const backupDatabaseName = 'database.sqlite';
const configJsonName = 'config.json';
