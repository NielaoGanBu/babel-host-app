import 'package:fl_clash/babel/gate.dart';
import 'package:fl_clash/babel/home_view.dart';
import 'package:fl_clash/babel/models.dart';
import 'package:fl_clash/babel/tidal/state.dart';
import 'package:fl_clash/babel/tidal/ui/beam.dart';
import 'package:fl_clash/babel/tidal/ui/flag_badge.dart';
import 'package:fl_clash/babel/tidal/ui/glass_dock.dart';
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

const _group = Group(
  type: GroupType.Selector,
  name: '节点选择',
  now: '东京 03',
  all: [
    Proxy(name: '东京 03', type: 'Trojan'),
    Proxy(name: '新加坡 01', type: 'Trojan'),
  ],
);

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

  void put(ProbeEntry<IpInfo> entry) =>
      state = RoutedProbeState({routedOutbound: entry});
}

ProbeEntry<IpInfo> _exit(String code) => ProbeEntry(
  phase: ProbePhase.fresh,
  value: IpInfo(ip: _ip, countryCode: code),
);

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
  bool suspended = false,
  Mode mode = Mode.rule,
  Locale locale = const Locale('zh', 'CN'),
  double scale = 1,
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
      locale: locale,
      overrides: [
        if (mode != Mode.rule)
          patchClashConfigProvider.overrideWithBuild(
            (_, _) => PatchClashConfig(mode: mode),
          ),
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
        suspendProvider.overrideWithValue(suspended),
        outboundIpProbeProvider.overrideWith(() => _Ips(entry)),
        setupActionProvider.overrideWith(_Setup.new),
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
          return MediaQuery(
            data: MediaQuery.of(context).copyWith(
              disableAnimations: reducedMotion,
              textScaler: TextScaler.linear(scale),
            ),
            child: page,
          );
        },
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

/// Records what the page asks for and carries it out at once.
class _Setup extends SetupAction {
  final asked = <bool>[];
  @override
  Future<bool> setRunning(bool running, {bool initialize = false}) async {
    asked.add(running);
    ref.read(runTimeProvider.notifier).value = running ? 1000 : null;
    return true;
  }
}

final _beam = find.byType(TidalBeam);

_Setup _setup(WidgetTester tester) =>
    ProviderScope.containerOf(
          tester.element(find.byType(BabelHomeView)),
          listen: false,
        ).read(setupActionProvider.notifier)
        as _Setup;

Finder _says(String text) =>
    find.descendant(of: _beam, matching: find.text(text));

TidalBeam _light(WidgetTester tester) => tester.widget<TidalBeam>(_beam);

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
    expect(_beam, findsNothing);
    await tester.tap(find.text('首页'));
    await tester.pumpAndSettle();
    expect(_beam, findsOneWidget);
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
  testWidgets('names the confirmed exit apart from the selected node', (
    tester,
  ) async {
    await _pump(
      tester,
      running: true,
      entry: const ProbeEntry(
        phase: ProbePhase.fresh,
        value: IpInfo(ip: _ip, countryCode: 'SG'),
      ),
    );
    expect(find.text('出口 新加坡'), findsOneWidget);
    expect(find.text('东京 03'), findsOneWidget);
    expect(
      tester.widget<TidalFlagBadge>(find.byType(TidalFlagBadge)).code,
      'SG',
    );
  });
  testWidgets('an exit without a known region is called unknown', (
    tester,
  ) async {
    await _pump(
      tester,
      running: true,
      entry: const ProbeEntry(
        phase: ProbePhase.fresh,
        value: IpInfo(ip: _ip, countryCode: 'ZZ'),
      ),
    );
    expect(find.text('出口 未知'), findsOneWidget);
    expect(find.byType(TidalFlagBadge), findsNothing);
  });
  testWidgets('the landmark follows the confirmed exit and nothing else', (
    tester,
  ) async {
    await _pump(tester, running: true, entry: _exit('SG'));
    expect(_light(tester).region, 'SG');
    final ips =
        ProviderScope.containerOf(
              tester.element(find.byType(BabelHomeView)),
              listen: false,
            ).read(outboundIpProbeProvider.notifier)
            as _Ips;
    Future<void> put(ProbeEntry<IpInfo> entry) async {
      ips.put(entry);
      await tester.pump();
    }

    await put(
      const ProbeEntry(
        phase: ProbePhase.probing,
        value: IpInfo(ip: _ip, countryCode: 'SG'),
      ),
    );
    expect(_light(tester).region, isNull);
    await put(_exit('KR'));
    expect(_light(tester).region, 'KR');
    await put(const ProbeEntry(phase: ProbePhase.failed));
    expect(_light(tester).region, isNull);
  });
  testWidgets('a settled beam leaves the frame clock and holds when asked', (
    tester,
  ) async {
    await _pump(tester, running: true);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
    RenderObject sheet() => tester.renderObject(
      find.descendant(of: _beam, matching: find.byType(CustomPaint)).first,
    );
    await tester.binding.delayed(const Duration(milliseconds: 40));
    expect(sheet().debugNeedsPaint, isTrue);
    await _pump(tester, running: true, reducedMotion: true);
    await tester.binding.delayed(const Duration(milliseconds: 200));
    expect(sheet().debugNeedsPaint, isFalse);
  });
  testWidgets('the beam says what a press does and does it', (tester) async {
    final semantics = tester.ensureSemantics();
    var changes = 0;
    await _pump(tester);
    ProviderScope.containerOf(
      tester.element(find.byType(BabelHomeView)),
      listen: false,
    ).listen(isStartProvider, (_, _) => changes++);
    expect(_says('点击连接'), findsOneWidget);
    expect(
      tester.getSemantics(find.bySemanticsLabel('开始连接')),
      isSemantics(
        label: '开始连接',
        isButton: true,
        hasToggledState: true,
        isToggled: false,
        hasTapAction: true,
      ),
    );
    await tester.dragFrom(tester.getCenter(_beam), const Offset(90, 0));
    await tester.pump();
    expect(changes, 0);
    await tester.pumpWidget(const SizedBox());
    await _pump(
      tester,
      running: true,
      entry: const ProbeEntry(phase: ProbePhase.probing),
    );
    expect(_says('取消连接'), findsOneWidget);
    expect(_says('断开连接'), findsNothing);
    expect(_light(tester).light, TidalLight.seeking);
    expect(find.bySemanticsLabel('取消连接'), findsOneWidget);
    semantics.dispose();
  });
  testWidgets('a tap connects, a double tap no more than once', (tester) async {
    await _pump(tester, entry: const ProbeEntry(phase: ProbePhase.probing));
    final setup = _setup(tester);
    await tester.tapAt(tester.getTopLeft(_beam) + const Offset(20, 60));
    await tester.pump(const Duration(milliseconds: 120));
    await tester.tap(_beam);
    await tester.pump();
    expect(setup.asked, [true]);
    expect(_light(tester).light, TidalLight.seeking);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(_says('取消连接'));
    await tester.pump();
    expect(setup.asked, [true, false]);
    expect(_light(tester).light, TidalLight.idle);
  });
  testWidgets('disconnecting has a button of its own and one voice', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, running: true);
    await tester.pump(const Duration(milliseconds: 400));
    expect(_light(tester).power, isFalse);
    expect(find.bySemanticsLabel('断开连接'), findsOneWidget);
    final stop = find.ancestor(
      of: _says('断开连接'),
      matching: find.byType(TidalPressable),
    );
    expect(tester.getSize(stop).height, greaterThanOrEqualTo(44));
    await tester.tap(stop);
    await tester.pump();
    expect(_setup(tester).asked, [false]);
    expect(_light(tester).power, isTrue);
    await tester.pumpWidget(const SizedBox());
    await _pump(tester, running: true);
    await tester.tap(_beam);
    expect(_setup(tester).asked, [false]);
    semantics.dispose();
  });
  testWidgets('every state offers the action that fits it', (tester) async {
    Future<void> check(String action, {required bool power}) async {
      expect(_says(action), findsOneWidget);
      expect(_light(tester).power, power);
      await tester.pumpWidget(const SizedBox());
    }

    await _pump(tester, running: true, core: CoreStatus.disconnected);
    await tester.tap(_beam);
    expect(_setup(tester).asked, [true]);
    await check('点击重试', power: true);
    await _pump(
      tester,
      running: true,
      entry: const ProbeEntry(phase: ProbePhase.failed),
    );
    await check('断开连接', power: false);
    await _pump(tester, running: true, mode: Mode.direct);
    await check('断开连接', power: false);
    await _pump(tester, running: true, suspended: true);
    await check('断开连接', power: false);
    await _pump(tester, running: true, core: CoreStatus.connecting);
    await check('取消连接', power: true);
  });
  testWidgets('the key and its words fit a narrow screen and large text', (
    tester,
  ) async {
    for (final (running, words) in [
      (false, 'Нажмите для подключения'),
      (true, 'Отключить'),
    ]) {
      await _pump(
        tester,
        size: const Size(320, 568),
        locale: const Locale('ru'),
        scale: 1.8,
        running: running,
      );
      expect(tester.takeException(), isNull);
      final stage = tester.getRect(_beam);
      final text = tester.getRect(_says(words));
      expect(stage.contains(text.topLeft), isTrue);
      expect(text.bottom, lessThanOrEqualTo(stage.bottom));
      await tester.pumpWidget(const SizedBox());
    }
  });
  testWidgets('a waiting key breathes unless motion is reduced', (
    tester,
  ) async {
    RenderObject sheet() => tester.renderObject(
      find.descendant(of: _beam, matching: find.byType(CustomPaint)).first,
    );
    for (final still in [false, true]) {
      await _pump(tester, reducedMotion: still);
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      expect(tester.hasRunningAnimations, isFalse);
      await tester.binding.delayed(const Duration(milliseconds: 40));
      expect(sheet().debugNeedsPaint, !still);
      await tester.pumpWidget(const SizedBox());
    }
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
    expect(find.byType(TidalFlagBadge), findsNothing);
    expect(find.text(_ip), findsNothing);
    expect(_light(tester).onPressed, isNotNull);
    expect(_light(tester).light, TidalLight.idle);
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
  testWidgets(
    'only a confirmed exit is protected and its address can be masked',
    (tester) async {
      await _pump(tester, running: true);
      expect(find.text('已保护'), findsOneWidget);
      await tester.tap(find.text('出口 日本'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text(_ip), findsOneWidget);
      expect(find.text('iplocate.io'), findsOneWidget);
      await tester.tap(find.byTooltip('隐藏 IP').last);
      await tester.pump();
      expect(find.text(_ip), findsNothing);
      expect(find.text('•••.•••.•••.•••'), findsOneWidget);
    },
  );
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
      expect(_light(tester).onPressed, isNull);
    },
  );
  testWidgets('every page scrolls clear of the floating dock', (tester) async {
    await _pump(tester, size: const Size(360, 640), running: true, shell: true);
    await tester.pumpAndSettle();
    Future<void> check(String last) async {
      await tester.drag(
        find.byType(SingleChildScrollView).first,
        const Offset(0, -3000),
      );
      await tester.pumpAndSettle();
      expect(
        tester.getBottomLeft(find.text(last)).dy,
        lessThan(tester.getTopLeft(find.byType(TidalGlassDock)).dy),
      );
    }

    await check('延迟');
    await tester.tap(find.text('我的'));
    await tester.pumpAndSettle();
    await check('退出登录');
  });
  testWidgets('places the server notice above the beam', (tester) async {
    await _pump(tester, account: _account(notice: '维护公告'));
    expect(
      tester.getBottomLeft(find.text('维护公告')).dy,
      lessThan(tester.getTopLeft(_beam).dy),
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
      await tester.tap(find.text('东京 03'));
      await tester.pumpAndSettle();
      expect(find.text('新加坡 01'), findsOneWidget);
      expect(find.text('测速自动组'), findsNothing);
      await tester.tap(find.text('云端自定义'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('全部分组'));
      await tester.pumpAndSettle();
      expect(selected, '云端自定义');
    },
  );
  testWidgets('a wide viewport puts mode and rates beside the state', (
    tester,
  ) async {
    await _pump(tester, size: const Size(1100, 716), running: true);
    final state = tester.getCenter(find.text('已保护'));
    expect(
      tester.getCenter(find.byType(TidalSpeedGraph)).dx,
      greaterThan(state.dx),
    );
    expect(
      tester.getCenter(find.byType(TidalSegmented<Mode>)).dx,
      greaterThan(state.dx),
    );
    expect(tester.getSize(_beam).width, 1100);
  });
  testWidgets('a short window shows the whole page and each rate once', (
    tester,
  ) async {
    await _pump(
      tester,
      size: const Size(1152, 573),
      running: true,
      shell: true,
    );
    final page = find.descendant(
      of: find.byType(BabelHomeView),
      matching: find.byType(Scrollable),
    );
    expect(
      tester.state<ScrollableState>(page.first).position.maxScrollExtent,
      0,
    );
    expect(find.text('下载'), findsOneWidget);
    expect(find.text('延迟'), findsOneWidget);
  }, variant: TargetPlatformVariant.desktop());
  testWidgets('the smallest window keeps the stop key clear of the dock', (
    tester,
  ) async {
    await _pump(tester, size: const Size(380, 368), running: true, shell: true);
    await tester.pump(const Duration(seconds: 1));
    expect(
      tester.getBottomLeft(find.text('断开连接')).dy,
      lessThan(tester.getTopLeft(find.byType(TidalGlassDock)).dy),
    );
  }, variant: TargetPlatformVariant.desktop());
  testWidgets('direct mode undo requires exit verification again', (
    tester,
  ) async {
    await _pump(tester, running: true);
    await tester.tap(find.byTooltip('代理模式'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('直连'));
    await tester.pumpAndSettle();
    expect(find.text('本地网络'), findsOneWidget);
    expect(find.text('直连模式'), findsOneWidget);
    expect(find.text('已保护'), findsNothing);
    await tester.tap(find.text('撤销'));
    await tester.pump();
    expect(find.text('已保护'), findsNothing);
    expect(find.text('正在确认出口'), findsWidgets);
  });
  testWidgets('clock and traffic ticks leave the beam untouched', (
    tester,
  ) async {
    await _pump(tester, running: true);
    final beam = _light(tester);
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
    expect(_light(tester), same(beam));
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
