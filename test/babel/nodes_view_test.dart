import 'package:fl_clash/babel/models.dart';
import 'package:fl_clash/babel/tidal/screens/nodes_view.dart';
import 'package:fl_clash/babel/tidal/shell.dart';
import 'package:fl_clash/babel/tidal/state.dart';
import 'package:fl_clash/babel/tidal/ui/icons.dart';
import 'package:fl_clash/babel/tidal/ui/primitives.dart';
import 'package:fl_clash/common/compute.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/prism_list.dart';

import '../helpers/test_app.dart';
import '../helpers/test_profiles.dart';

const _url = 'https://example.org/probe';
const _jp = Proxy(name: '东京 01', type: 'ss');
const _hk = Proxy(name: '🇭🇰 Harbor', type: 'vmess');
const _sg = Proxy(name: 'SG-1', type: 'trojan');
const _manual = Group(
  name: '云端选择',
  type: GroupType.Selector,
  hidden: false,
  now: '东京 01',
  testUrl: _url,
  all: [_jp, _hk, _sg],
);
const _policy = Group(
  name: '文本生成',
  type: GroupType.Selector,
  hidden: false,
  now: 'DIRECT',
  all: [
    Proxy(name: '云端选择', type: 'Selector'),
    Proxy(name: 'DIRECT', type: 'Direct'),
    Proxy(name: 'REJECT', type: 'Reject'),
    Proxy(name: 'REJECT-DROP', type: 'RejectDrop'),
    Proxy(name: 'PASS', type: 'Pass'),
    _sg,
  ],
);
const _hidden = Group(
  name: 'GLOBAL',
  type: GroupType.Selector,
  hidden: true,
  all: [_sg],
);

class _Actions extends ProxiesAction {
  final changes = <(String, String)>[];
  String? tested;
  (String, String?)? single;
  @override
  void changeProxyDebounce(String groupName, String proxyName) {
    changes.add((groupName, proxyName));
    ref
        .read(profilesActionProvider.notifier)
        .updateCurrentSelectedMap(groupName, proxyName);
  }

  @override
  Future<void> proxyDelayTest(Proxy proxy, [String? testUrl]) async {
    single = (proxy.name, testUrl);
  }

  @override
  Future<void> delayTestPageGroup(
    String groupName, {
    bool matchSearch = true,
  }) async {
    tested = groupName;
    ref.read(delayTestingGroupsProvider.notifier).start(groupName);
  }

  @override
  void cancelDelayTests() {
    if (tested != null) {
      ref.read(delayTestingGroupsProvider.notifier).stop(tested!);
    }
    tested = null;
  }
}

void main() {
  late ProviderContainer scope;
  late _Actions actions;
  Future<void> mount(
    WidgetTester tester, {
    List<Group> groups = const [_manual, _policy, _hidden],
    String? initial,
    bool shell = false,
    double width = 402,
    Map<String, String> pins = const {},
    Map<String, int> delays = const {},
  }) async {
    final size = Size(width, 1000);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    actions = _Actions();
    scope = ProviderContainer(
      overrides: [
        profilesProvider.overrideWith(
          () => TestProfiles([
            Profile(
              id: 1,
              autoUpdateDuration: Duration.zero,
              selectedMap: pins,
            ),
          ]),
        ),
        currentProfileIdProvider.overrideWithBuild((_, _) => 1),
        proxiesActionProvider.overrideWith(() => actions),
        groupsProvider.overrideWithBuild((_, _) => groups),
        viewSizeProvider.overrideWithBuild((_, _) => size),
        delayDataSourceProvider.overrideWithBuild((_, _) => {_url: delays}),
        tidalPhaseProvider.overrideWithValue(TidalConnectionPhase.disconnected),
        babelAccountProvider.overrideWithBuild(
          (_, _) =>
              const BabelAccountState(status: BabelAccountStatus.loggedIn),
        ),
      ],
    );
    addTearDown(scope.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: scope,
        child: TestApp(
          locale: const Locale('zh', 'CN'),
          child: shell
              ? const TidalShell()
              : TidalNodesView(initialGroupName: initial),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text).last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
  }

  testWidgets('live cloud membership, order, renamed groups and modes', (
    tester,
  ) async {
    await mount(tester);
    expect(find.text(_manual.name), findsOneWidget);
    expect(find.text(_policy.name), findsOneWidget);
    expect(find.text('GLOBAL'), findsNothing);
    expect(find.byType(PrismListView), findsWidgets);
    scope
        .read(patchClashConfigProvider.notifier)
        .update((s) => s.copyWith(mode: Mode.global));
    await tester.pump();
    expect(find.text('GLOBAL'), findsOneWidget);
    scope.read(groupsProvider.notifier).value = [
      _manual.copyWith(name: 'new', all: [_hk]),
      _hidden,
      _policy,
    ];
    await tester.pump();
    expect(find.text('new'), findsOneWidget);
    expect(find.text(_manual.name), findsNothing);
    expect(find.text(_sg.name), findsNothing);
    scope
        .read(patchClashConfigProvider.notifier)
        .update((s) => s.copyWith(mode: Mode.direct));
    await tester.pump();
    expect(find.text('直连模式下流量不经分流规则与节点'), findsOneWidget);
    await tap(tester, '智能分流');
    expect(scope.read(tidalModeProvider), Mode.rule);
    expect(find.text('GLOBAL'), findsNothing);
  });

  testWidgets(
    'selector writes a member, filters regions and tests only the tapped node',
    (tester) async {
      await mount(tester, delays: {_jp.name: 62, _hk.name: 12, _sg.name: -1});
      expect(find.byKey(const ValueKey('regions')), findsOneWidget);
      await tap(tester, '最快节点');
      expect(actions.changes.single, (_manual.name, _hk.name));
      await tap(tester, '62 ms');
      expect(actions.single, (_jp.name, _url));
      final pending = scope.read(pendingDelayTestsProvider.notifier);
      final key = delayTestKey(_url, _jp.name);
      pending.apply(acquired: [key], started: [key]);
      await tester.pump();
      expect(find.byType(TidalSpinner), findsOneWidget);
      pending.apply(finished: [key]);
      await tester.pump();
      expect(find.byType(TidalSpinner), findsNothing);
      expect(actions.changes, hasLength(1));
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('regions')),
          matching: find.text('JP'),
        ),
      );
      await tester.pump();
      expect(find.text(_sg.name), findsNothing);
      await tap(tester, '全部');
      await tap(tester, _sg.name);
      expect(scope.read(selectedProxyNameProvider(_manual.name)), _sg.name);
      await tap(tester, '分组测速');
      expect(actions.tested, _manual.name);
      await tap(tester, '取消');
      expect(actions.tested, isNull);
    },
  );

  testWidgets(
    'nested group resolves its test URL and exits stay independent of regions',
    (tester) async {
      await mount(tester, initial: _policy.name, delays: {_jp.name: 35});
      expect(find.byKey(const ValueKey('regions')), findsNothing);
      expect(find.text('分组 · 东京 01'), findsOneWidget);
      expect(find.text('35 ms'), findsWidgets);
      expect(find.text('直连'), findsOneWidget);
      expect(find.text('拦截'), findsNWidgets(2));
      expect(find.text('放行'), findsOneWidget);
      await tap(tester, 'REJECT');
      expect(actions.changes.single, (_policy.name, 'REJECT'));
      await tester.tap(find.byTooltip('分组 · 云端选择'));
      await tester.pump();
      expect(find.byKey(const ValueKey('regions')), findsOneWidget);
      expect(find.text('分组 · 东京 01'), findsNothing);
    },
  );

  for (final type in [GroupType.URLTest, GroupType.Fallback]) {
    testWidgets(
      '$type distinguishes the active member and the pin and restores automatic selection',
      (tester) async {
        final auto = _manual.copyWith(type: type);
        await mount(tester, groups: [auto], pins: {auto.name: _hk.name});
        Finder icon(TidalGlyph glyph) =>
            find.byWidgetPredicate((w) => w is TidalIcon && w.glyph == glyph);
        expect(
          tester.getCenter(icon(TidalGlyph.check)).dy,
          closeTo(tester.getCenter(find.text(_jp.name).last).dy, 16),
        );
        expect(
          tester.getCenter(icon(TidalGlyph.pin).last).dy,
          closeTo(tester.getCenter(find.text(_hk.name)).dy, 16),
        );
        await tap(tester, _hk.name);
        expect(actions.changes.last, (auto.name, ''));
        expect(find.text('已固定 · 恢复自动'), findsNothing);
        await tap(tester, _sg.name);
        expect(actions.changes.last, (auto.name, _sg.name));
        expect(scope.read(selectedProxyNameProvider(auto.name)), _jp.name);
        await tap(tester, '已固定 · 恢复自动');
        expect(actions.changes.last, (auto.name, ''));
      },
    );
  }

  testWidgets('query, sort and timeout controls stay in shared proxy state', (
    tester,
  ) async {
    await mount(tester, groups: [_manual], delays: {_sg.name: -1});
    await tap(tester, '隐藏超时');
    expect(scope.read(proxiesStyleSettingProvider).hideTimeoutProxies, isTrue);
    expect(find.text(_sg.name), findsNothing);
    await tap(tester, '默认排序');
    expect(
      scope.read(proxiesStyleSettingProvider).sortType,
      ProxiesSortType.delay,
    );
    await tester.enterText(find.byType(EditableText), 'Harbor');
    await tester.pump();
    expect(find.text(_hk.name), findsOneWidget);
    expect(find.text(_jp.name), findsOneWidget);
    await tester.enterText(find.byType(EditableText), 'absent');
    await tester.pump();
    expect(find.text('没有匹配的结果'), findsOneWidget);
  });

  testWidgets('read-only groups give feedback without changing state', (
    tester,
  ) async {
    await mount(
      tester,
      groups: [_manual.copyWith(type: GroupType.LoadBalance)],
    );
    await tap(tester, _sg.name);
    expect(actions.changes, isEmpty);
    expect(find.text('当前代理组无法选中'), findsOneWidget);
    await tap(tester, '关闭');
  });

  testWidgets(
    'the overview jumps to an offscreen rule and preserves lazy rows',
    (tester) async {
      final groups = [
        for (var i = 0; i < 20; i++)
          _manual.copyWith(
            name: 'Policy #$i',
            all: [
              for (var j = 0; j < 300; j++)
                Proxy(name: 'edge-$i-$j', type: 'ss'),
            ],
          ),
      ];
      await mount(tester, groups: groups, initial: 'Policy #19');
      expect(find.text('Policy #19').hitTestable(), findsOneWidget);
      expect(find.text('edge-19-0'), findsOneWidget);
      expect(find.text('edge-19-200'), findsNothing);
      final otherRow = tester.widget<Text>(find.text('edge-19-1'));
      scope
          .read(delayDataSourceProvider.notifier)
          .setDelay(const Delay(url: _url, name: 'edge-19-0', value: 23));
      await tester.pump();
      expect(find.text('23 ms'), findsNWidgets(2));
      expect(tester.widget<Text>(find.text('edge-19-1')), same(otherRow));
      await tester.tap(find.byTooltip('全部分组'));
      await tester.pumpAndSettle();
      await tap(tester, 'Policy #15');
      await tester.pumpAndSettle();
      expect(find.text('edge-15-0'), findsOneWidget);
    },
  );

  testWidgets(
    'exactly half recognized leaves enables filters and subscription edits can remove them',
    (tester) async {
      final half = _manual.copyWith(
        all: [
          _jp,
          const Proxy(name: 'plain', type: 'ss'),
        ],
      );
      await mount(tester, groups: [half]);
      expect(find.byKey(const ValueKey('regions')), findsOneWidget);
      scope.read(groupsProvider.notifier).value = [
        half.copyWith(
          all: [
            ...half.all,
            const Proxy(name: 'DIRECT', type: 'Direct'),
          ],
        ),
      ];
      await tester.pump();
      expect(find.byKey(const ValueKey('regions')), findsNothing);
    },
  );

  for (final width in [402.0, 1100.0]) {
    testWidgets('home opens the exact server group at $width', (tester) async {
      await mount(tester, shell: true, width: width);
      await tester.tap(find.textContaining(_policy.name));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 360));
      await tester.pump();
      expect(find.byType(TidalNodesView), findsOneWidget);
      expect(find.text('分组 · 东京 01'), findsOneWidget);
      expect(
        scope.read(currentPageLabelProvider),
        width < 760 ? PageLabel.proxies : PageLabel.dashboard,
      );
    });
  }
}
