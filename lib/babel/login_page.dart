import 'package:fl_clash/common/context.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'api.dart';
import 'config.dart';
import 'tidal/ui/fields.dart';
import 'tidal/ui/icons.dart';
import 'tidal/ui/lens_orb.dart';
import 'tidal/ui/primitives.dart';
import 'tidal/ui/tokens.dart';
import 'tidal/ui/typography.dart';

class BabelLoginPage extends ConsumerStatefulWidget {
  const BabelLoginPage({super.key});
  @override
  ConsumerState<BabelLoginPage> createState() => _BabelLoginPageState();
}

class _BabelLoginPageState extends ConsumerState<BabelLoginPage> {
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _usernameFocus = FocusNode();
  final _passwordFocus = FocusNode();
  bool _submitting = false;
  String? _error;
  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    _usernameFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting || !babelServerConfigured) return;
    final l = context.appLocalizations;
    final username = _usernameController.text.trim();
    final password = _passwordController.text;
    if (username.isEmpty || password.isEmpty) {
      setState(() => _error = l.tidalCredentials);
      (username.isEmpty ? _usernameFocus : _passwordFocus).requestFocus();
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await ref.read(babelAccountProvider.notifier).login(username, password);
      TextInput.finishAutofillContext();
    } on BabelApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) setState(() => _error = l.tidalLoginFailed);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.appLocalizations;
    final c = context.tidal;
    final configured = babelServerConfigured;
    final wide = MediaQuery.sizeOf(context).width >= TidalSpace.desktop;
    final art = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TidalLensOrb(state: TidalLensState.brand, size: wide ? 300 : 192),
        Text('Babel Host', style: TidalType.brand.copyWith(color: c.ink)),
        const SizedBox(height: 8),
        Text(
          l.tidalLoginHint,
          textAlign: TextAlign.center,
          style: TidalType.body.copyWith(color: c.muted),
        ),
      ],
    );
    final form = AutofillGroup(
      onDisposeAction: AutofillContextAction.cancel,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          TidalTextField(
            controller: _usernameController,
            focusNode: _usernameFocus,
            autofocus: wide,
            readOnly: _submitting,
            hint: l.username,
            glyph: TidalGlyph.user,
            clearLabel: l.tidalClear,
            autofillHints: const [AutofillHints.username],
            action: TextInputAction.next,
            onSubmitted: (_) => _passwordFocus.requestFocus(),
          ),
          TidalSecretField(
            controller: _passwordController,
            focusNode: _passwordFocus,
            hint: l.password,
            readOnly: _submitting,
            showLabel: l.showPassword,
            hideLabel: l.hidePassword,
            onSubmitted: (_) => _submit(),
            error: configured ? _error : l.tidalNoServer,
          ),
          TidalButton(
            label: l.tidalLogin,
            busy: _submitting,
            onPressed: configured ? _submit : null,
          ),
          Text(
            l.tidalAccountHelp,
            textAlign: TextAlign.center,
            style: TidalType.label.copyWith(color: c.muted),
          ),
        ],
      ),
    );
    return ColoredBox(
      color: c.canvas,
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: wide ? 878 : 360),
                child: wide
                    ? Row(
                        spacing: 48,
                        children: [
                          Expanded(child: art),
                          Expanded(child: form),
                        ],
                      )
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 28,
                        children: [art, form],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
