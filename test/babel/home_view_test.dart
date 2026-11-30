import 'package:fl_clash/babel/home_view.dart';
import 'package:fl_clash/babel/models.dart';
import 'package:fl_clash/common/service_probe.dart' show routedOutbound;
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/ip_quality.dart';
import 'package:fl_clash/providers/outbound_ip.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/providers/routed_probe.dart';
import 'package:fl_clash/views/dashboard/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app.dart';

const _ip = '203.0.113.9';

const _group = Group(type: GroupType.Selector, name: '节点选择', now: '东京 03');

class _Ips extends OutboundIpProbe {
  @override
  RoutedProbeState<String, IpInfo> build() => const RoutedProbeState({
    routedOutbound: ProbeEntry(
      phase: ProbePhase.fresh,
      value: IpInfo(ip: _ip, countryCode: 'JP'),
    ),
  });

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
        babelAccountProvider.overrideWithBuild((_, _) => account ?? _account()),
        profilesProvider.overrideWithValue(profiles),
        suspendProvider.overrideWithValue(false),
        outboundIpProbeProvider.overrideWith(_Ips.new),
        ipQualityProvider.overrideWith(
          (_, _) async => const IpQuality(
            ip: _ip,
            source: IpQualitySource.ipLocate,
            type: IpType.residential,
          ),
        ),
        visibleGroupsStateProvider.overrideWithValue(
          const GroupsState(value: [_group]),
        ),
        selectedProxyNameProvider(_group.name).overrideWithValue('东京 03'),
      ],
      child: const BabelHomeView(),
    ),
  );
  await tester.pump();
  await tester.pump();
}

void main() {
  testWidgets('a stopped tunnel says so under an enabled start button', (
    tester,
  ) async {
    await _pump(tester);

    expect(find.text('未连接'), findsOneWidget);
    expect(find.text('点按按钮开始连接'), findsOneWidget);
    expect(find.byType(StartToggle), findsOneWidget);
    expect(tester.widget<StartToggle>(find.byType(StartToggle)).enabled, true);
    expect(find.text('首页'), findsWidgets);
  });

  testWidgets('the exit card leaves the start button to the page', (
    tester,
  ) async {
    await _pump(tester);

    final card = find.byType(CurrentOutboundCard);
    expect(tester.widget<CurrentOutboundCard>(card).showStart, false);
    expect(
      find.descendant(of: card, matching: find.byType(StartToggle)),
      findsNothing,
    );
  });

  testWidgets('without a subscription the hint shows the sync error', (
    tester,
  ) async {
    await _pump(
      tester,
      profiles: const [],
      account: _account(syncError: '登录已失效'),
    );

    expect(find.text('登录已失效'), findsOneWidget);
    expect(tester.widget<StartToggle>(find.byType(StartToggle)).enabled, false);
  });

  testWidgets('shows the server notice above everything else', (tester) async {
    await _pump(tester, account: _account(notice: '12/1 凌晨维护 30 分钟'));

    final notice = tester.getTopLeft(find.text('12/1 凌晨维护 30 分钟'));
    final start = tester.getTopLeft(find.byType(StartToggle));
    expect(notice.dy, lessThan(start.dy));
  });

  testWidgets('lists the node each pickable group uses', (tester) async {
    await _pump(tester);

    expect(find.text('当前节点'), findsOneWidget);
    expect(find.text('节点选择'), findsOneWidget);
    expect(find.text('东京 03'), findsOneWidget);
  });

  testWidgets('a wide window puts the nodes beside the start button', (
    tester,
  ) async {
    await _pump(tester, size: const Size(1100, 900));

    final start = tester.getCenter(find.byType(StartToggle));
    final nodes = tester.getCenter(find.text('当前节点'));
    expect(nodes.dx, greaterThan(start.dx));
    expect(nodes.dy, lessThan(start.dy + 200));
  });
}
