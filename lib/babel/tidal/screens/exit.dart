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
import '../ui/city_silhouette.dart';
import '../ui/icons.dart';
import '../ui/overlays.dart';
import '../ui/primitives.dart';
import '../ui/tokens.dart';
import '../ui/typography.dart';

class TidalExitCard extends ConsumerWidget {
  const TidalExitCard({super.key, this.wide = false, this.details = false});
  final bool wide, details;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.tidal;
    final l = context.appLocalizations;
    final phase = ref.watch(tidalPhaseProvider);
    final info = phase == TidalConnectionPhase.protected
        ? ref.watch(tidalExitProvider).value
        : null;
    final quality = info == null
        ? null
        : ref.watch(ipQualityProvider(info.ip)).value;
    final hidden = ref.watch(appSettingProvider.select((s) => s.hideIp));
    final address = info == null
        ? '—'
        : hidden
        ? '•••.•••.•••.•••'
        : info.ip;
    final hint = switch (phase) {
      TidalConnectionPhase.exitUnconfirmed => l.serviceFailed,
      TidalConnectionPhase.direct => l.direct,
      TidalConnectionPhase.verifyingExit => l.servicePending,
      _ => l.tidalExitHint,
    };
    void refresh() {
      ref.read(outboundIpProbeProvider.notifier).refresh(const [
        routedOutbound,
      ]);
      if (info != null && ref.read(ipQualityProvider(info.ip)).hasError) {
        ref.invalidate(ipQualityProvider(info.ip));
      }
    }

    final body = Stack(
      children: [
        if (info != null && !details)
          Positioned.fill(
            child: Align(
              alignment: Alignment.centerRight,
              child: FractionallySizedBox(
                widthFactor: .58,
                heightFactor: 1,
                child: SizedBox.expand(
                  child: TidalCitySilhouette(countryCode: info.countryCode),
                ),
              ),
            ),
          ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            wide ? 24 : 17,
            wide ? 14 : 2,
            12,
            wide ? 23 : 13,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: wide ? 7 : 2,
            children: [
              Row(
                children: [
                  Text(
                    l.tidalExit,
                    style: TidalType.caption.copyWith(color: c.muted),
                  ),
                  if (info != null)
                    TidalIconButton(
                      glyph: hidden ? TidalGlyph.mask : TidalGlyph.eye,
                      tooltip: hidden ? l.tidalShowIp : l.hideIp,
                      onPressed: () => ref
                          .read(appSettingProvider.notifier)
                          .update((s) => s.copyWith(hideIp: !s.hideIp)),
                    )
                  else
                    const SizedBox(height: 44),
                  const Spacer(),
                  if (!details)
                    TidalIcon(TidalGlyph.right, size: 16, color: c.muted),
                ],
              ),
              Text(
                address,
                maxLines: details ? null : 1,
                overflow: details ? null : TextOverflow.ellipsis,
                style: TidalType.ip(wide).copyWith(color: c.ink),
              ),
              if (info == null)
                Text(hint, style: TidalType.label.copyWith(color: c.muted))
              else
                _Quality(quality: quality, code: info.countryCode),
            ],
          ),
        ),
      ],
    );
    if (!details) {
      return TidalPressable(
        radius: TidalRadius.card,
        onPressed: () => TidalSheet.show<void>(
          context,
          title: l.outboundExit,
          closeLabel: l.close,
          builder: (_) => const TidalExitCard(details: true),
        ),
        child: body,
      );
    }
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
      spacing: 16,
      children: [
        TidalSurface(child: body),
        if (info != null)
          for (final field in fields.entries)
            Row(
              spacing: 10,
              children: [
                Expanded(
                  child: Text(
                    field.key,
                    style: TidalType.body.copyWith(color: c.muted),
                  ),
                ),
                Flexible(
                  child: Text(
                    field.value ?? l.unknown,
                    textAlign: TextAlign.end,
                    style: TidalType.body.copyWith(color: c.ink),
                  ),
                ),
              ],
            ),
        if (info != null || phase == TidalConnectionPhase.exitUnconfirmed)
          TidalButton(label: l.ipQualityRetry, onPressed: refresh),
      ],
    );
  }
}

class _Quality extends StatelessWidget {
  const _Quality({required this.quality, required this.code});
  final IpQuality? quality;
  final String code;
  @override
  Widget build(BuildContext context) {
    final c = context.tidal;
    final l = context.appLocalizations;
    final (color, count) = switch (quality?.level) {
      IpQualityLevel.good => (c.mint, 3),
      IpQualityLevel.normal => (c.blue, 2),
      IpQualityLevel.risky => (c.warning, 1),
      null => (c.muted, 0),
    };
    return Wrap(
      spacing: 7,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 2,
          children: [
            for (var i = 0; i < 3; i++)
              SizedBox(
                width: 5,
                height: 10,
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    shape: TidalRadius.shape(TidalRadius.pill),
                    color: i < count ? color : c.line,
                  ),
                ),
              ),
          ],
        ),
        Text(
          '${l.ipQualityShort} ${quality?.level.label(context) ?? l.unknown}',
          style: TidalType.label.copyWith(color: color),
        ),
        Text('·  $code', style: TidalType.label.copyWith(color: c.muted)),
        if (quality?.asn != null)
          Text(
            'AS${quality!.asn}',
            style: TidalType.label.copyWith(color: c.muted),
          ),
      ],
    );
  }
}
