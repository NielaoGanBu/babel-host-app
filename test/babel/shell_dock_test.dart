import 'package:fl_clash/babel/account_view.dart';
import 'package:fl_clash/babel/brand.dart';
import 'package:fl_clash/babel/models.dart';
import 'package:fl_clash/babel/tidal/screens/nodes_view.dart';
import 'package:fl_clash/babel/tidal/shell.dart';
import 'package:fl_clash/babel/tidal/state.dart';
import 'package:fl_clash/babel/tidal/ui/glass_dock.dart';
import 'package:fl_clash/babel/tidal/ui/icons.dart';
import 'package:fl_clash/babel/tidal/ui/primitives.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app.dart';

void main() {
  late ProviderContainer scope;
  final dock = find.byType(TidalGlassDock);
  Finder tab(String name) =>
      find.descendant(of: dock, matching: find.text(name));
  PageLabel current() => scope.read(currentPageLabelProvider);
  Future<void> mount(WidgetTester tester, {double width = 402}) async {
    final size = Size(width, 850);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(bottom: 24);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    scope = ProviderContainer(
      overrides: [
        viewSizeProvider.overrideWithBuild((_, _) => size),
        tidalPhaseProvider.overrideWithValue(TidalConnectionPhase.disconnected),
        tidalTunnelProvider.overrideWithValue(false),
        babelAccountProvider.overrideWithBuild(
          (_, _) => const BabelAccountState(
            status: BabelAccountStatus.loggedIn,
            username: 'demo',
          ),
        ),
      ],
    );
    addTearDown(scope.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: scope,
        child: const TestApp(locale: Locale('zh', 'CN'), child: TidalShell()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  Future<void> finish(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 550));
    await tester.pump();
  }

  testWidgets(
    'floating lens clears the safe area and taps navigate both ways',
    (tester) async {
      await mount(tester);
      expect(tester.getSize(dock).width, 354);
      expect(tester.getBottomLeft(dock).dy, 816);
      expect(
        find.descendant(of: dock, matching: find.byType(BackdropFilter)),
        findsOneWidget,
      );
      await tester.tap(tab('我的'));
      await finish(tester);
      expect(current(), PageLabel.profiles);
      expect(find.byType(BabelAccountView), findsOneWidget);
      await tester.dragFrom(const Offset(190, 570), const Offset(0, -440));
      await finish(tester);
      expect(
        tester.getBottomLeft(find.text('退出登录')).dy,
        lessThan(tester.getTopLeft(dock).dy),
      );
      await tester.tap(tab('节点'));
      await finish(tester);
      expect(current(), PageLabel.proxies);
      expect(find.byType(TidalNodesView), findsOneWidget);
      scope.read(currentPageLabelProvider.notifier).toPage(PageLabel.dashboard);
      await finish(tester);
      expect(tester.widget<TidalGlassDock>(dock).page, 0);
    },
  );

  testWidgets(
    'drag across the lens changes content before release and snaps to the closest tab',
    (tester) async {
      await mount(tester);
      var ticks = 0;
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'HapticFeedback.vibrate' &&
            call.arguments == 'HapticFeedbackType.selectionClick') {
          ticks++;
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      final start = tester.getCenter(dock) - const Offset(133, 0);
      final gesture = await tester.startGesture(start);
      await gesture.moveBy(const Offset(30, 0));
      await tester.pump();
      await gesture.moveBy(const Offset(52, 0));
      await tester.pump();
      expect(tester.widget<TidalGlassDock>(dock).page, inExclusiveRange(.5, 1));
      expect(current(), PageLabel.proxies);
      await gesture.moveBy(const Offset(190, 0));
      await tester.pump();
      expect(current(), PageLabel.profiles);
      await gesture.up();
      await finish(tester);
      expect(tester.widget<TidalGlassDock>(dock).page, 3);
      expect(ticks, 3);
      await tester.dragFrom(
        tester.getCenter(dock) + const Offset(133, 0),
        const Offset(-90, 0),
      );
      await finish(tester);
      expect(current(), PageLabel.requests);
      expect(tester.widget<TidalGlassDock>(dock).page, 2);
      expect(ticks, 4);
    },
  );

  testWidgets(
    'horizontal body swipes continuously drive the lens and page label',
    (tester) async {
      await mount(tester, width: 360);
      expect(tester.getTopLeft(dock).dx, 24);
      final gesture = await tester.startGesture(const Offset(325, 340));
      await gesture.moveBy(const Offset(-30, 0));
      await gesture.moveBy(const Offset(-110, 0));
      await tester.pump();
      final controller = tester
          .widget<PageView>(find.byType(PageView))
          .controller!;
      expect(controller.page, inExclusiveRange(0, .5));
      expect(tester.widget<TidalGlassDock>(dock).page, controller.page);
      await gesture.moveBy(const Offset(-135, 0));
      await gesture.up();
      await finish(tester);
      expect(current(), PageLabel.proxies);
      await tester.dragFrom(const Offset(320, 310), const Offset(-280, 0));
      await finish(tester);
      expect(current(), PageLabel.requests);
      await tester.enterText(find.byType(EditableText), 'kept');
      await tester.dragFrom(const Offset(320, 410), const Offset(-280, 0));
      await finish(tester);
      expect(current(), PageLabel.profiles);
      await tester.dragFrom(const Offset(35, 310), const Offset(280, 0));
      await finish(tester);
      expect(current(), PageLabel.requests);
      expect(find.text('kept'), findsOneWidget);
      await tester.dragFrom(const Offset(35, 410), const Offset(280, 0));
      await finish(tester);
      expect(current(), PageLabel.proxies);
    },
  );

  testWidgets('wide shell keeps navigation in its top bar', (tester) async {
    await mount(tester, width: 1080);
    expect(dock, findsNothing);
    expect(find.byType(PageView), findsNothing);
    expect(find.byType(TidalSegmented<PageLabel>), findsOneWidget);
    await tester.tap(find.text('我的'));
    await finish(tester);
    expect(current(), PageLabel.profiles);
  });

  for (final width in [800.0, 1152.0, 1920.0]) {
    testWidgets(
      'a $width wide window centers its tabs and lines its pages up',
      (tester) async {
        await mount(tester, width: width);
        final tabs = find.byType(TidalSegmented<PageLabel>);
        expect(tester.getCenter(tabs).dx, width / 2);
        final edge = tester.getTopLeft(find.byType(TidalIcon).first).dx;
        expect(edge, width > 1216 ? (width - 1160) / 2 : 28);
        await tester.tap(find.text('记录'));
        await finish(tester);
        expect(tester.getTopLeft(find.text('记录').last).dx, edge);
        await tester.tap(find.text('我的'));
        await finish(tester);
        expect(tester.getTopLeft(find.byType(BabelLogo)).dx, edge);
      },
      variant: TargetPlatformVariant.desktop(),
    );
  }

  testWidgets('a tablet as wide as a window keeps its own layout', (
    tester,
  ) async {
    await mount(tester, width: 1194);
    await tester.tap(find.text('我的'));
    await finish(tester);
    expect(tester.getTopLeft(find.byType(BabelLogo)).dx, 77);
    expect(tester.getCenter(find.text('退出登录')).dx, greaterThan(1194 / 2));
  });
}
