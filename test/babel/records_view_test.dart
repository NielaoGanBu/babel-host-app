import 'dart:async';

import 'package:fl_clash/babel/tidal/screens/records_view.dart';
import 'package:fl_clash/babel/tidal/ui/primitives.dart';
import 'package:fl_clash/core/controller.dart';
import 'package:fl_clash/core/interface.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:prism_ui/prism_list.dart';

import '../helpers/test_app.dart';

class _Core extends Mock implements CoreHandlerInterface {}

TrackerInfo _entry(String id, String exit, {String protocol = 'tcp'}) =>
    TrackerInfo(
      id: id,
      start: DateTime(2026, 9, 8, 10, 20),
      upload: 512,
      download: 4096,
      metadata: Metadata(
        host: '$id.example',
        destinationIP: '192.0.2.8',
        destinationPort: '443',
        process: 'browser-$id',
        network: protocol,
      ),
      chains: [exit, 'Edge-$id'],
      rule: 'DOMAIN',
      rulePayload: 'match-$id',
    );

void main() {
  late ProviderContainer scope;
  late _Core core;
  late List<TrackerInfo> items;
  Future<void> mount(
    WidgetTester tester, {
    Future<List<TrackerInfo>> Function()? read,
    Size size = const Size(402, 844),
  }) async {
    core = _Core();
    items = [
      _entry('one', 'Tokyo'),
      _entry('two', 'DIRECT'),
      _entry('three', 'REJECT-DROP', protocol: 'udp'),
    ];
    scope = ProviderContainer(
      overrides: [
        coreHandlerProvider.overrideWithValue(CoreController.scoped(core)),
      ],
    );
    addTearDown(scope.dispose);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: scope,
        child: TestApp(
          locale: const Locale('zh', 'CN'),
          child: TidalRecordsView(connectionsReader: read ?? () async => items),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text).first);
    await tester.pumpAndSettle();
  }

  testWidgets('live search combines host, IP, process, rule, chain and path', (
    tester,
  ) async {
    await mount(tester);
    expect(find.byType(PrismListView), findsOneWidget);
    await tester.enterText(
      find.byType(EditableText),
      'ONE.example 192.0.2.8 browser match-one edge-one',
    );
    await tester.pump();
    expect(find.text('one.example'), findsOneWidget);
    expect(find.text('two.example'), findsNothing);
    await tap(tester, '直连');
    expect(find.text('没有匹配的结果'), findsOneWidget);
    await tester.enterText(find.byType(EditableText), '');
    await tester.pump();
    expect(find.text('two.example'), findsOneWidget);
    await tap(tester, '已拦截');
    expect(find.text('three.example'), findsOneWidget);
    await tap(tester, '走代理');
    await tap(tester, 'one.example');
    expect(find.text('连接详情'), findsOneWidget);
    for (final value in [
      'one.example · 192.0.2.8',
      'browser-one',
      'DOMAIN(match-one)',
      'Edge-one → Tokyo',
      'Tokyo',
      '2026-09-08 10:20:00',
    ]) {
      expect(find.text(value), findsOneWidget);
    }
  });

  testWidgets(
    'a window puts the controls in two lines and each record in one',
    (tester) async {
      await mount(tester, size: const Size(1152, 605));
      double y(Finder finder) => tester.getCenter(finder.first).dy;
      expect(y(find.text('实时')), closeTo(y(find.text('记录')), 4));
      expect(y(find.text('TCP')), closeTo(y(find.byType(EditableText)), 1));
      await tap(tester, '直连');
      expect(find.text('two.example'), findsOneWidget);
      expect(find.text('one.example'), findsNothing);
      expect(
        tester.getSize(find.byType(TidalPressable).last).height,
        lessThanOrEqualTo(72),
      );
    },
    variant: TargetPlatformVariant.desktop(),
  );

  testWidgets('late live reads cannot replace throttled recent events', (
    tester,
  ) async {
    final response = Completer<List<TrackerInfo>>();
    await mount(tester, read: () => response.future);
    await tester.tap(find.text('最近'));
    await tester.pump();
    scope.read(requestsProvider.notifier).addRequest(_entry('late', 'DIRECT'));
    response.complete(items);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(find.text('late.example'), findsOneWidget);
    expect(find.text('one.example'), findsNothing);
    expect(find.byTooltip('关闭连接'), findsNothing);
    expect(find.text('关闭全部'), findsNothing);
  });

  testWidgets('individual close and confirmed close all reread live data', (
    tester,
  ) async {
    await mount(tester);
    when(() => core.closeConnection('one')).thenAnswer((_) async {
      items = items.skip(1).toList();
    });
    when(() => core.closeConnections()).thenAnswer((_) async {
      items = [];
    });
    await tester.tap(find.byTooltip('关闭连接').first);
    await tester.pumpAndSettle();
    expect(find.text('one.example'), findsNothing);
    verify(() => core.closeConnection('one')).called(1);
    await tap(tester, '关闭全部');
    await tap(tester, '取消');
    verifyNever(() => core.closeConnections());
    await tap(tester, '关闭全部');
    await tester.tap(find.text('关闭全部').last);
    await tester.pumpAndSettle();
    verify(() => core.closeConnections()).called(1);
    expect(find.text('暂无数据'), findsOneWidget);
  });

  testWidgets('a failed read can recover on the next live poll', (
    tester,
  ) async {
    var attempts = 0;
    await mount(
      tester,
      read: () async {
        if (++attempts == 1) throw StateError('unavailable');
        return items;
      },
    );
    expect(find.text('操作失败，请重试'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(find.text('one.example'), findsOneWidget);
    expect(find.text('操作失败，请重试'), findsNothing);
  });
}
