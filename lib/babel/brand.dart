import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import 'tidal/ui/icons.dart';

class BabelLogo extends StatelessWidget {
  const BabelLogo({super.key, this.size = 58});

  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: const _LogoPainter());
}

class _LogoPainter extends CustomPainter {
  const _LogoPainter();

  static final _tile = RSuperellipse.fromRectAndRadius(
    const Rect.fromLTWH(0, 0, 1024, 1024),
    const Radius.circular(242),
  );
  static final _sea = Paint()
    ..shader = ui.Gradient.radial(
      const Offset(330, 32 * 895 / 1030),
      895,
      const [Color(0xFF152340), Color(0xFF0B1120), Color(0xFF070B14)],
      const [0, .63, 1],
      TileMode.clamp,
      Matrix4.diagonal3Values(1, 1030 / 895, 1).storage,
    );
  static final _rim = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2
    ..shader = ui.Gradient.linear(
      const Offset(150, 0),
      const Offset(716, 1024),
      const [Color(0x3BE6F7FF), Color(0x08BDD5FF), Color(0x0A6991BA)],
      const [0, .36, 1],
    );
  static final _base = _Glaze(
    TidalTower.base,
    const Offset(4, 53.333),
    const Offset(60, 34.667),
    60,
    const [0xFFE8F3FF, 0xFFCEDFF5, 0xFFA5BCDA, 0xFF829AB9, 0xFF697F9F],
    const [0xFFA6BDD5, 0xFF67819F, 0xFF485E7A],
    reflection: const Color(0x38E9F6FF),
  );
  static final _middle = _Glaze(
    TidalTower.middle,
    const Offset(12, 32),
    const Offset(52, 18.667),
    45.333,
    const [0xFFFAFFFF, 0xFFF5FAFF, 0xFFE0EBFA, 0xFFCADAEE, 0xFFB5C7DE],
    const [0xFFCDE3F5, 0xFF94AFC5, 0xFF657E99],
    reflection: const Color(0x9956F9D6),
  );
  static final _top = _Glaze(
    TidalTower.top,
    const Offset(20, 12),
    const Offset(44, 4),
    24,
    const [0xFFA2FFEA, 0xFF70EFD4, 0xFF44DBBC, 0xFF27B6A5, 0xFF11968E],
    const [0xFF44C7B6, 0xFF158D85, 0xFF0B6769],
  );

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / 1024, size.height / 1024)
      ..drawRSuperellipse(_tile, _sea)
      ..drawRSuperellipse(_tile, _rim)
      ..translate(152, 134)
      ..scale(11.25);
    _base.paint(canvas);
    _middle.paint(canvas);
    _top.paint(canvas);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LogoPainter oldDelegate) => false;
}

class _Glaze {
  _Glaze(
    this.path,
    Offset left,
    Offset right,
    double bottom,
    List<int> face,
    List<int> edge, {
    Color? reflection,
  }) {
    _edge = _gradient(left, right.translate(0, 7), edge, const [0, .5, 1]);
    _face = _gradient(
      Offset(left.dx, right.dy + 1),
      Offset(right.dx - 4, bottom + 2),
      face,
      const [0, .25, .5, .75, 1],
    );
    _glint =
        _gradient(
            left,
            right,
            const [0xA8FFFFFF, 0xFCFFFFFF, 0x40F6FFFF, 0xE0FBFFFF, 0x73FFFFFF],
            const [0, .18, .56, .93, 1],
          )
          ..style = PaintingStyle.stroke
          ..strokeWidth = .27;
    if (reflection == null) {
      _shade = _gradient(
        const Offset(23, 9),
        const Offset(40, 21),
        const [0x40FFFFFF, 0x00FFFFFF, 0x2100605E],
        const [0, .32, 1],
      );
    } else {
      _shade = _gradient(
        left,
        left.translate(5, 15),
        const [0x30082847, 0x0F294167, 0x00385370, 0x0DFAFCFF, 0x12294567],
        const [0, .24, .46, .75, 1],
      );
      _tint = Paint()
        ..shader = ui.Gradient.linear(
          left,
          left.translate(2.4, 7.2),
          [
            reflection,
            reflection.withValues(alpha: .13),
            reflection.withValues(alpha: 0),
          ],
          const [0, .38, 1],
        );
      _occlusion = _gradient(
        left.translate(1, .3),
        left.translate(3.1, 6.6),
        const [0x37062D4C, 0x14133254, 0x00132945],
        const [0, .36, 1],
      )..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.68);
      _overlap = Rect.fromLTRB(left.dx + 7, 0, right.dx - 6, 64);
    }
  }

  final Path path;
  late final Paint _edge, _face, _shade, _glint;
  Paint? _tint, _occlusion;
  Rect? _overlap;

  static Paint _gradient(
    Offset start,
    Offset end,
    List<int> colors,
    List<double> stops,
  ) => Paint()
    ..shader = ui.Gradient.linear(
      start,
      end,
      colors.map(Color.new).toList(),
      stops,
    );

  static final _shadow = Paint()
    ..color = const Color(0xAD010718)
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.68);
  static final _contact = Paint()
    ..color = const Color(0xCC010516)
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, .62);
  static final _glow = Paint()
    ..color = const Color(0x2531E8CA)
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.45);
  static final _highlight = Paint()
    ..color = const Color(0x26FFFFFF)
    ..style = PaintingStyle.stroke
    ..strokeWidth = .6;

  void paint(Canvas canvas) {
    void shifted(double x, double y, Paint paint) => canvas
      ..save()
      ..translate(x, y)
      ..drawPath(path, paint)
      ..restore();

    shifted(.3, 2.1, _shadow);
    shifted(0, 1.39, _contact);
    if (_tint == null) shifted(0, 1.1, _glow);
    shifted(0, .85, _edge);
    canvas
      ..drawPath(path, _face)
      ..save()
      ..clipPath(path)
      ..drawPaint(_shade);
    if (_tint case final tint?) {
      canvas
        ..drawPaint(tint)
        ..drawRect(_overlap!, _occlusion!);
    }
    canvas.drawPath(path, _glint);
    shifted(.12, .47, _highlight);
    canvas.restore();
  }
}
