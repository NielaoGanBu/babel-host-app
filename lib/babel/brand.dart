import 'package:flutter/widgets.dart';

import 'tidal/ui/icons.dart';
import 'tidal/ui/tokens.dart';

class BabelLogo extends StatelessWidget {
  const BabelLogo({super.key});
  @override
  Widget build(BuildContext context) {
    final c = context.tidal;
    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: TidalRadius.shape(TidalRadius.pill),
        gradient: RadialGradient(
          center: const Alignment(-.4, -.6),
          radius: 1.3,
          colors: [c.mint, c.blue, c.violet],
        ),
        shadows: [
          BoxShadow(color: c.blue.withValues(alpha: .22), blurRadius: 16),
        ],
      ),
      child: SizedBox.square(
        dimension: 58,
        child: Center(
          child: TidalIcon(TidalGlyph.tower, size: 31, color: c.canvas),
        ),
      ),
    );
  }
}
