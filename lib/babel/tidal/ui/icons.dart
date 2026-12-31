import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'tokens.dart';

enum TidalGlyph {
  home,
  list,
  sliders,
  more,
  power,
  eye,
  mask,
  globe,
  user,
  search,
  speed,
  refresh,
  filter,
  shield,
  history,
  right,
  back,
  close,
  check,
  pin,
  update,
  lock,
  down,
  up,
  pause,
  info,
  rule,
  direct,
  swap,
  tower,
  alert,
  sun,
  moon,
  device,
  page,
}

class TidalIcon extends StatelessWidget {
  const TidalIcon(
    this.glyph, {
    super.key,
    this.size = 20,
    this.color,
    this.solid = 0,
  });
  final TidalGlyph glyph;
  final double size;
  final Color? color;

  /// How far the outline is filled in, as a chosen destination is.
  final double solid;

  static Path _pathOf(TidalGlyph glyph) =>
      _paths.putIfAbsent(glyph, () => _IconPainter._draw(glyph));
  static final _paths = <TidalGlyph, Path>{};

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _IconPainter(glyph, color ?? context.tidal.ink, solid),
  );
}

abstract final class TidalTower {
  static final base = Path()
    ..moveTo(4, 54.583)
    ..quadraticBezierTo(4, 53.333, 5.186, 52.938)
    ..lineTo(58.814, 35.062)
    ..quadraticBezierTo(60, 34.667, 60, 35.917)
    ..lineTo(60, 50.75)
    ..quadraticBezierTo(60, 52, 59.116, 52.884)
    ..lineTo(52.884, 59.116)
    ..quadraticBezierTo(52, 60, 50.75, 60)
    ..lineTo(5.25, 60)
    ..quadraticBezierTo(4, 60, 4, 58.75)
    ..close();
  static final middle = Path()
    ..moveTo(12, 33.24)
    ..quadraticBezierTo(12, 32, 13.176, 31.608)
    ..lineTo(50.824, 19.059)
    ..quadraticBezierTo(52, 18.667, 52, 19.907)
    ..lineTo(52, 30.76)
    ..quadraticBezierTo(52, 32, 50.824, 32.392)
    ..lineTo(13.176, 44.941)
    ..quadraticBezierTo(12, 45.333, 12, 44.093)
    ..close();
  static final top = Path()
    ..moveTo(20, 13.38)
    ..quadraticBezierTo(20, 12, 20.976, 11.024)
    ..lineTo(27.024, 4.976)
    ..quadraticBezierTo(28, 4, 29.38, 4)
    ..lineTo(42.62, 4)
    ..quadraticBezierTo(44, 4, 44, 5.38)
    ..lineTo(44, 14.62)
    ..quadraticBezierTo(44, 16, 42.691, 16.436)
    ..lineTo(21.309, 23.564)
    ..quadraticBezierTo(20, 24, 20, 22.62)
    ..close();
}

class _IconPainter extends CustomPainter {
  const _IconPainter(this.glyph, this.color, this.solid);
  final double solid;
  final TidalGlyph glyph;
  final Color color;
  static Path _draw(TidalGlyph icon) {
    final p = Path();
    void line(double x, double y, double a, double b) => p
      ..moveTo(x, y)
      ..lineTo(a, b);
    void circle(double x, double y, double r) =>
        p.addOval(Rect.fromCircle(center: Offset(x, y), radius: r));
    void arc(double start, double end) => p.addArc(
      const Rect.fromLTWH(3, 3, 18, 18),
      start * math.pi,
      end * math.pi,
    );
    switch (icon) {
      case TidalGlyph.home:
        p
          ..moveTo(4, 10.6)
          ..lineTo(12, 4)
          ..lineTo(20, 10.6)
          ..lineTo(20, 19)
          ..quadraticBezierTo(20, 20.5, 18.5, 20.5)
          ..lineTo(5.5, 20.5)
          ..quadraticBezierTo(4, 20.5, 4, 19)
          ..close();
      case TidalGlyph.list:
        line(5, 6.5, 19, 6.5);
        line(5, 12, 19, 12);
        line(5, 17.5, 13, 17.5);
      case TidalGlyph.sliders:
        line(3, 8, 12, 8);
        line(18, 8, 21, 8);
        circle(15, 8, 3);
        line(3, 16, 6, 16);
        line(12, 16, 21, 16);
        circle(9, 16, 3);
      case TidalGlyph.more:
        p
          ..moveTo(5, 9)
          ..lineTo(12, 16)
          ..lineTo(19, 9);
      case TidalGlyph.power:
        arc(-.32, 1.64);
        line(12, 2, 12, 11);
      case TidalGlyph.eye:
      case TidalGlyph.mask:
        p
          ..moveTo(1.5, 12)
          ..quadraticBezierTo(12, -3, 22.5, 12)
          ..quadraticBezierTo(12, 27, 1.5, 12)
          ..close();
        circle(12, 12, 3);
        if (icon == TidalGlyph.mask) line(3, 3, 21, 21);
      case TidalGlyph.globe:
        circle(12, 12, 9.5);
        p.addOval(const Rect.fromLTWH(8, 2.5, 8, 19));
        line(3, 12, 21, 12);
      case TidalGlyph.user:
        circle(12, 7, 4);
        p
          ..moveTo(4, 21)
          ..cubicTo(4, 11, 20, 11, 20, 21);
      case TidalGlyph.search:
        circle(10.5, 10.5, 7);
        line(16, 16, 21, 21);
      case TidalGlyph.speed:
        arc(.83, 1.34);
        line(12, 12, 17, 7);
        circle(12, 12, 1);
      case TidalGlyph.refresh:
      case TidalGlyph.update:
        arc(-.1, 1.88);
        p
          ..moveTo(19, 3)
          ..lineTo(19, 8)
          ..lineTo(14, 8);
        if (icon == TidalGlyph.update) {
          line(12, 8, 12, 16);
          p
            ..moveTo(9, 13)
            ..lineTo(12, 16)
            ..lineTo(15, 13);
        }
      case TidalGlyph.filter:
        line(2, 6, 22, 6);
        line(5, 12, 19, 12);
        line(9, 18, 15, 18);
      case TidalGlyph.shield:
        p
          ..moveTo(12, 2)
          ..lineTo(21, 6)
          ..quadraticBezierTo(21, 18, 12, 22)
          ..quadraticBezierTo(3, 18, 3, 6)
          ..close()
          ..moveTo(8, 12)
          ..lineTo(11, 15)
          ..lineTo(16, 9);
      case TidalGlyph.history:
        circle(12, 12, 9.5);
        p
          ..moveTo(12, 6)
          ..lineTo(12, 12)
          ..lineTo(16, 14);
      case TidalGlyph.right:
      case TidalGlyph.back:
        final x = icon == TidalGlyph.right ? 9.0 : 15.0;
        p
          ..moveTo(x, 5)
          ..lineTo(24 - x, 12)
          ..lineTo(x, 19);
      case TidalGlyph.close:
        line(5, 5, 19, 19);
        line(5, 19, 19, 5);
      case TidalGlyph.check:
        p
          ..moveTo(4, 12)
          ..lineTo(10, 18)
          ..lineTo(21, 6);
      case TidalGlyph.pin:
        p
          ..moveTo(8, 3)
          ..lineTo(16, 3)
          ..lineTo(17, 11)
          ..lineTo(20, 15)
          ..lineTo(4, 15)
          ..lineTo(7, 11)
          ..close();
        line(12, 15, 12, 22);
      case TidalGlyph.lock:
        p
          ..moveTo(7, 10)
          ..lineTo(7, 7)
          ..cubicTo(7, .5, 17, .5, 17, 7)
          ..lineTo(17, 10)
          ..addRSuperellipse(
            RSuperellipse.fromRectAndRadius(
              const Rect.fromLTWH(4, 10, 16, 11),
              const Radius.circular(3),
            ),
          );
        line(12, 14, 12, 17);
      case TidalGlyph.down:
      case TidalGlyph.up:
        final y = icon == TidalGlyph.down ? 20.0 : 4.0;
        line(12, 4, 12, 20);
        p
          ..moveTo(5, 12)
          ..lineTo(12, y)
          ..lineTo(19, 12);
      case TidalGlyph.pause:
        line(8, 5, 8, 19);
        line(16, 5, 16, 19);
      case TidalGlyph.info:
      case TidalGlyph.alert:
        circle(12, 12, 9.5);
        final y = icon == TidalGlyph.alert ? 7.0 : 17.0;
        line(12, y, 12, icon == TidalGlyph.alert ? 13 : 11);
        line(12, 24 - y, 12, 24 - y + .1);
      case TidalGlyph.rule:
        line(5, 5, 5, 19);
        line(5, 12, 18, 12);
        circle(18, 5, 2);
        circle(18, 19, 2);
        line(5, 5, 16, 5);
        line(5, 19, 16, 19);
      case TidalGlyph.direct:
        line(3, 12, 21, 12);
        p
          ..moveTo(14, 5)
          ..lineTo(21, 12)
          ..lineTo(14, 19);
      case TidalGlyph.swap:
        p
          ..moveTo(3, 8)
          ..lineTo(21, 8)
          ..lineTo(16, 3)
          ..moveTo(21, 16)
          ..lineTo(3, 16)
          ..lineTo(8, 21);
      case TidalGlyph.sun:
        circle(12, 12, 4);
        for (var i = 0; i < 8; i++) {
          final dx = math.cos(i * math.pi / 4);
          final dy = math.sin(i * math.pi / 4);
          line(12 + dx * 7, 12 + dy * 7, 12 + dx * 10, 12 + dy * 10);
        }
      case TidalGlyph.moon:
        p
          ..moveTo(20.5, 15)
          ..cubicTo(12, 18, 6, 10, 10, 3)
          ..cubicTo(-4, 8, 7, 30, 20.5, 15)
          ..close();
      case TidalGlyph.device:
        p.addRSuperellipse(
          RSuperellipse.fromRectAndRadius(
            const Rect.fromLTWH(6, 2, 12, 20),
            const Radius.circular(3.5),
          ),
        );
        line(10.5, 18.5, 13.5, 18.5);
      case TidalGlyph.page:
        p.addRSuperellipse(
          RSuperellipse.fromRectAndRadius(
            const Rect.fromLTWH(4, 2.5, 16, 19),
            const Radius.circular(3.5),
          ),
        );
        line(8, 8, 16, 8);
        line(8, 12, 16, 12);
        line(8, 16, 12.5, 16);
      case TidalGlyph.tower:
        p
          ..addPath(TidalTower.base, Offset.zero)
          ..addPath(TidalTower.middle, Offset.zero)
          ..addPath(TidalTower.top, Offset.zero);
    }
    return p;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final tower = glyph == TidalGlyph.tower;
    canvas.scale(size.width / (tower ? 64 : 24));
    final path = TidalIcon._pathOf(glyph);
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = tower ? PaintingStyle.fill : PaintingStyle.stroke
        ..strokeWidth = glyph == TidalGlyph.list ? 1.8 + .6 * solid : 1.8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    if (solid > 0 && glyph != TidalGlyph.list) {
      canvas.drawPath(
        path,
        Paint()
          ..color = color.withValues(
            alpha: color.a * solid * (glyph == TidalGlyph.globe ? .32 : 1),
          ),
      );
    }
  }

  @override
  bool shouldRepaint(_IconPainter oldDelegate) =>
      glyph != oldDelegate.glyph ||
      color != oldDelegate.color ||
      solid != oldDelegate.solid;
}
