import 'package:fl_clash/babel/account_view.dart';
import 'package:fl_clash/babel/models.dart';
import 'package:fl_clash/babel/tidal/screens/records_view.dart';
import 'package:fl_clash/babel/tidal/screens/terms.dart';
import 'package:fl_clash/babel/tidal/state.dart';
import 'package:fl_clash/babel/tidal/ui/primitives.dart';
import 'package:fl_clash/common/context.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/providers/routed_probe.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/theme_data.dart' show ThemeMode;

import '../helpers/test_app.dart';

class _Account extends BabelAccount {
  bool signedOut = false;
  int syncs = 0;
  @override
  BabelAccountState build() => BabelAccountState(
    status: BabelAccountStatus.loggedIn,
    username: 'beryl',
    lastSync: DateTime(2026, 8, 1, 15, 35),
    profile: const BabelProfile(
      username: 'beryl',
      subUrl: 'https://example.org/private',
      updateIntervalHours: 8,
      nodeCount: 19,
      notice: '维护窗口',
    ),
  );
  @override
  Future<void> sync({bool userInitiated = false}) async {
    if (userInitiated) syncs++;
    state = state.copyWith(syncing: true);
  }

  void fail() =>
      state = state.copyWith(syncing: false, syncError: () => '订阅不可用');
  @override
  Future<void> logout() async {
    signedOut = true;
  }
}

void main() {
  late _Account account;
  late ProviderContainer scope;
  Future<void> mount(
    WidgetTester tester, {
    bool active = true,
    double width = 402,
    bool android = false,
  }) async {
    account = _Account();
    tester.view.physicalSize = Size(width, 1350);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    scope = ProviderContainer(
      overrides: [
        babelAccountProvider.overrideWith(() => account),
        tidalPhaseProvider.overrideWithValue(
          active
              ? TidalConnectionPhase.protected
              : TidalConnectionPhase.suspended,
        ),
        tidalTunnelProvider.overrideWithValue(active),
        tidalExitProvider.overrideWithValue(
          const ProbeEntry(
            phase: ProbePhase.fresh,
            value: IpInfo(ip: '203.0.113.22', countryCode: 'SG'),
          ),
        ),
      ],
    );
    addTearDown(scope.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: scope,
        child: TestApp(
          locale: const Locale('zh', 'CN'),
          child: BabelAccountView(isAndroid: android),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String label) async {
    await tester.tap(find.text(label).last);
    await tester.pumpAndSettle();
  }

  testWidgets('identity, notice, theme and manual sync follow their owners', (
    tester,
  ) async {
    await mount(tester);
    for (final value in [
      'beryl',
      '维护窗口',
      '2026-08-01 15:35',
      '19',
      '8h',
      '安全防护',
      '已接管',
      '严格路由',
    ]) {
      expect(find.textContaining(value), findsWidgets);
    }
    expect(find.textContaining('example.org'), findsNothing);
    expect(
      find.ancestor(
        of: find.text('beryl'),
        matching: find.byType(TidalSurface),
      ),
      findsNothing,
    );
    expect(
      find.ancestor(of: find.text('检查更新'), matching: find.byType(TidalSurface)),
      findsNothing,
    );
    expect(find.byType(TidalSurface), findsNWidgets(3));
    expect(find.text('断线保护'), findsNothing);
    await tester.tap(
      find.byWidgetPredicate((w) => w is TidalPressable && w.label == '深色'),
    );
    await tester.pumpAndSettle();
    expect(scope.read(themeSettingProvider).themeMode, ThemeMode.dark);
    await tester.tap(find.text('立即同步'));
    await tester.pump();
    expect(account.syncs, 1);
    expect(find.byType(TidalSpinner), findsOneWidget);
    account.fail();
    await tester.pumpAndSettle();
    expect(find.text('订阅不可用'), findsOneWidget);
  });

  testWidgets('WebRTC compares the verified IP and respects the IP mask', (
    tester,
  ) async {
    await mount(tester, width: 1040);
    await tap(tester, 'WebRTC 泄露检测');
    expect(find.text('203.0.113.22'), findsOneWidget);
    await tester.tap(find.byTooltip('隐藏 IP'));
    await tester.pumpAndSettle();
    expect(find.text('203.0.113.22'), findsNothing);
    expect(find.text('打开检测页'), findsOneWidget);
  });

  testWidgets(
    'a suspended tunnel never reports protection or a cached address',
    (tester) async {
      await mount(tester, active: false);
      expect(find.text('已暂停'), findsWidgets);
      expect(find.text('严格路由'), findsNothing);
      await tap(tester, 'WebRTC 泄露检测');
      expect(find.text('203.0.113.22'), findsNothing);
      expect(find.text('出口未确认'), findsNWidgets(2));
    },
  );

  testWidgets('Android pairs the four tiles and explains both VPN settings', (
    tester,
  ) async {
    await mount(tester, android: true);
    expect(find.byType(TidalSurface), findsNWidgets(4));
    Rect bounds(String label) => tester.getRect(
      find.ancestor(of: find.text(label), matching: find.byType(TidalSurface)),
    );
    expect(bounds('连接记录').top, bounds('隧道防护').top);
    expect(bounds('WebRTC 泄露检测').top, bounds('断线保护').top);
    expect(bounds('连接记录').size, bounds('断线保护').size);
    await tap(tester, '断线保护');
    expect(find.textContaining('始终开启'), findsOneWidget);
    expect(find.textContaining('屏蔽未使用'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(TidalButton),
        matching: find.text('去系统 VPN 设置'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('records are reachable and logout needs explicit confirmation', (
    tester,
  ) async {
    await mount(tester);
    await tap(tester, '连接记录');
    expect(find.byType(TidalRecordsPage), findsOneWidget);
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    await tap(tester, '退出登录');
    await tap(tester, '取消');
    expect(account.signedOut, isFalse);
    await tap(tester, '退出登录');
    await tap(tester, '退出登录');
    expect(account.signedOut, isTrue);
  });

  for (final remote in [true, false]) {
    testWidgets(
      'startup consent requires the complete statement, remote = $remote',
      (tester) async {
        await tester.pumpWidget(
          TestApp(
            wrapInProviderScope: true,
            remoteFocus: remote,
            locale: const Locale('zh', 'CN'),
            child: const Text('host'),
          ),
        );
        await tester.pumpAndSettle();
        final context = tester.element(find.text('host'));
        final l = context.appLocalizations;
        final result = Navigator.of(context).push<bool>(
          PageRouteBuilder(pageBuilder: (_, _, _) => const TidalConsentPage()),
        );
        await tester.pumpAndSettle();
        await tap(tester, l.agree);
        TidalButton button() => tester.widget<TidalButton>(
          find.ancestor(
            of: find.text(l.confirm),
            matching: find.byType(TidalButton),
          ),
        );
        expect(button().onPressed, isNull);
        if (remote) {
          await tap(tester, l.disclaimerAcknowledgeLabel);
        } else {
          await tester.enterText(find.byType(EditableText), 'test');
          await tester.pump();
          expect(button().onPressed, isNull);
          expect(find.text(l.disclaimerRestateMismatch), findsOneWidget);
          await tester.enterText(
            find.byType(EditableText),
            l.disclaimerNoServiceStatement,
          );
          await tester.pump();
        }
        expect(button().onPressed, isNotNull);
        await tap(tester, l.confirm);
        expect(await result, isTrue);
      },
    );
  }
}
