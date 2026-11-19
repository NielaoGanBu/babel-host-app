import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/features/form/form.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'api.dart';
import 'brand.dart';
import 'config.dart';

class BabelLoginPage extends ConsumerStatefulWidget {
  const BabelLoginPage({super.key});

  @override
  ConsumerState<BabelLoginPage> createState() => _BabelLoginPageState();
}

class _BabelLoginPageState extends ConsumerState<BabelLoginPage> {
  static const _maxCardWidth = 400.0;

  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _passwordFocus = FocusNode();
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final username = _usernameController.text.trim();
    final password = _passwordController.text;
    if (username.isEmpty || password.isEmpty) {
      setState(() => _error = '请输入用户名和密码');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await ref.read(babelAccountProvider.notifier).login(username, password);
    } on BabelApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) setState(() => _error = '登录失败，请稍后再试');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final configured = babelServerConfigured;
    final error = configured ? _error : '此版本没有配置服务器地址，请从官网重新下载';
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.alphaBlend(
              colorScheme.primary.withValues(alpha: 0.16),
              colorScheme.surface,
            ),
            colorScheme.surface,
            Color.alphaBlend(
              colorScheme.tertiary.withValues(alpha: 0.10),
              colorScheme.surface,
            ),
          ],
          stops: const [0, 0.55, 1],
        ),
      ),
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _maxCardWidth),
              child: AutofillGroup(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(child: BabelLogo(size: 72)),
                    const SizedBox(height: 20),
                    Text(
                      'Babel Host',
                      textAlign: TextAlign.center,
                      style: AppTextStyle.title1.of(context, emphasized: true),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '登录后自动同步你的订阅，打开即可使用',
                      textAlign: TextAlign.center,
                      style: AppTextStyle.subheadline
                          .of(context)
                          .copyWith(color: colorScheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 28),
                    generateSection(
                      items: [
                        FormRow(
                          title: '用户名',
                          invalid:
                              _error != null &&
                              _usernameController.text.trim().isEmpty,
                          trailing: FormRowTextField(
                            controller: _usernameController,
                            hintText: '请输入用户名',
                            textInputAction: TextInputAction.next,
                            autocorrect: false,
                            enableSuggestions: false,
                            autofocus: system.isDesktop,
                            onFieldSubmitted: (_) =>
                                _passwordFocus.requestFocus(),
                          ),
                        ),
                        FormRow(
                          title: '密码',
                          invalid:
                              _error != null &&
                              _passwordController.text.isEmpty,
                          trailing: FormRowSecretTextField(
                            controller: _passwordController,
                            focusNode: _passwordFocus,
                            hintText: '请输入密码',
                            textInputAction: TextInputAction.done,
                            onFieldSubmitted: (_) => _submit(),
                          ),
                        ),
                      ],
                    ),
                    AnimatedSize(
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOut,
                      child: error == null
                          ? const SizedBox(width: double.infinity)
                          : Padding(
                              padding: const EdgeInsets.fromLTRB(4, 12, 4, 0),
                              child: Semantics(
                                liveRegion: true,
                                child: Text(
                                  error,
                                  style: AppTextStyle.footnote
                                      .of(context, emphasized: true)
                                      .copyWith(color: colorScheme.error),
                                ),
                              ),
                            ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      height: 48,
                      child: FilledButton(
                        onPressed: configured && !_submitting ? _submit : null,
                        child: _submitting
                            ? ActivityIndicator(color: colorScheme.onPrimary)
                            : const Text('登录'),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      '账号由管理员开通。忘记密码请联系管理员。',
                      textAlign: TextAlign.center,
                      style: AppTextStyle.footnote
                          .of(context)
                          .copyWith(color: colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
