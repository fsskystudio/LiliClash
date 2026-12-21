// 狸哩clash 预置：国内 App 黑名单 + 订阅覆写模板。
//
// 这里是唯一需要手改的地方：增删包名、改自定义规则、调测速间隔，
// 都改这个文件，订阅更新不会冲掉（模板在每次生成配置时重新合并）。
// 例外：链式代理（前置中转）和配置包导入的自定义规则存在
// shared_preferences 里（见 LiliPresetStore），同样每次生成时合并。

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

// 预置排除清单：支付、购物、外卖、出行、银行、国服游戏、微信/QQ。
/// 未安装的包名会被 VpnService 安全跳过，只对已安装 App 生效。
const liliPresetRejectPackages = <String>[
  // 社交
  'com.tencent.mm', // 微信
  'com.tencent.mobileqq', // QQ
  'com.sina.weibo', // 微博
  // 支付 / 金融
  'com.eg.android.AlipayGphone', // 支付宝
  'com.unionpay', // 云闪付
  'com.icbc', // 工商银行
  'com.chinamworld.main', // 建设银行
  'com.android.bankabc', // 农业银行
  'com.chinamworld.bocmbci', // 中国银行
  'cmb.pb', // 招商银行
  'com.bankcomm.Bankcomm', // 交通银行
  'com.yitong.mbank.psbc', // 邮储银行
  'com.pingan.paces.ccms', // 平安口袋银行
  'com.cgbchina.xpt', // 广发银行
  'com.ecitic.bank.mobile', // 中信银行
  // 购物
  'com.taobao.taobao', // 淘宝
  'com.tmall.wireless', // 天猫
  'com.jingdong.app.mall', // 京东
  'com.xunmeng.pinduoduo', // 拼多多
  'com.xingin.xhs', // 小红书
  'com.suning.mobile.ebuy', // 苏宁易购
  'com.vipshop', // 唯品会
  // 外卖 / 生活
  'com.sankuai.meituan', // 美团
  'me.ele', // 饿了么
  'com.dianping.v1', // 大众点评
  // 出行
  'com.autonavi.minimap', // 高德地图
  'com.baidu.BaiduMap', // 百度地图
  'com.sdu.didi.psnger', // 滴滴出行
  'com.MobileTicket', // 铁路12306
  'ctrip.android.view', // 携程
  'com.Qunar', // 去哪儿
  // 国服游戏
  'com.tencent.tmgp.sgame', // 王者荣耀
  'com.tencent.tmgp.pubgmhd', // 和平精英
  'com.miHoYo.Yuanshen', // 原神
  'com.miHoYo.hkrpg', // 崩坏：星穹铁道
  'com.tencent.tmgp.cf', // 穿越火线手游
  'com.netease.idv', // 第五人格
  'com.netease.my', // 梦幻西游手游
  'com.tencent.tmgp.dnf', // 地下城与勇士手游
];

/// 自定义规则占位：每次订阅更新后自动前置合并，不会被覆盖。
/// 格式同 Clash rules，目标组名必须在订阅里存在，DIRECT/REJECT 最稳。
const liliCustomRules = <String>[
  'DOMAIN-SUFFIX,alipay.com,DIRECT',
  'DOMAIN-SUFFIX,meituan.com,DIRECT',
  'DOMAIN-SUFFIX,12306.cn,DIRECT',
];

/// 链式代理 map 的存储键：JSON 对象，节点名 -> 前置节点/策略组名。
const liliChainDialersKey = 'lili_chain_dialers';

/// 配置包导入的自定义规则存储键：字符串列表，存在时覆盖
/// [liliCustomRules] 默认值。
const liliCustomRulesKey = 'lili_custom_rules';

/// 加速与分流偏好（shared_preferences，键名固定，配置包自动包含）：
/// - [liliBlockQuicKey]：拦截 UDP 443（QUIC），让流量回落 TCP/HTTPS；
/// - [liliAutoBestNodeKey]：连接 / 切网后自动测速并选当前组最快节点；
/// - [liliCdnDirectKey]：Steam / Apple / 国内镜像大流量 CDN 直连；
/// - [liliOverrideEnabledKey]：订阅覆写总开关，默认开；
/// - [liliRealIpModeKey]：真实 IP 模式，DNS 用 redir-host 替代 fake-ip。
const liliBlockQuicKey = 'lili_block_quic';
const liliAutoBestNodeKey = 'lili_auto_best_node';
const liliCdnDirectKey = 'lili_cdn_direct';
const liliOverrideEnabledKey = 'lili_override_enabled';
const liliRealIpModeKey = 'lili_real_ip_mode';

/// 防 UDP/QUIC 限速规则：匹配 UDP 443 并 REJECT，App 自动回落 TCP/HTTPS。
/// Concord `crates/config/src/rule.rs` 已核实：AND 组合、NETWORK,UDP、
/// DST-PORT,443 与 REJECT 目标均合法（测试里有同形用例）。
const liliQuicRejectRule = 'AND,((NETWORK,UDP),(DST-PORT,443)),REJECT';

/// 大流量 CDN 直连规则：Steam、Apple 更新/App Store、国内开源镜像。
/// DOMAIN-SUFFIX 在 Concord rule.rs 中已核实支持，DIRECT 为内置出站。
const liliCdnDirectRules = <String>[
  'DOMAIN-SUFFIX,steamcontent.com,DIRECT',
  'DOMAIN-SUFFIX,dl.steam.clngaa.com,DIRECT',
  'DOMAIN-SUFFIX,swcdn.apple.com,DIRECT',
  'DOMAIN-SUFFIX,updates.cdn-apple.com,DIRECT',
  'DOMAIN-SUFFIX,iosapps.itunes.apple.com,DIRECT',
  'DOMAIN-SUFFIX,osxapps.itunes.apple.com,DIRECT',
  'DOMAIN-SUFFIX,tuna.tsinghua.edu.cn,DIRECT',
  'DOMAIN-SUFFIX,mirrors.ustc.edu.cn,DIRECT',
  'DOMAIN-SUFFIX,mirrors.aliyun.com,DIRECT',
  'DOMAIN-SUFFIX,mirrors.cloud.tencent.com,DIRECT',
];

/// 内置出站名：不需要在 proxies / proxy-groups 里定义，可用于 dialer-proxy。
const liliBuiltinTargets = <String>{
  'DIRECT',
  'REJECT',
  'COMPATIBLE',
  'PASS',
};

/// 把 [target] 的前置设成 [front] 会不会成环（包含 3 个节点以上的环）。
/// 从 [target] 顺着 [dialers] 的链往下走，走回已访问过的节点就是环。
bool liliChainSettingCreatesCycle(
  Map<String, String> dialers,
  String target,
  String? front,
) {
  if (front == null || front.isEmpty) return false;
  final next = <String, String>{...dialers, target: front};
  final seen = <String>{};
  String? current = target;
  while (current != null) {
    if (!seen.add(current)) return true;
    current = next[current];
  }
  return false;
}

/// 模板合并要用的用户态数据：链式代理 map + 自定义规则覆盖。
/// [applyLiliTemplate] 是同步函数，所以这里维护一份内存缓存；
/// 生成配置前由 setup 流程 await [ensureLoaded] 保证缓存已就绪，
/// 订阅更新时模板每次重新合并，链式设置不会被冲掉。
class LiliPresetStore extends ChangeNotifier {
  LiliPresetStore._() {
    unawaited(ensureLoaded());
  }

  static final LiliPresetStore instance = LiliPresetStore._();

  Map<String, String> _chainDialers = const {};
  List<String>? _customRules;
  bool _blockQuic = false;
  bool _autoBestNode = false;
  bool _cdnDirect = false;
  bool _overrideEnabled = true;
  bool _realIpMode = false;
  Future<void>? _loading;

  /// 节点名 -> 前置名（节点或策略组）。
  Map<String, String> get chainDialers => _chainDialers;

  /// 防 UDP/QUIC 限速（默认关）。
  bool get blockQuic => _blockQuic;

  /// 连接 / 切网自动测速选最优（默认关）。
  bool get autoBestNode => _autoBestNode;

  /// 大流量 CDN 直连（默认关）。
  bool get cdnDirect => _cdnDirect;

  /// 订阅覆写总开关（默认开）。
  bool get overrideEnabled => _overrideEnabled;

  /// 真实 IP 模式：redir-host 替代 fake-ip（默认关，仅覆写开启时生效）。
  bool get realIpMode => _realIpMode;

  String? chainDialerOf(String proxyName) => _chainDialers[proxyName];

  /// 实际生效的自定义规则：导入覆盖优先，否则用代码里的默认值。
  List<String> get effectiveCustomRules => _customRules ?? liliCustomRules;

  Future<void> ensureLoaded() => _loading ??= _load();

  /// 配置包导入直接写了 prefs 时，强制重读一遍缓存。
  Future<void> reload() {
    _loading = _load();
    return _loading!;
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawChain = prefs.getString(liliChainDialersKey);
      if (rawChain != null && rawChain.isNotEmpty) {
        final decoded = jsonDecode(rawChain);
        if (decoded is Map) {
          _chainDialers = Map.unmodifiable({
            for (final entry in decoded.entries)
              if (entry.key is String &&
                  entry.value is String &&
                  (entry.value as String).isNotEmpty &&
                  entry.key != entry.value)
                entry.key as String: entry.value as String,
          });
        }
      } else {
        _chainDialers = const {};
      }
      final rules = prefs.getStringList(liliCustomRulesKey);
      _customRules = rules == null ? null : List.unmodifiable(rules);
      _blockQuic = prefs.getBool(liliBlockQuicKey) ?? false;
      _autoBestNode = prefs.getBool(liliAutoBestNodeKey) ?? false;
      _cdnDirect = prefs.getBool(liliCdnDirectKey) ?? false;
      _overrideEnabled = prefs.getBool(liliOverrideEnabledKey) ?? true;
      _realIpMode = prefs.getBool(liliRealIpModeKey) ?? false;
    } catch (_) {
      // 本地存储坏了不能挡住生成配置，退回默认值。
      _chainDialers = const {};
      _customRules = null;
      _blockQuic = false;
      _autoBestNode = false;
      _cdnDirect = false;
      _overrideEnabled = true;
      _realIpMode = false;
    }
    notifyListeners();
  }

  Future<void> _setBoolFlag(
    String key,
    bool value,
    void Function(bool value) apply,
  ) async {
    await ensureLoaded();
    apply(value);
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(key, value);
    } catch (_) {}
  }

  /// 设置防 UDP/QUIC 限速开关，写入 prefs 并通知界面。
  Future<void> setBlockQuic(bool value) =>
      _setBoolFlag(liliBlockQuicKey, value, (v) => _blockQuic = v);

  /// 设置连接 / 切网自动测速选最优开关。
  Future<void> setAutoBestNode(bool value) =>
      _setBoolFlag(liliAutoBestNodeKey, value, (v) => _autoBestNode = v);

  /// 设置大流量 CDN 直连开关。
  Future<void> setCdnDirect(bool value) =>
      _setBoolFlag(liliCdnDirectKey, value, (v) => _cdnDirect = v);

  /// 设置订阅覆写总开关。
  Future<void> setOverrideEnabled(bool value) =>
      _setBoolFlag(liliOverrideEnabledKey, value, (v) => _overrideEnabled = v);

  /// 设置真实 IP 模式（redir-host）开关。
  Future<void> setRealIpMode(bool value) =>
      _setBoolFlag(liliRealIpModeKey, value, (v) => _realIpMode = v);

  /// 设置/清除某节点的前置中转。[front] 为空或等于节点自身即清除。
  Future<void> setChainDialer(String proxyName, String? front) async {
    await ensureLoaded();
    final next = {..._chainDialers};
    if (front == null || front.isEmpty || front == proxyName) {
      next.remove(proxyName);
    } else {
      next[proxyName] = front;
    }
    _chainDialers = Map.unmodifiable(next);
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      if (next.isEmpty) {
        await prefs.remove(liliChainDialersKey);
      } else {
        await prefs.setString(liliChainDialersKey, jsonEncode(next));
      }
    } catch (_) {}
  }

  /// 写入导入的自定义规则；传 null 恢复代码默认值。
  Future<void> setCustomRules(List<String>? rules) async {
    await ensureLoaded();
    _customRules = rules == null ? null : List.unmodifiable(rules);
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      if (rules == null) {
        await prefs.remove(liliCustomRulesKey);
      } else {
        await prefs.setStringList(liliCustomRulesKey, rules);
      }
    } catch (_) {}
  }
}

/// 全局单例，写法同 liliTrustedWifi。
final liliPresetStore = LiliPresetStore.instance;

/// 策略组健康检查最小间隔（秒）：5 分钟 + lazy，省电和选优速度取平衡，
/// 只在组被使用时测，不后台狂测。
const liliHealthCheckMinInterval = 300;

/// 订阅覆写模板：生成配置时对订阅原始配置做合并。
/// - 总开关 [LiliPresetStore.overrideEnabled] 关着时跳过下面所有模板项，
///   只保留逐节点设置的链式代理；
/// - DNS 固定 fake-ip（真实 IP 模式改 redir-host）+ 国内 DoH，订阅刷新不冲掉；
/// - 策略组/代理提供者健康检查间隔拉长并开 lazy（省电）；
/// - 防 QUIC（UDP 443 REJECT）与大流量 CDN 直连按各自开关前置；
/// - 自定义规则前置（导入覆盖优先于代码默认值）；
/// - 链式代理：只给设了前置且合法的内联节点写 dialer-proxy（前置存在、
///   不成环；不往 proxy-groups 上写，Concord 会忽略）；
/// - rule-provider 只拉长更新间隔，不改 format（.mrs 需源站本身是
///   mrs 内容，硬改 format 会导致规则集下载解析失败）。
Map<String, dynamic> applyLiliTemplate(Map<String, dynamic> config) {
  final result = Map<String, dynamic>.from(config);
  final store = liliPresetStore;

  final chainDialers = store.chainDialers;

  final proxies = result['proxies'];
  final groups = result['proxy-groups'];

  // 合法名字：内联 proxies、proxy-groups、内置出站。proxy-provider 里的
  // 节点不在原始配置列表中，设了也不会命中，不进合法集合。
  final proxyNames = <String>{
    if (proxies is List)
      for (final proxy in proxies)
        if (proxy is Map && proxy['name'] is String) proxy['name'] as String,
  };
  final validNames = <String>{
    ...proxyNames,
    if (groups is List)
      for (final group in groups)
        if (group is Map && group['name'] is String)
          group['name'] as String,
    ...liliBuiltinTargets,
  };

  // 只保留合法条目：目标是内联节点（Concord 忽略 proxy-groups 上的
  // dialer-proxy，所以不往策略组上写），前置存在且不是自己。
  final validChain = <String, String>{};
  for (final entry in chainDialers.entries) {
    final target = entry.key;
    final front = entry.value;
    if (!proxyNames.contains(target)) continue;
    if (front == target || !validNames.contains(front)) continue;
    validChain[target] = front;
  }
  // 环检测（DFS）：顺着前置往下走，回到走过的节点即无效。这样 2 节点
  // 环、3 节点以上的环、以及指向环的链条都会被跳过，不会拖垮整个配置。
  final cyclicTargets = <String>{};
  for (final target in validChain.keys) {
    final seen = <String>{};
    String? current = target;
    while (current != null) {
      if (!seen.add(current)) {
        cyclicTargets.add(target);
        break;
      }
      current = validChain[current];
    }
  }
  validChain.removeWhere((target, _) => cyclicTargets.contains(target));

  if (proxies is List && validChain.isNotEmpty) {
    result['proxies'] = [
      for (final proxy in proxies)
        if (proxy is Map &&
            proxy['name'] is String &&
            validChain[proxy['name']] != null)
          Map<dynamic, dynamic>.from(proxy)
            ..['dialer-proxy'] = validChain[proxy['name']]
        else
          proxy,
    ];
  }

  // 订阅覆写总开关关闭：DNS、速度辅助、健康检查、规则与自定义规则一律
  // 不动，完全按订阅原样走；链式代理是用户逐节点设置，上面已照常生效。
  if (!store.overrideEnabled) {
    return result;
  }

  final dns = result['dns'];
  result['dns'] = <String, dynamic>{
    if (dns is Map) ...dns.cast<String, dynamic>(),
    'enable': true,
    // 真实 IP 模式：redir-host 替代 fake-ip（Concord dns.rs 已核实支持
    // normal / fake-ip / redir-host 三种 enhanced-mode）。
    'enhanced-mode': store.realIpMode ? 'redir-host' : 'fake-ip',
    'nameserver': const [
      'https://doh.pub/dns-query',
      'https://dns.alidns.com/dns-query',
    ],
    'fallback-lazy-query': true,
    'cache-algorithm': 'arc',
  };

  // 速度辅助：并发拨号取最快连接、延迟口径统一（schema 已确认两键）。
  result['tcp-concurrent'] = true;
  result['unified-delay'] = true;

  void tuneHealthCheck(Map<dynamic, dynamic> holder) {
    final interval = holder['interval'];
    if (interval is num && interval < liliHealthCheckMinInterval) {
      holder['interval'] = liliHealthCheckMinInterval;
    } else if (interval == null) {
      holder['interval'] = liliHealthCheckMinInterval;
    }
    holder['lazy'] = true;
  }

  if (groups is List) {
    result['proxy-groups'] = [
      for (final group in groups)
        if (group is Map)
          () {
            final copy = Map<dynamic, dynamic>.from(group);
            final type = copy['type'];
            if (type == 'url-test' ||
                type == 'fallback' ||
                type == 'load-balance' ||
                type == 'smart') {
              tuneHealthCheck(copy);
              // 速度辅助：自动选优容差 50ms，订阅已设则不覆盖。
              if ((type == 'url-test' || type == 'smart') &&
                  copy['tolerance'] == null) {
                copy['tolerance'] = 50;
              }
            }
            return copy;
          }()
        else
          group,
    ];
  }

  final providers = result['proxy-providers'];
  if (providers is Map) {
    result['proxy-providers'] = {
      for (final entry in providers.entries)
        entry.key: () {
          final value = entry.value;
          if (value is! Map) return value;
          final copy = Map<dynamic, dynamic>.from(value);
          final health = copy['health-check'];
          final healthCopy = health is Map
              ? Map<dynamic, dynamic>.from(health)
              : <dynamic, dynamic>{};
          healthCopy['enable'] = true;
          tuneHealthCheck(healthCopy);
          copy['health-check'] = healthCopy;
          return copy;
        }(),
    };
  }

  final ruleProviders = result['rule-providers'];
  if (ruleProviders is Map) {
    result['rule-providers'] = {
      for (final entry in ruleProviders.entries)
        entry.key: () {
          final value = entry.value;
          if (value is! Map) return value;
          final copy = Map<dynamic, dynamic>.from(value);
          final interval = copy['interval'];
          if (interval is num && interval < 86400) {
            copy['interval'] = 86400;
          }
          return copy;
        }(),
    };
  }

  // 规则前置顺序：防 QUIC（UDP 443 优先拦，CDN 也回落 TCP）→ 大流量
  // CDN 直连 → 自定义规则 → 订阅自带规则。
  final rules = result['rules'];
  result['rules'] = <dynamic>[
    if (store.blockQuic) liliQuicRejectRule,
    if (store.cdnDirect) ...liliCdnDirectRules,
    ...store.effectiveCustomRules,
    if (rules is List) ...rules,
  ];

  return result;
}
