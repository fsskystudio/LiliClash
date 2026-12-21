import 'package:fl_clash/common/lili_preset.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('applyLiliTemplate', () {
    setUp(() async {
      // 单例 store 跨测试缓存内存值，每个用例前把 prefs 和缓存都清回默认。
      SharedPreferences.setMockInitialValues({});
      await liliPresetStore.reload();
    });

    test('pins DNS and prepends custom rules over a subscription config', () {
      final result = applyLiliTemplate({
        'dns': {
          'enable': false,
          'nameserver': ['8.8.8.8'],
        },
        'rules': ['MATCH,Proxy'],
      });
      final dns = result['dns'] as Map;
      expect(dns['enable'], isTrue);
      expect(dns['enhanced-mode'], 'fake-ip');
      expect(dns['nameserver'], contains('https://doh.pub/dns-query'));
      expect(dns['cache-algorithm'], 'arc');
      expect(result['tcp-concurrent'], isTrue);
      expect(result['unified-delay'], isTrue);
      expect((result['rules'] as List).first, liliCustomRules.first);
      expect((result['rules'] as List).last, 'MATCH,Proxy');
    });

    test('stretches health checks and enables lazy on auto groups', () {
      final result = applyLiliTemplate({
        'proxy-groups': [
          {'name': 'Auto', 'type': 'url-test', 'interval': 60},
          {'name': 'Smart', 'type': 'smart', 'tolerance': 20},
          {'name': 'Pick', 'type': 'select'},
        ],
        'proxy-providers': {
          'sub': {
            'type': 'http',
            'health-check': {'interval': 30},
          },
        },
      });
      final groups = result['proxy-groups'] as List;
      expect((groups[0] as Map)['interval'], liliHealthCheckMinInterval);
      expect((groups[0] as Map)['lazy'], isTrue);
      expect((groups[0] as Map)['tolerance'], 50);
      expect((groups[1] as Map)['tolerance'], 20);
      expect((groups[2] as Map).containsKey('interval'), isFalse);
      final health =
          ((result['proxy-providers'] as Map)['sub'] as Map)['health-check']
              as Map;
      expect(health['interval'], liliHealthCheckMinInterval);
      expect(health['lazy'], isTrue);
    });

    test('chain dialer lands only on valid inline proxy targets', () async {
      SharedPreferences.setMockInitialValues({});
      await liliPresetStore.setChainDialer('Node A', 'Front Group');
      await liliPresetStore.setChainDialer('Pick', 'Node B');
      await liliPresetStore.setChainDialer('Node B', 'Missing Node');
      addTearDown(() async {
        await liliPresetStore.setChainDialer('Node A', null);
        await liliPresetStore.setChainDialer('Pick', null);
        await liliPresetStore.setChainDialer('Node B', null);
      });
      final result = applyLiliTemplate({
        'proxies': [
          {'name': 'Node A', 'type': 'ss'},
          {'name': 'Node B', 'type': 'ss'},
        ],
        'proxy-groups': [
          {'name': 'Pick', 'type': 'select'},
          {'name': 'Front Group', 'type': 'select'},
        ],
      });
      final proxies = result['proxies'] as List;
      expect((proxies[0] as Map)['dialer-proxy'], 'Front Group');
      // 前置不存在：跳过，不影响配置。
      expect((proxies[1] as Map).containsKey('dialer-proxy'), isFalse);
      final groups = result['proxy-groups'] as List;
      // 策略组上的 dialer-proxy 会被 Concord 忽略，不再写。
      expect((groups[0] as Map).containsKey('dialer-proxy'), isFalse);
      expect((groups[1] as Map).containsKey('dialer-proxy'), isFalse);
    });

    test('three-node chain cycles are skipped without breaking the config',
        () async {
      SharedPreferences.setMockInitialValues({});
      await liliPresetStore.setChainDialer('Node A', 'Node B');
      await liliPresetStore.setChainDialer('Node B', 'Node C');
      await liliPresetStore.setChainDialer('Node C', 'Node A');
      await liliPresetStore.setChainDialer('Node D', 'Node E');
      addTearDown(() async {
        for (final name in ['Node A', 'Node B', 'Node C', 'Node D']) {
          await liliPresetStore.setChainDialer(name, null);
        }
      });
      final result = applyLiliTemplate({
        'proxies': [
          {'name': 'Node A', 'type': 'ss'},
          {'name': 'Node B', 'type': 'ss'},
          {'name': 'Node C', 'type': 'ss'},
          {'name': 'Node D', 'type': 'ss'},
          {'name': 'Node E', 'type': 'ss'},
        ],
        'proxy-groups': [
          {'name': 'Pick', 'type': 'select'},
        ],
      });
      final proxies = result['proxies'] as List;
      for (final proxy in proxies.take(3)) {
        expect((proxy as Map).containsKey('dialer-proxy'), isFalse);
      }
      // 合法的一条照写，环里的整组跳过。
      expect((proxies[3] as Map)['dialer-proxy'], 'Node E');
    });

    test('cycle helper catches three-node loops', () {
      final dialers = {'A': 'B', 'B': 'C'};
      expect(liliChainSettingCreatesCycle(dialers, 'C', 'A'), isTrue);
      expect(liliChainSettingCreatesCycle(dialers, 'C', 'DIRECT'), isFalse);
    });

    test('preset blacklist covers the named domestic apps', () {
      expect(
        liliPresetRejectPackages,
        containsAll([
          'com.tencent.mm',
          'com.eg.android.AlipayGphone',
          'com.sankuai.meituan',
        ]),
      );
    });

    test('block quic + cdn direct + real ip mode prepend rules in order',
        () async {
      await liliPresetStore.setRealIpMode(true);
      await liliPresetStore.setBlockQuic(true);
      await liliPresetStore.setCdnDirect(true);
      final result = applyLiliTemplate({
        'dns': {'enable': false},
        'rules': ['MATCH,Proxy'],
      });
      final dns = result['dns'] as Map;
      expect(dns['enable'], isTrue);
      expect(dns['enhanced-mode'], 'redir-host');
      expect(dns['nameserver'], contains('https://doh.pub/dns-query'));

      final rules = (result['rules'] as List).cast<String>();
      expect(liliQuicRejectRule, 'AND,((NETWORK,UDP),(DST-PORT,443)),REJECT');
      expect(rules.first, liliQuicRejectRule);
      expect(rules[1], liliCdnDirectRules.first);
      expect(
        rules,
        containsAll(<String>[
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
        ]),
      );
      // 所有前置规则都排在自定义规则和订阅自带规则之前。
      final customIndex = rules.indexOf(liliCustomRules.first);
      expect(customIndex, 1 + liliCdnDirectRules.length);
      expect(rules.indexOf(liliQuicRejectRule), lessThan(customIndex));
      expect(
        rules.indexOf(liliCdnDirectRules.last),
        lessThan(customIndex),
      );
      expect(rules.last, 'MATCH,Proxy');
    });

    test('override disabled leaves subscription config alone but keeps chain dialers',
        () async {
      await liliPresetStore.setOverrideEnabled(false);
      await liliPresetStore.setRealIpMode(true);
      await liliPresetStore.setBlockQuic(true);
      await liliPresetStore.setCdnDirect(true);
      await liliPresetStore.setChainDialer('Node A', 'Front Group');
      final result = applyLiliTemplate({
        'dns': {'enable': false, 'enhanced-mode': 'normal'},
        'tcp-concurrent': false,
        'proxies': [
          {'name': 'Node A', 'type': 'ss'},
        ],
        'proxy-groups': [
          {'name': 'Auto', 'type': 'url-test', 'interval': 60},
          {'name': 'Front Group', 'type': 'select'},
        ],
        'proxy-providers': {
          'sub': {
            'type': 'http',
            'health-check': {'interval': 30},
          },
        },
        'rules': ['MATCH,Proxy'],
      });
      final dns = result['dns'] as Map;
      expect(dns['enable'], isFalse);
      expect(dns['enhanced-mode'], 'normal');
      expect(result['tcp-concurrent'], isFalse);
      expect(result.containsKey('unified-delay'), isFalse);
      final group = (result['proxy-groups'] as List).first as Map;
      expect(group['interval'], 60);
      expect(group.containsKey('lazy'), isFalse);
      expect(group.containsKey('tolerance'), isFalse);
      final health =
          ((result['proxy-providers'] as Map)['sub'] as Map)['health-check']
              as Map;
      expect(health['interval'], 30);
      expect(health.containsKey('enable'), isFalse);
      expect(result['rules'], ['MATCH,Proxy']);
      // 链式代理是逐节点设置，覆写关闭时仍照常写入。
      final proxy = (result['proxies'] as List).first as Map;
      expect(proxy['dialer-proxy'], 'Front Group');
    });

    test('boost settings have sane defaults and persist to prefs', () async {
      expect(liliBlockQuicKey, 'lili_block_quic');
      expect(liliAutoBestNodeKey, 'lili_auto_best_node');
      expect(liliCdnDirectKey, 'lili_cdn_direct');
      expect(liliOverrideEnabledKey, 'lili_override_enabled');
      expect(liliRealIpModeKey, 'lili_real_ip_mode');
      expect(liliPresetStore.overrideEnabled, isTrue);
      expect(liliPresetStore.realIpMode, isFalse);
      expect(liliPresetStore.blockQuic, isFalse);
      expect(liliPresetStore.cdnDirect, isFalse);
      expect(liliPresetStore.autoBestNode, isFalse);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(liliOverrideEnabledKey), isNull);

      await liliPresetStore.setOverrideEnabled(false);
      await liliPresetStore.setRealIpMode(true);
      await liliPresetStore.setBlockQuic(true);
      await liliPresetStore.setCdnDirect(true);
      await liliPresetStore.setAutoBestNode(true);
      expect(prefs.getBool(liliOverrideEnabledKey), isFalse);
      expect(prefs.getBool(liliRealIpModeKey), isTrue);
      expect(prefs.getBool(liliBlockQuicKey), isTrue);
      expect(prefs.getBool(liliCdnDirectKey), isTrue);
      expect(prefs.getBool(liliAutoBestNodeKey), isTrue);

      // reload 后从 prefs 恢复同样的值（配置包导入后也走这一步）。
      await liliPresetStore.reload();
      expect(liliPresetStore.overrideEnabled, isFalse);
      expect(liliPresetStore.realIpMode, isTrue);
      expect(liliPresetStore.blockQuic, isTrue);
      expect(liliPresetStore.cdnDirect, isTrue);
      expect(liliPresetStore.autoBestNode, isTrue);
    });
  });
}
