import 'package:fl_clash/common/context.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/focus.dart' show RemoteFocusAdapter;

import '../ui/fields.dart';
import '../ui/icons.dart';
import '../ui/overlays.dart';
import '../ui/primitives.dart';
import '../ui/tokens.dart';
import '../ui/typography.dart';

class TidalTerms extends StatelessWidget {
  const TidalTerms({super.key});
  @override
  Widget build(BuildContext context) {
    final c = context.tidal;
    final l = context.appLocalizations;
    final sections = [
      (l.disclaimerSoftwareTitle, l.disclaimerSoftwareContent),
      (l.disclaimerUsageTitle, l.disclaimerUsageContent),
      (
        l.disclaimerResponsibilityTitle,
        '${l.disclaimerResponsibilityContent}\n\n${l.disclaimerNoServiceStatement}',
      ),
      (l.disclaimerThirdPartyTitle, l.disclaimerThirdPartyContent),
      (l.disclaimerWarrantyTitle, l.disclaimerWarrantyContent),
      (l.disclaimerLiabilityTitle, l.disclaimerLiabilityContent),
      (l.disclaimerPrivacyTitle, l.disclaimerPrivacyContent),
      (l.disclaimerLicenseTitle, l.disclaimerLicenseContent),
      (l.disclaimerChangesTitle, l.disclaimerChangesContent),
      (l.disclaimerAcceptTitle, l.disclaimerAcceptContent),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l.disclaimerDesc, style: TidalType.reading.copyWith(color: c.ink)),
        for (final (title, body) in sections) ...[
          const SizedBox(height: 26),
          Semantics(
            header: true,
            child: Text(title, style: TidalType.strong.copyWith(color: c.ink)),
          ),
          const SizedBox(height: 6),
          Text(body, style: TidalType.reading.copyWith(color: c.muted)),
        ],
        const SizedBox(height: 12),
      ],
    );
  }
}

class TidalConsentPage extends ConsumerWidget {
  const TidalConsentPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(currentBrightnessProvider) == Brightness.dark
        ? TidalColors.dark
        : TidalColors.light;
    final l = context.appLocalizations;
    return TidalTheme(
      colors: c,
      child: ColoredBox(
        color: c.canvas,
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 16,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 14,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        l.disclaimer,
                        style: TidalType.page.copyWith(color: c.ink),
                      ),
                    ),
                    const TidalHairline(),
                    const Expanded(
                      child: SingleChildScrollView(child: TidalTerms()),
                    ),
                    Builder(
                      builder: (context) => Row(
                        spacing: 16,
                        children: [
                          Expanded(
                            child: TidalButton(
                              label: l.exit,
                              quiet: true,
                              onPressed: () => Navigator.pop(context, false),
                            ),
                          ),
                          Expanded(
                            child: TidalButton(
                              label: l.agree,
                              onPressed: () async {
                                final remote = RemoteFocusAdapter.isEnabledOf(
                                  context,
                                );
                                final accepted = await TidalSheet.show<bool>(
                                  context,
                                  title: remote
                                      ? l.disclaimerAcknowledgeTitle
                                      : l.disclaimerRestateTitle,
                                  closeLabel: l.cancel,
                                  builder: (_) => _Restate(remote: remote),
                                );
                                if (accepted == true && context.mounted) {
                                  Navigator.pop(context, true);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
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

class _Restate extends StatefulWidget {
  const _Restate({required this.remote});
  final bool remote;
  @override
  State<_Restate> createState() => _RestateState();
}

class _RestateState extends State<_Restate> {
  bool _acknowledged = false;
  final _controller = TextEditingController();
  final _focus = FocusNode();
  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.appLocalizations;
    final c = context.tidal;
    final statement = l.disclaimerNoServiceStatement;
    return ValueListenableBuilder(
      valueListenable: _controller,
      builder: (context, value, _) {
        final text = value.text.trim();
        final ready = widget.remote ? _acknowledged : text == statement;
        final mismatch =
            !value.isComposingRangeValid && !statement.startsWith(text);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 14,
          children: [
            Text(
              widget.remote
                  ? l.disclaimerAcknowledgeTip
                  : l.disclaimerRestateTip,
              style: TidalType.caption.copyWith(color: c.muted),
            ),
            DecoratedBox(
              decoration: ShapeDecoration(
                shape: TidalRadius.shape(TidalRadius.control),
                color: c.fill,
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  statement,
                  style: TidalType.reading.copyWith(color: c.ink),
                ),
              ),
            ),
            if (widget.remote)
              TidalChip(
                label: l.disclaimerAcknowledgeLabel,
                selected: _acknowledged,
                glyph: TidalGlyph.check,
                onPressed: () => setState(() => _acknowledged = !_acknowledged),
              )
            else
              TidalTextField(
                controller: _controller,
                focusNode: _focus,
                hint: l.disclaimerRestateHint,
                glyph: TidalGlyph.page,
                autofocus: true,
                error: mismatch ? l.disclaimerRestateMismatch : null,
              ),
            TidalButton(
              label: l.confirm,
              onPressed: ready ? () => Navigator.pop(context, true) : null,
            ),
          ],
        );
      },
    );
  }
}
