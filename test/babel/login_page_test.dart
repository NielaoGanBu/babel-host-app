import 'package:fl_clash/babel/api.dart';
import 'package:fl_clash/babel/config.dart';
import 'package:fl_clash/babel/login_page.dart';
import 'package:fl_clash/babel/models.dart';
import 'package:fl_clash/babel/tidal/ui/primitives.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app.dart';

class _Account extends BabelAccount {
  (String, String)? submitted;
  @override
  BabelAccountState build() => const BabelAccountState.loggedOut();
  @override
  Future<void> login(String username, String password) async {
    submitted = (username, password);
    throw const BabelApiException('账号不可用');
  }
}

Future<_Account> _pump(WidgetTester tester, {bool configured = true}) async {
  babelServerOverride = configured ? 'https://example.com' : '';
  addTearDown(() => babelServerOverride = null);
  final account = _Account();
  await tester.pumpWidget(
    TestApp(
      locale: const Locale('zh', 'CN'),
      overrides: [babelAccountProvider.overrideWith(() => account)],
      child: const BabelLoginPage(),
    ),
  );
  await tester.pump();
  return account;
}

void main() {
  testWidgets('validates both fields before sending a login', (tester) async {
    final account = await _pump(tester);
    await tester.tap(find.text('登录'));
    await tester.pump();
    expect(find.text('请输入用户名和密码'), findsOneWidget);
    expect(account.submitted, isNull);
  });
  testWidgets('preserves password whitespace and displays API errors', (
    tester,
  ) async {
    final account = await _pump(tester);
    final fields = find.byType(EditableText);
    expect(tester.widget<EditableText>(fields.last).obscureText, isTrue);
    await tester.enterText(fields.first, ' demo ');
    await tester.enterText(fields.last, ' pass ');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(account.submitted, ('demo', ' pass '));
    expect(find.text('账号不可用'), findsOneWidget);
    expect(tester.widget<TidalButton>(find.byType(TidalButton)).busy, isFalse);
  });
  testWidgets('an unconfigured build blocks button and keyboard submission', (
    tester,
  ) async {
    final account = await _pump(tester, configured: false);
    expect(find.textContaining('此版本没有配置服务器地址'), findsOneWidget);
    expect(
      tester.widget<TidalButton>(find.byType(TidalButton)).onPressed,
      isNull,
    );
    await tester.enterText(find.byType(EditableText).first, 'demo');
    await tester.enterText(find.byType(EditableText).last, 'pass');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(account.submitted, isNull);
  });
}
