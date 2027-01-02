import 'dart:math' as math;

import 'package:fl_clash/common/context.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'api.dart';
import 'config.dart';
import 'tidal/desk.dart';
import 'tidal/ui/beam.dart';
import 'tidal/ui/fields.dart';
import 'tidal/ui/icons.dart';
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
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= TidalSpace.desktop;
    // Only the beam still reaches the edge of a window wider than the page.
    final spare = TidalDesk.platform ? math.max(0.0, width / 2 - 580) : 0.0;
    final fade = width / 2 + spare;
    final beam = TidalBeam(
      light: _submitting ? TidalLight.seeking : TidalLight.open,
    );
    final intro = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        Semantics(
          header: true,
          child: Text(
            'Babel Host',
            textAlign: TextAlign.center,
            style: TidalType.brand.copyWith(color: c.ink),
          ),
        ),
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
            style: TidalType.caption.copyWith(color: c.muted),
          ),
        ],
      ),
    );
    return ColoredBox(
      color: c.canvas,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: wide
            ? Row(
                children: [
                  Expanded(
                    child: OverflowBox(
                      alignment: Alignment.centerLeft,
                      minWidth: 0,
                      maxWidth: fade,
                      child: Center(
                        child: ShaderMask(
                          blendMode: BlendMode.dstIn,
                          shaderCallback: LinearGradient(
                            colors: const [
                              Color(0xffffffff),
                              Color(0x00ffffff),
                            ],
                            stops: spare == 0
                                ? const [.7, 1]
                                : [(width / 2 - 174) / fade, width / 2 / fade],
                          ).createShader,
                          child: SizedBox(height: 420, child: beam),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: SingleChildScrollView(
                        padding: EdgeInsets.fromLTRB(28, 28, 28 + spare, 28),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 380),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            spacing: 28,
                            children: [intro, form],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              )
            : SizedBox.expand(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      SizedBox(
                        height:
                            MediaQuery.paddingOf(context).top +
                            (MediaQuery.sizeOf(context).height * .3).clamp(
                              150,
                              270,
                            ),
                        child: beam,
                      ),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 420),
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            24,
                            4,
                            24,
                            24 + MediaQuery.paddingOf(context).bottom,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            spacing: 26,
                            children: [intro, form],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}
