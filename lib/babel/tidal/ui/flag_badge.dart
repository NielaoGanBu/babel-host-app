import 'package:flutter/widgets.dart';

import 'tokens.dart';
import 'typography.dart';

class TidalFlagBadge extends StatelessWidget {
  const TidalFlagBadge({super.key, required this.code, this.width = 32});
  final String code;
  final double width;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size(width, width / TidalFlag.aspect),
      painter: _Pin(code.toUpperCase(), context.tidal),
    ),
  );
}

abstract final class TidalFlag {
  static const aspect = 1200 / 866;
  static final _glyphs = <(String, double), TextPainter>{};

  static RSuperellipse shape(Rect rect) =>
      RSuperellipse.fromRectAndRadius(rect, Radius.circular(rect.width * .2));

  /// Fills [rect] with the flag from the bundled emoji font, whose flags all
  /// sit in one box: 1200 by 866 units in a 1024 unit em, 38 from the left and
  /// 783 above the baseline.
  static void paint(Canvas canvas, Rect rect, String code) {
    final size = rect.width * 1024 / 1200;
    final glyph = _glyphs.putIfAbsent(
      (code, size),
      () => TextPainter(
        text: TextSpan(
          text: String.fromCharCodes([
            for (final unit in code.codeUnits) unit - 65 + 0x1F1E6,
          ]),
          style: TidalFlagType.at(size),
        ),
        textDirection: TextDirection.ltr,
      )..layout(),
    );
    final baseline = glyph.computeDistanceToActualBaseline(
      TextBaseline.alphabetic,
    );
    glyph.paint(
      canvas,
      rect.topLeft + Offset(-38 / 1024 * size, 783 / 1024 * size - baseline),
    );
  }
}

class _Pin extends CustomPainter {
  const _Pin(this.code, this.c);
  final String code;
  final TidalColors c;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.save();
    canvas.clipRSuperellipse(TidalFlag.shape(rect));
    TidalFlag.paint(canvas, rect, code);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment(-.35, -1),
          end: Alignment(.35, 1),
          colors: [
            Color(0x66ffffff),
            Color(0x1affffff),
            Color(0x00ffffff),
            Color(0x00000000),
            Color(0x24000000),
          ],
          stops: [0, .38, .4, .7, 1],
        ).createShader(rect),
    );
    canvas.restore();
    // Keeps the edge of a flag that matches the page behind it.
    canvas.drawRSuperellipse(
      TidalFlag.shape(rect.deflate(.5)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = c.isDark ? const Color(0x4dffffff) : const Color(0x38000000),
    );
  }

  @override
  bool shouldRepaint(_Pin old) => old.code != code || old.c != c;
}
