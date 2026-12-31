import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fl_clash/common/recipe.dart';
import 'package:fl_clash/core/core.dart';
import 'package:fl_clash/core/interface.dart';
import 'package:fl_clash/models/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers/core_mocks.dart';

class _Backend extends Mock implements CoreBackend {}

class _ProfileApi extends MockCoreApi {
  late Recipe previewed;
  final sent = <ApplyProfile>[];
  Map<String, String> selected = {};
  List<WarningInfo> warnings = [];
  String document = '''
proxy-providers:
  subscription:
    type: http
    url: https://example.invalid
    override:
      udp: true
proxy-groups:
  - {name: Exit, type: select, use: [subscription]}
  - {name: Reddit, type: select, include-all: true, empty-fallback: REJECT}
rules:
  - DOMAIN-SUFFIX,reddit.com,Reddit
  - DOMAIN-SUFFIX,reddit.com,REJECT
  - PROCESS-NAME,com.netease.mail,DIRECT
  - MATCH,Exit
''';

  @override
  Future<ProfilePreview> previewProfile(
    Recipe recipe, {
    bool document = false,
  }) async {
    previewed = recipe;
    return ProfilePreview(document: this.document);
  }

  @override
  Future<ConfigApplyResult> applyConfig({
    required ApplyProfile profile,
    required Map<String, String> selection,
    required CoreOptionsArg options,
    required HostSettings host,
    required JsonMap tailscaleInbound,
    int? generation,
  }) async {
    sent.add(profile);
    selected = selection;
    expect(options.mitmCapture, isFalse);
    return ConfigApplyResult(warnings: warnings);
  }
}

const _setup = SetupParams(
  selectedMap: {'Exit': 'UK'},
  options: CoreOptions(testUrl: ''),
  base: SetupBase(
    path: 'subscription.yaml',
    overlay: '''
listeners: [{name: untrusted}]
tls: {custom-certificates: [untrusted]}
ntp: {write-to-system: true, enable: true}
proxy-groups: [{name: Reddit, type: select, empty-fallback: REJECT}]
rules: ["DOMAIN-SUFFIX,reddit.com,Reddit", "DOMAIN-SUFFIX,reddit.com,REJECT", "PROCESS-NAME,com.netease.mail,DIRECT"]
''',
  ),
);

void main() {
  late _ProfileApi api;
  late CoreHandlerInterface core;
  setUp(() {
    final backend = _Backend();
    api = _ProfileApi();
    when(() => backend.api).thenReturn(api);
    when(() => backend.session).thenReturn(null);
    when(() => backend.bindsSessions).thenReturn(false);
    when(() => backend.crashes).thenAnswer((_) => const Stream.empty());
    when(() => backend.close()).thenAnswer(
      (_) async => const CoreLifecycleResult(
        revision: 1,
        outcome: CoreLifecycleOutcome.applied,
      ),
    );
    core = CoreHandlerInterface(backend);
    addTearDown(core.close);
  });

  test(
    'the profile summary never duplicates the heavy source sections',
    () async {
      when(() => api.inspectProfile('p')).thenAnswer(
        (_) async => {
          'config': {
            'proxies': null,
            'proxy-groups': null,
            'rule': null,
            'sub-rules': null,
            'dns': {'enable': true},
          },
          'digest': 'hash',
          'matchRules': ['MATCH,Exit'],
          'proxies': 3,
          'proxyGroups': 1,
          'rules': 44,
        },
      );
      final base = await core.getProfileBase('p');
      expect(base.config.keys, ['dns']);
      expect(base.matchRules, ['MATCH,Exit']);
      expect((base.proxies, base.proxyGroups, base.rules), (3, 1, 44));
    },
  );

  test(
    'the subscription stays restricted and an emptied live provider cannot fall through',
    () async {
      await core.setupConfig(_setup);
      final recipe = (api.sent.single as ComposeProfile).recipe;
      expect(recipe.inbounds, isFalse);
      expect(recipe.system, isFalse);
      expect(recipe.patch.map((e) => pointerOf(e.path)), [
        '/ntp',
        '/proxy-groups',
        '/rules',
        '/proxy-groups/0/empty-fallback',
      ]);
      expect(recipe.patch.first.value, {'enable': true});
      expect(recipe.patch[1].op, PatchOp.append);
      expect(recipe.patch[2].op, PatchOp.prepend);
      expect(recipe.patch[2].value, [
        'DOMAIN-SUFFIX,reddit.com,Reddit',
        'DOMAIN-SUFFIX,reddit.com,REJECT',
        'PROCESS-NAME,com.netease.mail,DIRECT',
      ]);
      expect(recipe.patch.last.value, 'REJECT');
      expect(api.selected, {'Exit': 'UK', 'GLOBAL': 'Exit'});
    },
  );

  test(
    'semantic import errors leave no temporary recipe and keep DNS defaults',
    () async {
      final dir = await Directory.systemTemp.createTemp('concord validate ');
      addTearDown(() => dir.delete(recursive: true));
      final path = File('${dir.path}/subscription.yaml').absolute.path;
      api.document += 'dns: {enable: true, nameserver: []}\n';
      when(() => api.validateConfig(any())).thenAnswer((call) async {
        final file = File(call.positionalArguments.single as String);
        final recipe = jsonDecode(await file.readAsString())['compose'] as Map;
        expect(recipe['source'], {
          'path': path,
          'inbounds': false,
          'system': false,
        });
        expect((recipe['patch'] as List).first, {
          'op': 'replace',
          'path': '/dns/nameserver',
          'value': defaultDns.nameserver,
        });
        return ['rule refers to a missing target'];
      });
      expect(
        await core.validateConfig(path),
        'rule refers to a missing target',
      );
      expect(dir.listSync(), isEmpty);
      expect(api.sent, isEmpty);
    },
  );

  test(
    'a generated include-all selector cannot displace the only exit',
    () async {
      api.document = '''
proxies: [{name: UK, type: socks5, server: 192.0.2.4, port: 1080}]
proxy-groups: [{name: Reddit, type: select, include-all: true, empty-fallback: REJECT}]
rules: ["MATCH,DIRECT"]
''';
      when(() => api.validateProxies(any())).thenAnswer((_) async => {});
      await core.setupConfig(_setup);
      expect(api.selected['GLOBAL'], 'UK');
    },
  );

  test('an explicit GLOBAL choice survives a profile refresh', () async {
    await core.setupConfig(_setup.copyWith(selectedMap: {'GLOBAL': 'DIRECT'}));
    expect(api.selected, {'GLOBAL': 'DIRECT'});
  });

  test(
    'unsupported override-expr is rejected before installation or listener startup',
    () async {
      api.document = api.document.replaceFirst(
        'udp: true',
        'override-expr: [".udp = true"]',
      );
      var started = false;
      expect(
        await core.validateConfig('subscription.yaml'),
        contains('provider_emptied'),
      );
      await expectLater(
        CoreController.scoped(core).setupConfig(
          params: _setup,
          preloadInvoke: () async {
            started = true;
          },
        ),
        throwsA(
          isA<CoreMethodException>().having(
            (e) => e.code,
            'code',
            'config_rejected',
          ),
        ),
      );
      expect(api.sent.single, isA<FallbackProfile>());
      expect(started, isFalse);
    },
  );

  test(
    'null overrides have the same meaning as an absent field in Concord',
    () async {
      api.document = api.document.replaceFirst(
        'udp: true',
        'override-expr: null',
      );
      await core.setupConfig(_setup);
      expect(api.sent.single, isA<ComposeProfile>());
    },
  );

  for (final code in [
    'proxy_quarantined',
    'group_members_dropped',
    'group_refused',
    'group_default_ignored',
    'provider_emptied',
  ]) {
    test('$code is never accepted silently', () async {
      api.warnings = [
        WarningInfo(
          level: 'warning',
          path: 'subscription',
          message: 'incompatible',
          code: code,
        ),
      ];
      await expectLater(
        core.setupConfig(_setup),
        throwsA(isA<CoreMethodException>()),
      );
      expect(api.sent, [isA<ComposeProfile>(), isA<FallbackProfile>()]);
    });
  }

  test(
    'proxy watch retains provider names, order and an elected exit',
    () async {
      when(api.watchProxies).thenAnswer(
        (_) => Stream.value(
          const DecodedProxiesReset(
            ProxyGroupsDto(
              order: ['Exit', 'Reddit', 'GLOBAL'],
              groups: [
                GroupInfo(
                  name: 'Exit',
                  type: 'Selector',
                  all: ['UK'],
                  now: 'UK',
                  testUrl: '',
                  hidden: false,
                  icon: '',
                  emptyFallback: 'REJECT',
                ),
              ],
              nodes: [
                NodeInfo(name: 'UK', type: 'Socks5', provider: 'subscription'),
              ],
            ),
          ),
        ),
      );
      final snapshot = await core.getProxies();
      expect(snapshot.all.first, 'Exit');
      expect(snapshot.proxies['Exit']['now'], 'UK');
      expect(snapshot.proxies['UK']['provider-name'], 'subscription');
    },
  );

  test(
    'the exit answer carries the actual chain and its route stamp',
    () async {
      final answer = outboundIpResultOf(
        const OutboundIp(
          url: 'https://example.invalid',
          body: '192.0.2.1',
          delay: 50,
          chains: ['UK', 'Exit'],
          stamp: RouteStampDto(epoch: 9, version: 7, running: true),
        ),
      );
      expect(answer.chains, ['UK', 'Exit']);
      expect((answer.coreEpoch, answer.routeVersion), (9, 7));
    },
  );
}
