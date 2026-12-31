import 'package:fl_clash/common/context.dart';
import 'package:fl_clash/common/service_probe.dart' show routedOutbound;
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/features/ip_quality/labels.dart'
    show IpQualityLevelView, IpTypeLabel;
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/ip_quality.dart';
import 'package:fl_clash/providers/outbound_ip.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state.dart';
import '../ui/icons.dart';
import '../ui/overlays.dart';
import '../ui/primitives.dart';
import '../ui/tokens.dart';
import '../ui/typography.dart';
import 'region_badge.dart';
import 'region_names.dart';

/// The exit the probe confirmed, null in every other phase.
final tidalConfirmedExitProvider = Provider.autoDispose<IpInfo?>(
  (ref) => ref.watch(tidalPhaseProvider) == TidalConnectionPhase.protected
      ? ref.watch(tidalExitProvider).value
      : null,
);

String exitPlace(BuildContext context, IpInfo info) =>
    regionName(info.countryCode, Localizations.localeOf(context)) ??
    context.appLocalizations.unknown;

Future<void> showTidalExit(BuildContext context) => TidalSheet.show<void>(
  context,
  title: context.appLocalizations.outboundExit,
  closeLabel: context.appLocalizations.close,
  builder: (_) => const _Details(),
);

/// The address of the confirmed exit, with the switch that masks it.
class TidalExitAddress extends ConsumerWidget {
  const TidalExitAddress({super.key, required this.ip});
  final String ip;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.tidal;
    final l = context.appLocalizations;
    final hidden = ref.watch(appSettingProvider.select((s) => s.hideIp));
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            hidden ? '•••.•••.•••.•••' : ip,
            style: TidalType.address.copyWith(color: c.ink),
          ),
        ),
        TidalIconButton(
          glyph: hidden ? TidalGlyph.mask : TidalGlyph.eye,
          tooltip: hidden ? l.tidalShowIp : l.hideIp,
          onPressed: () => ref
              .read(appSettingProvider.notifier)
              .update((s) => s.copyWith(hideIp: !s.hideIp)),
        ),
      ],
    );
  }
}

(Color, int) _grade(TidalColors c, IpQualityLevel? level) => switch (level) {
  IpQualityLevel.good => (c.mint, 3),
  IpQualityLevel.normal => (c.accent, 2),
  IpQualityLevel.risky => (c.warning, 1),
  null => (c.muted, 0),
};

class _Details extends ConsumerWidget {
  const _Details();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.tidal;
    final l = context.appLocalizations;
    final phase = ref.watch(tidalPhaseProvider);
    final info = ref.watch(tidalConfirmedExitProvider);
    if (info == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 18,
        children: [
          Text(switch (phase) {
            TidalConnectionPhase.exitUnconfirmed => l.serviceFailed,
            TidalConnectionPhase.direct => l.tidalDirectHint,
            TidalConnectionPhase.verifyingExit => l.servicePending,
            _ => l.tidalExitHint,
          }, style: TidalType.body.copyWith(color: c.muted)),
          if (phase == TidalConnectionPhase.exitUnconfirmed)
            TidalButton(
              label: l.ipQualityRetry,
              onPressed: () => _refresh(ref),
            ),
        ],
      );
    }
    final quality = ref.watch(ipQualityProvider(info.ip)).value;
    final (color, bars) = _grade(c, quality?.level);
    final flags = [
      if (quality?.isProxy ?? false) l.ipFlagProxy,
      if (quality?.isVpn ?? false) l.ipFlagVpn,
      if (quality?.isTor ?? false) l.ipFlagTor,
      if (quality?.isAbuser ?? false) l.ipFlagAbuser,
    ];
    final fields = {
      l.ipType: quality?.type.label(context),
      l.ipOrganization: quality?.organization,
      l.ipAsn: quality?.asn?.toString(),
      l.ipFlags: quality == null
          ? null
          : flags.isEmpty
          ? '—'
          : flags.join(' · '),
      l.source: quality?.source.label,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          spacing: 16,
          children: [
            TidalRegionBadge(code: info.countryCode, width: 76),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  Text(
                    exitPlace(context, info),
                    style: TidalType.page.copyWith(color: c.ink),
                  ),
                  Row(
                    spacing: 8,
                    children: [
                      _Bars(color: color, count: bars),
                      Flexible(
                        child: Text(
                          '${l.ipQualityShort} ${quality?.level.label(context) ?? l.unknown}',
                          style: TidalType.caption.copyWith(color: color),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(l.tidalExit, style: TidalType.label.copyWith(color: c.muted)),
        Align(
          alignment: Alignment.centerLeft,
          child: TidalExitAddress(ip: info.ip),
        ),
        const SizedBox(height: 6),
        for (final field in fields.entries) ...[
          const TidalHairline(),
          TidalFact(field.key, field.value ?? l.unknown),
        ],
        const SizedBox(height: 12),
        TidalButton(
          label: l.ipQualityRetry,
          quiet: true,
          onPressed: () => _refresh(ref, info.ip),
        ),
      ],
    );
  }

  void _refresh(WidgetRef ref, [String? ip]) {
    ref.read(outboundIpProbeProvider.notifier).refresh(const [routedOutbound]);
    if (ip != null && ref.read(ipQualityProvider(ip)).hasError) {
      ref.invalidate(ipQualityProvider(ip));
    }
  }
}

class _Bars extends StatelessWidget {
  const _Bars({required this.color, required this.count});
  final Color color;
  final int count;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 3,
    children: [
      for (var i = 0; i < 3; i++)
        SizedBox(
          width: 5,
          height: 12,
          child: DecoratedBox(
            decoration: ShapeDecoration(
              shape: TidalRadius.shape(TidalRadius.pill),
              color: i < count ? color : context.tidal.line,
            ),
          ),
        ),
    ],
  );
}
