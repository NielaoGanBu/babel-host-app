import 'package:flutter/widgets.dart';

import '../ui/flag_badge.dart';
import '../ui/icons.dart';
import '../ui/tokens.dart';
import 'region_names.dart';

/// The badge of a region, or a plain globe where none is known.
class TidalRegionBadge extends StatelessWidget {
  const TidalRegionBadge({super.key, required this.code, this.width = 32});
  final String? code;
  final double width;
  @override
  Widget build(BuildContext context) {
    final code = this.code;
    final name = code == null
        ? null
        : regionName(code, Localizations.localeOf(context));
    if (name != null) {
      return Semantics(
        label: name,
        child: TidalFlagBadge(code: code!, width: width),
      );
    }
    final c = context.tidal;
    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: TidalRadius.shape(width * .2),
        color: c.fill,
      ),
      child: SizedBox(
        width: width,
        height: width / TidalFlag.aspect,
        child: Center(
          child: TidalIcon(TidalGlyph.globe, size: width * .5, color: c.muted),
        ),
      ),
    );
  }
}
