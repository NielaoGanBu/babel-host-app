import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'icons.dart';
import 'primitives.dart';
import 'tokens.dart';
import 'typography.dart';

class TidalSecretField extends StatefulWidget {
  const TidalSecretField({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.hint,
    required this.showLabel,
    required this.hideLabel,
    required this.onSubmitted,
    this.error,
    this.readOnly = false,
  });
  final TextEditingController controller;
  final FocusNode focusNode;
  final String hint, showLabel, hideLabel;
  final String? error;
  final bool readOnly;
  final ValueChanged<String> onSubmitted;
  @override
  State<TidalSecretField> createState() => _TidalSecretFieldState();
}

class _TidalSecretFieldState extends State<TidalSecretField> {
  bool _hidden = true;
  @override
  Widget build(BuildContext context) => TidalTextField(
    controller: widget.controller,
    focusNode: widget.focusNode,
    hint: widget.hint,
    glyph: TidalGlyph.lock,
    readOnly: widget.readOnly,
    secret: true,
    obscure: _hidden,
    error: widget.error,
    onSubmitted: widget.onSubmitted,
    autofillHints: const [AutofillHints.password],
    trailing: TidalIconButton(
      glyph: _hidden ? TidalGlyph.eye : TidalGlyph.mask,
      tooltip: _hidden ? widget.showLabel : widget.hideLabel,
      onPressed: () => setState(() => _hidden = !_hidden),
    ),
  );
}

class TidalTextField extends StatelessWidget {
  const TidalTextField({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.hint,
    required this.glyph,
    this.clearLabel,
    this.onSubmitted,
    this.error,
    this.trailing,
    this.autofillHints,
    this.autofocus = false,
    this.readOnly = false,
    this.secret = false,
    this.obscure = false,
    this.action = TextInputAction.done,
  });
  final TextEditingController controller;
  final FocusNode focusNode;
  final String hint;
  final TidalGlyph glyph;
  final String? clearLabel, error;
  final Widget? trailing;
  final Iterable<String>? autofillHints;
  final bool autofocus, readOnly, secret, obscure;
  final TextInputAction action;
  final ValueChanged<String>? onSubmitted;
  @override
  Widget build(BuildContext context) {
    final c = context.tidal;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AnimatedBuilder(
          animation: focusNode,
          builder: (_, child) => DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: ShapeDecoration(
              shape: TidalRadius.shape(
                TidalRadius.control,
                side: error != null || focusNode.hasFocus
                    ? BorderSide(
                        color: error == null ? c.accent : c.failure,
                        width: 1.5,
                      )
                    : BorderSide.none,
              ),
            ),
            child: child,
          ),
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            excludeFromSemantics: true,
            onTap: readOnly ? null : focusNode.requestFocus,
            child: TidalSurface(
              radius: TidalRadius.control,
              padding: const EdgeInsets.fromLTRB(16, 5, 6, 5),
              child: Row(
                spacing: 12,
                children: [
                  TidalIcon(glyph, color: c.muted),
                  Expanded(
                    child: MergeSemantics(
                      child: Semantics(
                        label: hint,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            minHeight: TidalSpace.target,
                          ),
                          child: Stack(
                            alignment: Alignment.centerLeft,
                            children: [
                              ValueListenableBuilder(
                                valueListenable: controller,
                                builder: (_, value, _) => value.text.isEmpty
                                    ? ExcludeSemantics(
                                        child: Text(
                                          hint,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TidalType.body.copyWith(
                                            color: c.muted,
                                          ),
                                        ),
                                      )
                                    : const SizedBox.shrink(),
                              ),
                              EditableText(
                                controller: controller,
                                focusNode: focusNode,
                                readOnly: readOnly,
                                autofocus: autofocus,
                                autofillHints: autofillHints,
                                cursorColor: c.accent,
                                backgroundCursorColor: c.muted,
                                selectionColor: c.active,
                                style: TidalType.body.copyWith(color: c.ink),
                                keyboardType: secret
                                    ? TextInputType.visiblePassword
                                    : TextInputType.text,
                                enableSuggestions: !secret,
                                autocorrect: false,
                                obscureText: obscure,
                                textInputAction: action,
                                onSubmitted: onSubmitted,
                                onTapOutside: (_) => focusNode.unfocus(),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  trailing ??
                      ValueListenableBuilder(
                        valueListenable: controller,
                        builder: (_, value, _) =>
                            value.text.isEmpty || clearLabel == null || readOnly
                            ? const SizedBox.square(dimension: 44)
                            : TidalIconButton(
                                glyph: TidalGlyph.close,
                                tooltip: clearLabel!,
                                onPressed: () {
                                  controller.clear();
                                  focusNode.requestFocus();
                                },
                              ),
                      ),
                ],
              ),
            ),
          ),
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Semantics(
              liveRegion: true,
              child: Text(
                error!,
                style: TidalType.caption.copyWith(color: c.failure),
              ),
            ),
          ),
      ],
    );
  }
}
