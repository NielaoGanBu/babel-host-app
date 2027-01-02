import 'dart:convert';

import 'package:fl_clash/babel/smart_routing.dart';
import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/models/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaml/yaml.dart';

const _exit = '🌐 出口';
const _front = '✈️ 前置中转';
const _home = '🏠 静态住宅IP';
const _ordinary = '🧭 普通流量';
const _smart = '⚡ Smart';

const _proxies = [
  {'name': 'a', 'type': 'ss'},
  {'name': 'b', 'type': 'trojan'},
  {'name': 'c', 'type': 'ss', 'dialer-proxy': _front},
  {'name': 'd', 'type': 'ss'},
  {'name': 'e', 'type': 'ss'},
  {'name': 'local', 'type': 'direct'},
  {'name': 'resolver', 'type': 'dns'},
];

const _groups = [
  {
    'name': _exit,
    'type': 'select',
    'proxies': [_front, _home, 'c', 'e'],
  },
  {
    'name': _front,
    'type': 'select',
    'proxies': [
      'b',
      'a',
      'c',
      'd',
      'b',
      'DIRECT',
      'local',
      'resolver',
      _home,
      'missing',
    ],
  },
  {
    'name': _home,
    'type': 'select',
    'proxies': ['d'],
  },
  {
    'name': '🛫 Cockpit',
    'type': 'select',
    'proxies': [_home, _front, _exit],
  },
  {
    'name': '📨 Telegram',
    'type': 'fallback',
    'proxies': ['a', _front],
  },
];

const _dedicated = [
  'PROCESS-NAME,cockpit-tools.exe,🛫 Cockpit',
  'RULE-SET,ai_foreign,$_home',
  'RULE-SET,ai_domestic,DIRECT',
  'IP-CIDR,192.0.2.0/24,📨 Telegram,no-resolve',
  'DOMAIN-SUFFIX,reddit.com,Reddit',
  'DOMAIN-SUFFIX,private.test,$_exit',
  'RULE-SET,other,$_exit',
  'AND,((NETWORK,UDP),(DST-PORT,443)),$_exit',
  'DOMAIN-SUFFIX,ipleak.net,DIRECT',
];

const _normal = [
  'DOMAIN-SUFFIX,browserleaks.com',
  'DOMAIN-SUFFIX,browserleaks.org',
  'DOMAIN-SUFFIX,browserleaks.net',
  'DOMAIN-SUFFIX,ipleak.net',
  'DOMAIN-SUFFIX,dnsleaktest.com',
  'DOMAIN-SUFFIX,whatismyipaddress.com',
  'DOMAIN-SUFFIX,ip.sb',
  'DOMAIN-KEYWORD,stun',
  'DOMAIN-KEYWORD,turn',
  'AND,((NETWORK,UDP),(DST-PORT,3478))',
  'AND,((NETWORK,UDP),(DST-PORT,5349))',
  'AND,((NETWORK,UDP),(DST-PORT,19302))',
  'NETWORK,udp',
];

const _dns = {
  'enable': true,
  'nameserver': ['https://example.test/dns-query#$_exit'],
  'nameserver-policy': {
    '+.reddit.com': ['192.0.2.1'],
  },
};

Map<String, dynamic> _profile({Map<String, dynamic>? smart}) {
  final target = smart == null ? _exit : _ordinary;
  return {
    'proxies': _proxies,
    'proxy-groups': [
      if (smart != null) ...[
        {
          'name': _ordinary,
          'type': 'select',
          'proxies': [_smart, _exit],
          'default-selected': _exit,
        },
        {'name': _smart, 'type': 'smart', ...smart},
      ],
      ..._groups,
    ],
    'rules': [
      ..._dedicated,
      for (final condition in _normal) '$condition,$target',
      'MATCH,$target',
    ],
    'dns': _dns,
  };
}

void _expectIdempotent(Map<String, dynamic> config) {
  final first = jsonEncode(config);
  applyBabelSmartRouting(config);
  expect(jsonEncode(config), first);
}

void main() {
  test('only known ordinary routes change, and UDP cannot fall through', () {
    final config = _profile();
    applyBabelSmartRouting(config);
    final groups = config['proxy-groups'] as List;
    expect(groups.skip(2), _groups);
    expect(groups.first, {
      'name': _ordinary,
      'type': 'select',
      'proxies': [_smart, _exit],
    });
    final smart = groups[1] as Map;
    expect(smart['name'], _smart);
    expect(smart['type'], 'smart');
    expect(smart['proxies'], ['b', 'a']);
    expect(smart['empty-fallback'], 'REJECT');
    expect(smart['interval'], 300);
    expect(smart['tolerance'], 50);
    expect(config['rules'], [
      ..._dedicated,
      for (final condition in _normal) ...[
        '$condition,$_ordinary',
        '$condition,REJECT',
      ],
      'MATCH,$_ordinary',
    ]);
    expect(config['dns'], same(_dns));
    _expectIdempotent(config);
  });

  test('the Smart template keeps its settings and both sets of exclusions', () {
    final config = _profile(
      smart: {
        'include-all': true,
        'include-all-proxies': true,
        'include-all-providers': true,
        'use': ['other'],
        'use-position': {'other': 1},
        'filter': r'(?i)^A$',
        'exclude-filter': 'blocked',
        'exclude-type': 'Trojan',
        'empty-fallback': 'DIRECT',
        'tolerance': 90,
      },
    );
    final groups = config['proxy-groups'] as List;
    groups[3] = {..._groups[1], 'exclude-filter': 'reserved'};
    applyBabelSmartRouting(config);
    final result = config['proxy-groups'] as List;
    expect(result, hasLength(groups.length));
    expect(result.first, same(groups.first));
    expect(result.skip(2), groups.skip(2));
    final smart = result[1] as Map;
    expect(smart['proxies'], ['a']);
    expect(smart['empty-fallback'], 'REJECT');
    expect(smart['tolerance'], 90);
    expect(smart['exclude-type'], contains('Trojan'));
    expect(smart['exclude-filter'], contains('reserved`blocked'));
    expect(smart['exclude-filter'], contains(r'(?i)^A$'));
    for (final key in [
      'include-all',
      'include-all-proxies',
      'include-all-providers',
      'use',
      'use-position',
    ]) {
      expect(smart.containsKey(key), isFalse);
    }
    _expectIdempotent(config);
  });

  test('an explicit Smart subset is never expanded', () {
    final config = _profile(
      smart: {
        'proxies': ['b', 'c', 'e', 'DIRECT'],
      },
    );
    applyBabelSmartRouting(config);
    expect(config['proxy-groups'][1]['proxies'], ['b']);
    _expectIdempotent(config);
  });

  test('Concord field aliases cannot expand the candidate pool', () {
    final config = _profile(
      smart: {
        'Include-All': true,
        'USE': ['remote'],
      },
    );
    config['proxies'] = [
      ..._proxies,
      {'name': 'f', 'type': 'ss', 'Dialer_Proxy': _front},
    ];
    config['proxy-groups'][3] = {
      ..._groups[1],
      'proxies': ['a', 'b', 'f'],
      'Exclude-Type': 'SS',
    };
    applyBabelSmartRouting(config);
    final smart = config['proxy-groups'][1] as Map;
    expect(smart['proxies'], ['b']);
    expect(smart.keys, isNot(contains('Include-All')));
    expect(smart.keys, isNot(contains('USE')));
    _expectIdempotent(config);
  });

  test('empty and provider-only front groups reject without a UDP escape', () {
    for (final members in [
      [],
      ['missing', 'local', _home, 'DIRECT', 'c'],
    ]) {
      final config = _profile()..['rules'] = ['MATCH,$_exit'];
      config['proxy-groups'][1] = {
        ..._groups[1],
        'proxies': members,
        'include-all': true,
        'use': ['other'],
      };
      applyBabelSmartRouting(config);
      final smart = config['proxy-groups'][1];
      expect(smart['proxies'], ['REJECT']);
      expect(smart['empty-fallback'], 'REJECT');
      expect(config['rules'], [
        'NETWORK,udp,$_ordinary',
        'NETWORK,udp,REJECT',
        'MATCH,$_ordinary',
      ]);
      _expectIdempotent(config);
    }
  });

  test('custom names, proxies and providers survive collisions', () {
    final config = _profile();
    final custom = {
      'name': _smart,
      'type': 'smart',
      'proxies': ['e'],
    };
    config['proxy-groups'].add(custom);
    config['proxies'] = [
      ..._proxies,
      {'name': _ordinary, 'type': 'ss'},
    ];
    config['proxy-providers'] = {'$_smart (2)': {}};
    applyBabelSmartRouting(config);
    final groups = config['proxy-groups'] as List;
    expect(groups.first['name'], '$_ordinary (2)');
    expect(groups.first['proxies'], ['$_smart (3)', _exit]);
    expect(groups[1]['name'], '$_smart (3)');
    expect(groups.last, same(custom));
    expect(config['rules'].last, 'MATCH,$_ordinary (2)');
    _expectIdempotent(config);
  });

  test('unrelated profiles and custom targets remain unchanged', () {
    for (final config in [
      _profile()..['rules'] = ['MATCH,DIRECT'],
      _profile()..['proxy-groups'] = [_groups.first],
      _profile()..['proxy-groups'] = [_groups[1]],
      _profile()..['rules'] = ['MATCH,$_ordinary'],
    ]) {
      _expectIdempotent(config);
    }
  });

  test(
    'Android Reddit and added rules keep priority and explicit DNS',
    () async {
      final raw = _profile();
      final result = await makeRealProfileTask(
        MakeRealProfileState(
          profilesPath: '/profiles',
          profileId: 7,
          rawConfig: raw,
          realPatchConfig: const PatchClashConfig(),
          appendSystemDns: false,
          proxyGroups: const [],
          rules: const [],
          addedRules: [Rule.parse('DOMAIN-SUFFIX,ip.sb,$_exit')],
          defaultUA: 'Test',
        ),
        babelSmartRouting: true,
        babelAndroidRouting: (outbounds: raw, initialExit: 'b'),
      );
      final config = loadYaml(result.yaml) as YamlMap;
      expect(config['proxy-groups'].last['name'], 'Reddit');
      expect(config['proxy-groups'].last['default-selected'], 'b');
      expect(config['rules'].first, 'PROCESS-NAME,com.reddit.frontpage,Reddit');
      expect(config['rules'], contains('DOMAIN-SUFFIX,ip.sb,$_exit'));
      expect(config['rules'].last, 'MATCH,$_ordinary');
      expect(config['dns']['nameserver'], _dns['nameserver']);
      expect(config['dns']['nameserver-policy']['+.reddit.com'], ['192.0.2.1']);
    },
  );
}
