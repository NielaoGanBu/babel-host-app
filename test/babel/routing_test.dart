import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaml/yaml.dart';

const _outbounds = {
  'proxies': [
    {'name': 'Tokyo', 'type': 'ss'},
    {'name': 'Hong Kong', 'type': 'vmess'},
    {'name': '本地', 'type': 'direct'},
  ],
  'proxy-groups': [
    {'name': '节点选择', 'type': 'select'},
  ],
};

Future<YamlMap> _profile({
  Map<String, dynamic>? outbounds = _outbounds,
  Map<String, dynamic> raw = const {},
  Mode mode = Mode.rule,
}) async {
  final result = await makeRealProfileTask(
    MakeRealProfileState(
      profilesPath: '/profiles',
      profileId: 17,
      rawConfig: raw,
      realPatchConfig: PatchClashConfig(mode: mode),
      appendSystemDns: false,
      proxyGroups: const [],
      rules: const [],
      addedRules: const [],
      defaultUA: 'Test',
    ),
    babelAndroidRouting: outbounds == null
        ? null
        : (outbounds: outbounds, initialExit: 'Tokyo'),
  );
  return loadYaml(result.yaml) as YamlMap;
}

void main() {
  test('Mail Master alone joins the existing Android VPN exclusions', () async {
    final scope = ProviderContainer();
    addTearDown(scope.dispose);
    scope.listen(vpnSettingProvider, (_, _) {});
    scope.listen(patchClashConfigProvider, (_, _) {});
    scope
        .read(vpnSettingProvider.notifier)
        .update(
          (state) => state.copyWith(
            accessControlProps: const AccessControlProps(
              enable: true,
              rejectList: ['com.reddit.frontpage'],
            ),
          ),
        );
    scope.read(babelGuardProvider.notifier).enforce();
    final vpn = await scope.read(vpnOptionsProvider.future);

    expect(vpn.enable, isTrue);
    expect(vpn.allowBypass, isFalse);
    expect(vpn.ipv6, isFalse);
    expect(vpn.dnsHijacking, isTrue);
    expect(vpn.accessControlProps.enable, isTrue);
    expect(vpn.accessControlProps.mode, AccessControlMode.rejectSelected);
    expect(vpn.accessControlProps.currentList, [
      'tv.danmaku.bili',
      'com.bilibili.app.blue',
      'tv.danmaku.bilibilihd',
      'com.netease.mail',
    ]);
    expect(
      scope.read(patchClashConfigProvider).findProcessMode,
      FindProcessMode.always,
    );
  });

  test(
    'the overlay adds only a non-direct Reddit selector and scoped rules',
    () async {
      final profile = await _profile();
      final group = (profile['proxy-groups'] as List).single;
      expect(group['name'], 'Reddit');
      expect(group['type'], 'select');
      expect(group['default-selected'], 'Tokyo');
      expect(group['include-all'], isTrue);
      expect(group['empty-fallback'], 'REJECT');
      expect(
        group['exclude-type'].split('|'),
        containsAll(['Direct', 'Compatible', 'Pass', 'Rematch']),
      );
      final rules = List<String>.from(profile['rules']);
      expect(rules.where((r) => r.endsWith(',DIRECT')), [
        'PROCESS-NAME,com.netease.mail,DIRECT',
      ]);
      for (final match in [
        'PROCESS-NAME,com.reddit.frontpage',
        'DOMAIN-SUFFIX,reddit.com',
        'DOMAIN-SUFFIX,redd.it',
        'DOMAIN-SUFFIX,redditstatic.com',
        'DOMAIN-SUFFIX,redditmedia.com',
      ]) {
        final index = rules.indexOf('$match,Reddit');
        expect(index, greaterThanOrEqualTo(0));
        expect(rules[index + 1], '$match,REJECT');
      }
    },
  );

  test(
    'full profiles keep the original groups, rule order, modes and explicit DNS policies',
    () async {
      const raw = {
        'proxy-groups': [
          {
            'name': '出口',
            'type': 'select',
            'proxies': ['B', 'A'],
          },
          {
            'name': 'Reddit',
            'type': 'select',
            'proxies': ['DIRECT'],
          },
        ],
        'rules': ['RULE-SET,ads,REJECT', 'RULE-SET,cn,DIRECT', 'MATCH,出口'],
        'dns': {
          'enable': true,
          'enhanced-mode': 'fake-ip',
          'fake-ip-filter': ['*.lan', 'music.163.com'],
          'nameserver': ['https://example.org/dns-query#出口'],
          'nameserver-policy': {
            'rule-set:cn': ['223.5.5.5'],
            '+.reddit.com': ['https://example.org/dns-query#出口'],
          },
        },
      };
      for (final mode in Mode.values) {
        final profile = await _profile(raw: raw, outbounds: raw, mode: mode);
        expect(profile['mode'], mode.name);
        final groups = profile['proxy-groups'] as List;
        expect(groups.take(2), raw['proxy-groups']);
        expect(groups.last['name'], 'Reddit (2)');
        final rules = profile['rules'] as List;
        expect(rules.skip(rules.length - 3), raw['rules']);
        expect(rules, contains('DOMAIN-SUFFIX,reddit.com,Reddit (2)'));
        final dns = profile['dns'] as Map;
        final original = raw['dns'] as Map;
        expect(dns['nameserver'], original['nameserver']);
        expect(
          dns['fake-ip-filter'],
          containsAll(['*.lan', 'music.163.com', 'imap.163.com']),
        );
        expect(dns['fake-ip-filter'], isNot(contains('+.163.com')));
        final policy = dns['nameserver-policy'];
        expect(policy['rule-set:cn'], ['223.5.5.5']);
        expect(policy['+.reddit.com'], original['nameserver']);
        expect(policy['+.redd.it'].single, endsWith('#Reddit (2)'));
      }
    },
  );

  test('whitelist and rule filters retain their DNS semantics', () async {
    for (final mode in ['whitelist', 'rule']) {
      final initial = mode == 'rule' ? 'MATCH,real-ip' : '+.example.com';
      final profile = await _profile(
        raw: {
          'dns': {
            'enable': true,
            'enhanced-mode': 'fake-ip',
            'fake-ip-filter-mode': mode,
            'fake-ip-filter': [initial],
          },
        },
      );
      final filters = profile['dns']['fake-ip-filter'] as List;
      expect(filters, contains(initial));
      if (mode == 'rule') {
        expect(filters.last, initial);
        expect(filters, contains('DOMAIN,imap.163.com,real-ip'));
        expect(filters, contains('DOMAIN-SUFFIX,reddit.com,fake-ip'));
      } else {
        expect(filters, contains('+.reddit.com'));
        expect(filters, isNot(contains('imap.163.com')));
      }
    }
  });

  test('ordinary profiles never receive managed routes', () async {
    final profile = await _profile(outbounds: null);
    expect(profile['proxy-groups'], isNull);
    expect(profile['rules'], isEmpty);
    expect(profile['dns']['nameserver-policy'], isNull);
  });
}
