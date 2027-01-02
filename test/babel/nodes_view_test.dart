import 'dart:async';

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
  final batch = Completer<void>();
  List<String>? names;
  @override
  Future<void> delayTestGroups(List<Group> groups) {
    names = groups.map((g) => g.name).toList();
    return batch.future;
  }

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
    if (names != null) batch.complete();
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

  Finder tile(Group group, String name) =>
      find.byKey(ValueKey((group.name, name)));
  Finder header(Group group) => find.byKey(ValueKey(('group', group.name)));
  Future<void> press(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump();
  }

  testWidgets('compact policies share one lazy grid with single-line routes', (
    tester,
  ) async {
    final single = _manual.copyWith(name: '中转', now: _sg.name, all: [_sg]);
    await mount(tester, groups: [_manual, _policy, single, _hidden]);
    expect(find.byType(SliverPrismList), findsOneWidget);
    expect(find.byType(EditableText), findsNothing);
    expect(find.text('3 个分组'), findsOneWidget);
    expect(header(_hidden), findsNothing);
    expect(tester.getSize(header(single)).height, lessThan(52));
    expect(tile(single, _sg.name), findsNothing);
    expect(
      find.descendant(of: header(single), matching: find.text(_sg.name)),
      findsOneWidget,
    );
    expect(
      tester.getCenter(tile(_manual, _jp.name)).dy,
      tester.getCenter(tile(_manual, _hk.name)).dy,
    );
    expect(
      tester.getCenter(tile(_manual, _sg.name)).dy,
      greaterThan(tester.getCenter(tile(_manual, _hk.name)).dy),
    );
    expect(tile(_policy, 'REJECT').hitTestable(), findsOneWidget);
    await press(tester, tile(_manual, _hk.name));
    await press(tester, tile(_policy, 'REJECT'));
    expect(actions.changes, [
      (_manual.name, _hk.name),
      (_policy.name, 'REJECT'),
    ]);
    await press(tester, header(_manual));
    expect(tile(_manual, _hk.name), findsNothing);
    expect(tile(_policy, 'REJECT'), findsOneWidget);
    await press(tester, header(_manual));
    expect(tile(_manual, _hk.name), findsOneWidget);
  });

  testWidgets('a Reddit exit can be switched without moving the main group', (
    tester,
  ) async {
    final reddit = _manual.copyWith(name: 'Reddit');
    await mount(
      tester,
      groups: [_manual, reddit, _hidden],
      pins: {_manual.name: _jp.name},
    );
    expect(header(reddit), findsOneWidget);
    await press(tester, tile(reddit, _sg.name));
    expect(actions.changes, [(reddit.name, _sg.name)]);
    expect(scope.read(currentProfileProvider)?.selectedMap, {
      _manual.name: _jp.name,
      reddit.name: _sg.name,
    });
    expect(scope.read(tidalModeProvider), Mode.rule);
  });

  testWidgets('membership follows server renames and modes', (tester) async {
    await mount(tester);
    scope
        .read(patchClashConfigProvider.notifier)
        .update((s) => s.copyWith(mode: Mode.global));
    await tester.pump();
    expect(header(_hidden), findsOneWidget);
    final renamed = _manual.copyWith(name: '应用', all: [_hk]);
    scope.read(groupsProvider.notifier).value = [renamed, _hidden, _policy];
    await tester.pump();
    expect(header(renamed), findsOneWidget);
    expect(header(_manual), findsNothing);
    scope
        .read(patchClashConfigProvider.notifier)
        .update((s) => s.copyWith(mode: Mode.direct));
    await tester.pump();
    expect(find.text('直连模式下流量不经分流规则与节点'), findsOneWidget);
    await tap(tester, '智能分流');
    expect(scope.read(tidalModeProvider), Mode.rule);
    expect(header(_hidden), findsNothing);
  });

  testWidgets(
    'testing a leaf, a group or all visible groups uses the correct action',
    (tester) async {
      await mount(tester, delays: {_jp.name: 62, _hk.name: 12, _sg.name: -1});
      expect(find.byKey(const ValueKey('regions')), findsNothing);
      await press(tester, find.text('最快节点').first);
      expect(actions.changes.single, (_manual.name, _hk.name));
      final leaf = tile(_manual, _jp.name);
      await press(
        tester,
        find.descendant(of: leaf, matching: find.text('62 ms')),
      );
      expect(actions.single, (_jp.name, _url));
      final pending = scope.read(pendingDelayTestsProvider.notifier);
      final key = delayTestKey(_url, _jp.name);
      pending.apply(acquired: [key], started: [key]);
      await tester.pump();
      expect(
        find.descendant(of: leaf, matching: find.byType(TidalSpinner)),
        findsOneWidget,
      );
      pending.apply(finished: [key]);
      await tester.pump();
      expect(actions.changes, hasLength(1));
      await press(tester, find.byTooltip('分组测速').first);
      expect(actions.tested, _manual.name);
      await press(tester, find.byTooltip('取消').first);
      expect(actions.tested, isNull);
      await press(tester, find.byTooltip('全部测速'));
      expect(actions.names, [_manual.name, _policy.name]);
      await press(tester, find.byTooltip('取消').first);
      expect(scope.read(delayTestingGroupsProvider), isEmpty);
    },
  );

  testWidgets('nested tiles show their resolved destination and builtins', (
    tester,
  ) async {
    await mount(tester, initial: _policy.name, delays: {_jp.name: 35});
    final sub = tile(_policy, _manual.name);
    expect(
      find.descendant(of: sub, matching: find.text(_jp.name)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: sub, matching: find.text('35 ms')),
      findsOneWidget,
    );
    for (final entry in {
      'DIRECT': '直连',
      'REJECT': '拦截',
      'REJECT-DROP': '拦截',
      'PASS': '放行',
    }.entries) {
      expect(
        find.descendant(
          of: tile(_policy, entry.key),
          matching: find.text(entry.value),
        ),
        findsOneWidget,
      );
    }
    await press(tester, header(_manual));
    expect(tile(_manual, _jp.name), findsNothing);
    await press(tester, find.byTooltip('分组 · 云端选择'));
    expect(tile(_manual, _jp.name), findsOneWidget);
    expect(actions.changes, isEmpty);
  });

  for (final type in [GroupType.URLTest, GroupType.Fallback]) {
    testWidgets('$type marks the active route separately from the pin', (
      tester,
    ) async {
      final auto = _manual.copyWith(type: type);
      await mount(tester, groups: [auto], pins: {auto.name: _hk.name});
      Finder icon(String name, TidalGlyph glyph) => find.descendant(
        of: tile(auto, name),
        matching: find.byWidgetPredicate(
          (w) => w is TidalIcon && w.glyph == glyph,
        ),
      );
      expect(icon(_jp.name, TidalGlyph.check), findsOneWidget);
      expect(icon(_hk.name, TidalGlyph.pin), findsOneWidget);
      expect(icon(_hk.name, TidalGlyph.check), findsNothing);
      await press(tester, tile(auto, _hk.name));
      expect(actions.changes.last, (auto.name, ''));
      expect(find.text('已固定 · 恢复自动'), findsNothing);
      await press(tester, tile(auto, _sg.name));
      expect(actions.changes.last, (auto.name, _sg.name));
      expect(scope.read(selectedProxyNameProvider(auto.name)), _jp.name);
      await tap(tester, '已固定 · 恢复自动');
      expect(actions.changes.last, (auto.name, ''));
    });
  }

  testWidgets('Smart toggles the Core fixed selection back to automatic', (
    tester,
  ) async {
    final smart = _manual.copyWith(
      name: 'Smart',
      type: GroupType.URLTest,
      isSmart: true,
      now: _hk.name,
      fixed: _hk.name,
    );
    await mount(tester, groups: [smart], pins: {smart.name: _jp.name});

    Finder icon(String name, TidalGlyph glyph) => find.descendant(
      of: tile(smart, name),
      matching: find.byWidgetPredicate(
        (w) => w is TidalIcon && w.glyph == glyph,
      ),
    );
    expect(icon(_hk.name, TidalGlyph.pin), findsOneWidget);
    expect(icon(_hk.name, TidalGlyph.check), findsOneWidget);

    await press(tester, tile(smart, _hk.name));
    expect(actions.changes, [(smart.name, '')]);

    scope.read(groupsProvider.notifier).value = [
      smart.copyWith(fixed: null, now: _jp.name),
    ];
    await tester.pump();
    expect(icon(_hk.name, TidalGlyph.pin), findsNothing);
    expect(icon(_jp.name, TidalGlyph.check), findsOneWidget);
  });

  testWidgets('query, sort and timeout controls stay in shared proxy state', (
    tester,
  ) async {
    await mount(tester, groups: [_manual], delays: {_sg.name: -1});
    await press(tester, find.byTooltip('排序 · 筛选'));
    await tap(tester, '隐藏超时');
    expect(scope.read(proxiesStyleSettingProvider).hideTimeoutProxies, isTrue);
    expect(find.text(_sg.name), findsNothing);
    await tap(tester, '默认排序');
    expect(
      scope.read(proxiesStyleSettingProvider).sortType,
      ProxiesSortType.delay,
    );
    await press(tester, find.byTooltip('搜索'));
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

  testWidgets('20 groups of 300 build only visible rows and jump by anchor', (
    tester,
  ) async {
    final groups = [
      for (var i = 0; i < 20; i++)
        _manual.copyWith(
          name: '分组 $i',
          now: '专线 $i-0',
          all: [
            for (var j = 0; j < 300; j++) Proxy(name: '专线 $i-$j', type: 'ss'),
          ],
        ),
    ];
    await mount(tester, groups: groups, initial: '分组 19');
    await tester.pumpAndSettle();
    expect(header(groups.last).hitTestable(), findsOneWidget);
    expect(tile(groups.last, '专线 19-0'), findsOneWidget);
    expect(tile(groups.last, '专线 19-200'), findsNothing);
    expect(find.textContaining('专线 ').evaluate().length, lessThan(40));
    final other = tester.widget<Text>(find.text('专线 19-1'));
    scope
        .read(delayDataSourceProvider.notifier)
        .setDelay(const Delay(url: _url, name: '专线 19-0', value: 23));
    await tester.pump();
    expect(find.text('23 ms'), findsWidgets);
    expect(tester.widget<Text>(find.text('专线 19-1')), same(other));
    await press(tester, find.byKey(const ValueKey(('anchor', '分组 18'))));
    await tester.pumpAndSettle();
    expect(tile(groups[18], '专线 18-0').hitTestable(), findsOneWidget);
    expect(tile(groups.last, '专线 19-0'), findsNothing);
    await press(tester, find.byKey(const ValueKey(('anchor', '分组 19'))));
    await tester.pumpAndSettle();
    expect(tile(groups.last, '专线 19-0').hitTestable(), findsOneWidget);
    await press(tester, find.byTooltip('搜索'));
    await tester.enterText(find.byType(EditableText), '专线 5-299');
    await tester.pumpAndSettle();
    expect(tile(groups[5], '专线 5-299').hitTestable(), findsOneWidget);
  });

  testWidgets(
    'regions require eight leaves and half recognized, ignoring policy references',
    (tester) async {
      final group = _manual.copyWith(
        all: [
          _jp,
          _hk,
          _sg,
          const Proxy(name: 'JP-2', type: 'ss'),
          for (var i = 0; i < 4; i++) Proxy(name: '专线 $i', type: 'ss'),
          const Proxy(name: 'DIRECT', type: 'Direct'),
          const Proxy(name: '应用', type: 'Selector'),
        ],
      );
      await mount(tester, groups: [group]);
      final chips = find.byKey(const ValueKey('regions'));
      expect(chips, findsOneWidget);
      await press(
        tester,
        find.descendant(of: chips, matching: find.text('日本')),
      );
      expect(tile(group, _sg.name), findsNothing);
      expect(tile(group, _jp.name), findsOneWidget);
      await tap(tester, '全部');
      expect(tile(group, _sg.name), findsOneWidget);
      scope.read(groupsProvider.notifier).value = [
        group.copyWith(
          all: [
            ...group.all,
            const Proxy(name: '出口', type: 'ss'),
          ],
        ),
      ];
      await tester.pump();
      expect(chips, findsNothing);
    },
  );

  for (final width in [800.0, 1100.0]) {
    testWidgets('desktop grid responds to width $width', (tester) async {
      await mount(tester, groups: [_policy], width: width);
      final columns = width < 1000 ? 3 : 4;
      double top(int i) =>
          tester.getTopLeft(tile(_policy, _policy.all[i].name)).dy;
      expect(top(columns - 1), top(0));
      expect(top(columns), greaterThan(top(0)));
    });
  }

  testWidgets('a window keeps its columns and anchors inside the page frame', (
    tester,
  ) async {
    final groups = [
      for (var g = 0; g < 8; g++)
        Group(
          name: '分组 $g',
          type: GroupType.Selector,
          hidden: false,
          all: [
            for (var i = 0; i < 60; i++) Proxy(name: '专线 $g-$i', type: 'ss'),
          ],
        ),
    ];
    await mount(tester, groups: groups, width: 2200);
    expect(tester.getTopLeft(tile(groups[0], '专线 0-0')).dx, 520);
    expect(tester.getTopRight(tile(groups[0], '专线 0-3')).dx, 1680);
    await press(tester, find.byKey(const ValueKey(('anchor', '分组 6'))));
    await tester.pumpAndSettle();
    expect(tile(groups[6], '专线 6-0').hitTestable(), findsOneWidget);
  }, variant: TargetPlatformVariant.desktop());

  for (final width in [402.0, 1100.0]) {
    testWidgets('home opens the exact server group at $width', (tester) async {
      await mount(tester, shell: true, width: width);
      await tester.tap(find.text('规则模式'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 360));
      await tester.tap(find.text(_policy.name));
      await tester.pump();
      await tester.tap(find.text('全部分组'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 360));
      await tester.pump(const Duration(milliseconds: 360));
      await tester.pump();
      expect(find.byType(TidalNodesView), findsOneWidget);
      expect(tile(_policy, _manual.name).hitTestable(), findsOneWidget);
      expect(
        scope.read(currentPageLabelProvider),
        width < 760 ? PageLabel.proxies : PageLabel.dashboard,
      );
    });
  }
}
