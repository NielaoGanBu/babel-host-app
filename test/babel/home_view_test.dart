import 'package:fl_clash/babel/gate.dart';
import 'package:fl_clash/babel/home_view.dart';
import 'package:fl_clash/babel/models.dart';
import 'package:fl_clash/babel/tidal/state.dart';
import 'package:fl_clash/babel/tidal/ui/lens_orb.dart';
import 'package:fl_clash/babel/tidal/ui/primitives.dart';
import 'package:fl_clash/babel/tidal/ui/speed_graph.dart';
import 'package:fl_clash/common/service_probe.dart' show routedOutbound;
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/ip_quality.dart';
import 'package:fl_clash/providers/outbound_ip.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/providers/routed_probe.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app.dart';

const _ip = '203.0.113.9';

const _group = Group(type: GroupType.Selector, name: '节点选择', now: '东京 03');

const _fresh = ProbeEntry(
  phase: ProbePhase.fresh,
  value: IpInfo(ip: _ip, countryCode: 'JP'),
);

class _Ips extends OutboundIpProbe {
  _Ips(this.entry);
  final ProbeEntry<IpInfo> entry;
  @override
  RoutedProbeState<String, IpInfo> build() =>
      RoutedProbeState({routedOutbound: entry});

  @override
  void refresh(Iterable<String> targets) {
    state = const RoutedProbeState({
      routedOutbound: ProbeEntry(phase: ProbePhase.probing),
    });
  }

  @override
  void watch(String target) {}

  @override
  void unwatch(String target) {}
}

BabelAccountState _account({String notice = '', String? syncError}) =>
    BabelAccountState(
      status: BabelAccountStatus.loggedIn,
      username: 'demo',
      profile: BabelProfile(
        username: 'demo',
        subUrl: 'https://example.com/s/token',
        updateIntervalHours: 12,
        nodeCount: 3,
        notice: notice,
      ),
      syncError: syncError,
    );

Future<void> _pump(
  WidgetTester tester, {
  Size size = const Size(400, 1400),
  BabelAccountState? account,
  bool running = false,
  bool shell = false,
  bool reducedMotion = false,
  CoreStatus core = CoreStatus.connected,
  ProbeEntry<IpInfo> entry = _fresh,
  List<Group> groups = const [_group],
  ValueChanged<String>? onOpenGroup,
  List<Profile> profiles = const [
    Profile(id: 1, autoUpdateDuration: Duration.zero),
  ],
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    TestApp(
      locale: const Locale('zh', 'CN'),
      overrides: [
        viewSizeProvider.overrideWithBuild((_, _) => size),
        routeTrackerProvider.overrideWithBuild(
          (_, _) => const RouteState(
            synced: true,
            live: true,
            proxied: true,
            coreEpoch: 2,
            routeVersion: 3,
          ),
        ),
        babelAccountProvider.overrideWithBuild((_, _) => account ?? _account()),
        profilesProvider.overrideWithValue(profiles),
        suspendProvider.overrideWithValue(false),
        outboundIpProbeProvider.overrideWith(() => _Ips(entry)),
        runTimeProvider.overrideWithBuild((_, _) => running ? 12000 : null),
        coreStatusProvider.overrideWithBuild((_, _) => core),
        ipQualityProvider.overrideWith(
          (_, _) async => const IpQuality(
            ip: _ip,
            source: IpQualitySource.ipLocate,
            type: IpType.residential,
          ),
        ),
        visibleGroupsStateProvider.overrideWithValue(
          GroupsState(value: groups),
        ),
        selectedProxyNameProvider(_group.name).overrideWithValue('东京 03'),
      ],
      child: Builder(
        builder: (context) {
          final page = shell
              ? const BabelGate()
              : BabelHomeView(onOpenGroup: onOpenGroup);
          return reducedMotion
              ? MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(disableAnimations: true),
                  child: page,
                )
              : page;
        },
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

void main() {
  testWidgets(
    'a fresh answer from an earlier route cannot establish protection',
    (tester) async {
      await _pump(
        tester,
        running: true,
        entry: const ProbeEntry(
          phase: ProbePhase.fresh,
          value: IpInfo(ip: _ip, countryCode: 'JP'),
          stamp: RouteStamp(
            coreEpoch: 2,
            routeVersion: 2,
            hostEpoch: 0,
            proxied: true,
          ),
        ),
      );
      expect(find.text('已保护'), findsNothing);
      expect(find.text(_ip), findsNothing);
      expect(find.text('正在确认出口'), findsWidgets);
    },
  );
  testWidgets('the shell switches pages and stops motion when requested', (
    tester,
  ) async {
    await _pump(
      tester,
      size: const Size(402, 844),
      running: true,
      shell: true,
      reducedMotion: true,
    );
    await tester.pumpAndSettle();
    expect(find.text('已保护'), findsOneWidget);
    expect(find.text('节点'), findsOneWidget);
    await tester.tap(find.text('我的'));
    await tester.pumpAndSettle();
    expect(find.byType(TidalLensOrb), findsNothing);
    await tester.tap(find.text('连接').last);
    await tester.pumpAndSettle();
    expect(find.byType(TidalLensOrb), findsOneWidget);
  });
  testWidgets('status details explain the service, core and mode', (
    tester,
  ) async {
    await _pump(tester, running: true);
    await tester.tap(find.text('已保护'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('连接状态详情'), findsOneWidget);
    expect(find.text('运行中'), findsOneWidget);
    expect(find.text('内核'), findsOneWidget);
    expect(find.text('已连接'), findsOneWidget);
  });
  testWidgets('failed probe offers an explicit recheck', (tester) async {
    await _pump(
      tester,
      running: true,
      entry: const ProbeEntry(phase: ProbePhase.failed),
    );
    expect(find.text('出口未确认'), findsWidgets);
    await tester.tap(find.text('重试'));
    await tester.pump();
    expect(find.text('正在确认出口'), findsWidgets);
    expect(find.text('已保护'), findsNothing);
  });

  testWidgets('stopped service masks even a cached exit', (tester) async {
    await _pump(tester);
    expect(find.text('未连接'), findsOneWidget);
    expect(find.text(_ip), findsNothing);
    expect(
      tester.widget<TidalLensOrb>(find.byType(TidalLensOrb)).onPressed,
      isNotNull,
    );
  });
  testWidgets('a starting core is never marked protected', (tester) async {
    await _pump(tester, running: true, core: CoreStatus.connecting);
    expect(find.text('连接中'), findsOneWidget);
    expect(find.text('已保护'), findsNothing);
  });
  testWidgets('a pending check cannot use the previous exit', (tester) async {
    await _pump(
      tester,
      running: true,
      entry: const ProbeEntry(
        phase: ProbePhase.probing,
        value: IpInfo(ip: _ip, countryCode: 'JP'),
      ),
    );
    expect(find.text('正在确认出口'), findsWidgets);
    expect(find.text(_ip), findsNothing);
    expect(find.text('已保护'), findsNothing);
  });
  testWidgets('only a confirmed exit is protected and the mask is shared', (
    tester,
  ) async {
    await _pump(tester, running: true);
    expect(find.text('已保护'), findsOneWidget);
    expect(find.text(_ip), findsOneWidget);
    await tester.tap(find.text(_ip));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('iplocate.io'), findsOneWidget);
    await tester.tap(find.byTooltip('隐藏 IP').last);
    await tester.pump();
    expect(find.text(_ip), findsNothing);
    expect(find.text('•••.•••.•••.•••'), findsNWidgets(2));
  });
  testWidgets(
    'an unavailable subscription shows the sync error and disables start',
    (tester) async {
      await _pump(
        tester,
        profiles: const [],
        account: _account(syncError: '登录已失效'),
      );
      expect(find.text('待同步'), findsOneWidget);
      expect(find.text('登录已失效'), findsOneWidget);
      expect(
        tester.widget<TidalLensOrb>(find.byType(TidalLensOrb)).onPressed,
        isNull,
      );
    },
  );
  testWidgets('places the server notice above the lens', (tester) async {
    await _pump(tester, account: _account(notice: '维护公告'));
    expect(
      tester.getTopLeft(find.text('维护公告')).dy,
      lessThan(tester.getTopLeft(find.byType(TidalLensOrb)).dy),
    );
  });
  testWidgets(
    'opens any server selector by name and excludes automatic groups',
    (tester) async {
      String? selected;
      await _pump(
        tester,
        onOpenGroup: (name) => selected = name,
        groups: const [
          Group(type: GroupType.URLTest, name: '测速自动组'),
          _group,
          Group(type: GroupType.Selector, name: '云端自定义', now: '首尔 2'),
        ],
      );
      expect(find.textContaining('节点选择'), findsOneWidget);
      await tester.tap(find.byTooltip('全部分组'));
      await tester.pumpAndSettle();
      expect(find.text('测速自动组'), findsNothing);
      await tester.tap(find.text('云端自定义'));
      await tester.pumpAndSettle();
      expect(selected, '云端自定义');
    },
  );
  testWidgets('a wide viewport puts exit and rates beside the controls', (
    tester,
  ) async {
    await _pump(tester, size: const Size(1100, 716));
    final start = tester.getCenter(find.byType(TidalLensOrb));
    expect(
      tester.getCenter(find.byType(TidalSpeedGraph)).dx,
      greaterThan(start.dx),
    );
    expect(
      tester.getCenter(find.byType(TidalSegmented<Mode>)).dx,
      closeTo(start.dx, 1),
    );
  });
  testWidgets('direct mode undo requires exit verification again', (
    tester,
  ) async {
    await _pump(tester, running: true);
    await tester.tap(find.text('直连'));
    await tester.pump();
    expect(find.text('直连模式'), findsOneWidget);
    expect(find.text('已保护'), findsNothing);
    await tester.tap(find.text('撤销'));
    await tester.pump();
    expect(find.text('已保护'), findsNothing);
    expect(find.text('正在确认出口'), findsWidgets);
  });
  testWidgets('clock and traffic ticks leave the lens widget untouched', (
    tester,
  ) async {
    await _pump(tester, running: true);
    final lens = tester.widget<TidalLensOrb>(find.byType(TidalLensOrb));
    final container = ProviderScope.containerOf(
      tester.element(find.byType(BabelHomeView)),
      listen: false,
    );
    container.read(runTimeProvider.notifier).value = 13000;
    container
        .read(trafficsProvider.notifier)
        .addTraffic(const Traffic(down: 4096, up: 200));
    await tester.pump();
    expect(find.text('00:00:13'), findsOneWidget);
    expect(tester.widget<TidalLensOrb>(find.byType(TidalLensOrb)), same(lens));
  });
  test('a failed or null exit, suspension and core failure stay distinct', () {
    TidalConnectionPhase phase({
      bool suspended = false,
      CoreStatus core = CoreStatus.connected,
      ProbeEntry<IpInfo> entry = _fresh,
    }) => tidalPhase(
      hasProfile: true,
      running: true,
      core: core,
      suspended: suspended,
      mode: Mode.rule,
      entry: entry,
    );
    expect(phase(suspended: true), TidalConnectionPhase.suspended);
    expect(phase(core: CoreStatus.disconnected), TidalConnectionPhase.failed);
    for (final value in [ProbePhase.failed, ProbePhase.fresh]) {
      expect(
        phase(entry: ProbeEntry(phase: value)),
        TidalConnectionPhase.exitUnconfirmed,
      );
    }
  });
}
