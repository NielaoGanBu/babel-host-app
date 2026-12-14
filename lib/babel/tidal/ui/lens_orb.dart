import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'icons.dart';
import 'primitives.dart';
import 'tokens.dart';

enum TidalLensState {
  idle,
  spinning,
  verified,
  paused,
  direct,
  failed,
  uncertain,
  brand,
}

class TidalLensOrb extends StatefulWidget {
  const TidalLensOrb({
    super.key,
    required this.state,
    this.size = 224,
    this.onPressed,
    this.label,
  });
  final TidalLensState state;
  final double size;
  final VoidCallback? onPressed;
  final String? label;
  @override
  State<TidalLensOrb> createState() => _TidalLensOrbState();
}

class _TidalLensOrbState extends State<TidalLensOrb>
    with SingleTickerProviderStateMixin {
  late final _motion = AnimationController(vsync: this);
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(TidalLensOrb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state != widget.state) _sync();
  }

  void _sync() {
    _motion.stop();
    if (MediaQuery.disableAnimationsOf(context) ||
        !TickerMode.valuesOf(context).enabled) {
      return;
    }
    switch (widget.state) {
      case TidalLensState.spinning:
        _motion.repeat(period: TidalMotion.spin);
      case TidalLensState.verified:
        _motion.repeat(period: TidalMotion.drift);
      default:
        break;
    }
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.tidal;
    final state = widget.state;
    final tone = switch (state) {
      TidalLensState.verified => c.mint,
      TidalLensState.failed => c.failure,
      TidalLensState.direct ||
      TidalLensState.uncertain ||
      TidalLensState.paused => c.warning,
      TidalLensState.idle => c.muted,
      _ => c.blue,
    };
    final glyph = switch (state) {
      TidalLensState.brand => TidalGlyph.tower,
      TidalLensState.paused => TidalGlyph.pause,
      TidalLensState.failed => TidalGlyph.refresh,
      _ => TidalGlyph.power,
    };
    final lens = SizedBox.square(
      dimension: widget.size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _motion,
              builder: (_, child) => Transform.rotate(
                angle: switch (state) {
                  TidalLensState.spinning => _motion.value * 2 * math.pi,
                  TidalLensState.verified =>
                    math.sin(_motion.value * 2 * math.pi) * .095,
                  _ => 0.0,
                },
                child: child,
              ),
              child: RepaintBoundary(
                child: CustomPaint(
                  isComplex: true,
                  painter: _Refraction(c, state),
                ),
              ),
            ),
          ),
          FractionallySizedBox(
            widthFactor: .48,
            heightFactor: .48,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    c.isDark
                        ? const Color(0xff33476a)
                        : const Color(0xffffffff),
                    c.drawer,
                    c.canvas,
                  ],
                ),
                border: Border.all(
                  color: c.blue.withValues(alpha: .42),
                  width: 1.3,
                ),
                boxShadow: [
                  BoxShadow(
                    color: c.canvas.withValues(alpha: .8),
                    blurRadius: 8,
                    offset: const Offset(0, 5),
                  ),
                  BoxShadow(
                    color: tone.withValues(alpha: .22),
                    blurRadius: 12,
                    offset: const Offset(0, -2),
                  ),
                ],
              ),
              child: Center(
                child: TidalIcon(glyph, size: widget.size * .21, color: tone),
              ),
            ),
          ),
        ],
      ),
    );
    return RepaintBoundary(
      child: SizedBox(
        width: double.infinity,
        height: widget.size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: RepaintBoundary(child: CustomPaint(painter: _Waves(c))),
            ),
            if (state == TidalLensState.brand)
              lens
            else
              TidalPressable(
                onPressed: widget.onPressed,
                label: widget.label,
                radius: TidalRadius.pill,
                child: lens,
              ),
          ],
        ),
      ),
    );
  }
}

class _Refraction extends CustomPainter {
  const _Refraction(this.c, this.state);
  final TidalColors c;
  final TidalLensState state;
  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(r / 100);
    const rect = Rect.fromLTRB(-100, -100, 100, 100);
    final muted =
        state == TidalLensState.idle ||
        state == TidalLensState.paused ||
        state == TidalLensState.direct;
    final blue = state == TidalLensState.failed
        ? c.failure
        : muted
        ? c.muted
        : const Color(0xff50caff);
    final violet = state == TidalLensState.failed
        ? c.warning
        : muted
        ? c.blue
        : const Color(0xffaf84ff);
    final edge = c.isDark ? const Color(0xffe7fcff) : const Color(0xffffffff);
    final well = c.isDark ? const Color(0xff12244b) : const Color(0xff6489c9);
    canvas.drawCircle(
      Offset.zero,
      100,
      Paint()
        ..shader = RadialGradient(
          colors: [
            c.canvas,
            well,
            blue.withValues(alpha: .34),
            blue.withValues(alpha: 0),
          ],
          stops: const [0, .48, .74, 1],
        ).createShader(rect),
    );
    if (state == TidalLensState.direct) {
      final mask = Path();
      for (final start in [.4, math.pi + .4]) {
        mask
          ..moveTo(0, 0)
          ..arcTo(rect, start, 2.52, false)
          ..close();
      }
      canvas.clipPath(mask);
    }
    final face = Paint()..style = PaintingStyle.stroke;
    for (var band = 0; band < 3; band++) {
      final angle = band * 2 * math.pi / 3;
      canvas.save();
      canvas.rotate(angle);
      final sweep = SweepGradient(
        colors: [
          well,
          blue,
          edge,
          blue,
          well,
          violet,
          edge,
          violet,
          well,
          blue,
          well,
        ],
        stops: const [0, .085, .137, .175, .325, .42, .481, .51, .64, .84, 1],
        transform: GradientRotation(.48 * band),
      ).createShader(rect);
      final glint = SweepGradient(
        colors: [edge, blue.withValues(alpha: .15), violet, edge, well, edge],
      ).createShader(rect);
      for (var i = 0; i < 19; i++) {
        final t = i / 18;
        final path = Path()
          ..moveTo(78 + t * 10, 0)
          ..cubicTo(78 + t * 10, 46 + t * 12, 14, 99 - t * 11, -37, 66 - t * 22)
          ..cubicTo(
            -94 + t * 18,
            29 - t * 13,
            -62 + t * 6,
            -59 - t * 8,
            -15,
            -69 - t * 19,
          )
          ..cubicTo(29, -78 - t * 21, 78 + t * 10, -51 - t * 15, 78 + t * 10, 0)
          ..close();
        final bright = i == 0 || i == 18 || i == 11;
        face
          ..shader = bright ? glint : sweep
          ..strokeWidth = bright ? .8 : 2.2
          ..color = Color.fromRGBO(
            255,
            255,
            255,
            muted
                ? .35
                : bright
                ? .98
                : .38 + .23 * math.sin(t * 16),
          );
        canvas.drawPath(path, face);
      }
      canvas.restore();
    }
    face
      ..shader = SweepGradient(
        colors: [blue, edge, well, violet, edge, blue],
      ).createShader(rect)
      ..color = edge;
    for (final radius in [49.5, 52.0, 87.0, 89.0]) {
      canvas.drawCircle(
        Offset.zero,
        radius,
        face..strokeWidth = radius == 49.5 ? 1.6 : .65,
      );
    }
  }

  @override
  bool shouldRepaint(_Refraction oldDelegate) =>
      c != oldDelegate.c || state != oldDelegate.state;
}

class _Waves extends CustomPainter {
  const _Waves(this.c);
  final TidalColors c;
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          radius: .54,
          colors: [
            c.blue.withValues(alpha: c.isDark ? .24 : .12),
            c.blue.withValues(alpha: 0),
          ],
        ).createShader(rect),
    );
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .52;
    for (var j = 0; j < 2; j++) {
      final color = (j == 0 ? c.blue : c.violet);
      pen.shader = LinearGradient(
        colors: [
          color.withValues(alpha: 0),
          color.withValues(alpha: .22),
          color.withValues(alpha: .06),
          color.withValues(alpha: .23),
          color.withValues(alpha: 0),
        ],
        stops: const [0, .16, .5, .84, 1],
      ).createShader(rect);
      for (var i = 0; i < 34; i++) {
        final t = i / 33 - .5;
        final s = j == 0 ? 1 : -1;
        canvas.drawPath(
          Path()
            ..moveTo(0, h * (.5 + .26 * t + .07 * s))
            ..cubicTo(
              .23 * w,
              h * (.5 + .55 * t - .42 * s),
              .29 * w,
              h * (.5 + .12 * t + .4 * s),
              .53 * w,
              h * (.5 - .38 * t),
            )
            ..cubicTo(
              .73 * w,
              h * (.5 - .45 * t - .34 * s),
              .77 * w,
              h * (.5 - .14 * t + .33 * s),
              w,
              h * (.5 + .25 * t - .12 * s),
            ),
          pen,
        );
      }
    }
    final rand = math.Random(92);
    pen
      ..shader = null
      ..style = PaintingStyle.fill;
    for (var i = 0; i < 165; i++) {
      final x = rand.nextDouble();
      pen.color = c.blue.withValues(alpha: rand.nextDouble() * .52);
      canvas.drawCircle(
        Offset(x * w, (.5 + (rand.nextDouble() - rand.nextDouble()) * .41) * h),
        rand.nextDouble() * .84,
        pen,
      );
    }
  }

  @override
  bool shouldRepaint(_Waves oldDelegate) => oldDelegate.c != c;
}
