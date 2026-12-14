import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/widgets.dart';

import 'tokens.dart';

class TidalCitySilhouette extends StatelessWidget {
  const TidalCitySilhouette({super.key, required this.countryCode});
  final String countryCode;
  static const _regions = {'JP', 'HK', 'SG', 'US', 'GB', 'DE', 'TW', 'KR'};
  @override
  Widget build(BuildContext context) {
    final code = countryCode.toUpperCase();
    return RepaintBoundary(
      child: CustomPaint(
        painter: _Skyline(_regions.contains(code) ? code : '', context.tidal),
      ),
    );
  }
}

class _Skyline extends CustomPainter {
  const _Skyline(this.code, this.c);
  final String code;
  final TidalColors c;
  static final _pictures = <(String, bool), ui.Picture>{};

  ui.Picture _record() {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.saveLayer(const Rect.fromLTWH(0, 0, 240, 120), Paint());
    final random = math.Random(code.isEmpty ? 0 : code.codeUnits.last);
    final blue = c.isDark ? const Color(0xff789ae8) : const Color(0xff5987d3);
    final paint = Paint();
    void box(double x, double y, double w, double h) =>
        canvas.drawRect(Rect.fromLTWH(x, y, w, h), paint);
    void line(double x, double y, double x2, double y2, double weight) => canvas
        .drawLine(Offset(x, y), Offset(x2, y2), paint..strokeWidth = weight);
    void landmark() {
      paint.color = blue;
      switch (code) {
        case 'JP':
          canvas.drawPath(
            Path()
              ..moveTo(112, 108)
              ..quadraticBezierTo(146, 84, 149, 13)
              ..quadraticBezierTo(155, 81, 184, 108)
              ..lineTo(168, 108)
              ..quadraticBezierTo(149, 67, 128, 108)
              ..close(),
            paint,
          );
          line(149, 6, 149, 48, 2);
          box(143, 30, 13, 4);
          box(136, 61, 27, 6);
          paint.color = const Color(0xffffbdc0);
          box(139, 63, 21, 2);
          box(145, 31, 9, 2);
        case 'HK':
          canvas.drawPath(
            Path()
              ..moveTo(119, 100)
              ..lineTo(119, 37)
              ..lineTo(131, 17)
              ..lineTo(143, 31)
              ..lineTo(143, 100)
              ..close(),
            paint,
          );
          line(119, 23, 119, 44, 1);
          line(131, 9, 131, 34, 1);
          paint.color = c.drawer;
          for (var i = 0; i < 3; i++) {
            line(119, 37 + i * 21, 143, 58 + i * 21, 1);
            line(143, 37 + i * 21, 119, 58 + i * 21, 1);
          }
        case 'SG':
          for (var i = 0; i < 3; i++) {
            box(101 + i * 32, 47, 21, 55);
          }
          canvas.drawPath(
            Path()
              ..moveTo(86, 43)
              ..quadraticBezierTo(158, 43, 202, 36)
              ..quadraticBezierTo(200, 52, 112, 51)
              ..close(),
            paint,
          );
        case 'US':
          for (var i = 0; i < 5; i++) {
            box(120 + i * 3, 62 - i * 9, 36 - i * 6, 48 + i * 9);
          }
          line(138, 9, 138, 40, 2);
        case 'GB':
          box(113, 39, 22, 65);
          canvas.drawPath(
            Path()
              ..moveTo(111, 39)
              ..lineTo(124, 9)
              ..lineTo(137, 39)
              ..close(),
            paint,
          );
          canvas.drawCircle(
            const Offset(124, 51),
            8,
            paint..color = const Color(0xffffe0b5),
          );
          paint.color = c.drawer;
          line(124, 51, 124, 45, 1);
          line(124, 51, 128, 53, 1);
        case 'TW':
          line(146, 6, 146, 99, 3);
          box(141, 21, 10, 83);
          for (var i = 0; i < 7; i++) {
            final y = 28.0 + i * 9;
            canvas.drawPath(
              Path()
                ..moveTo(134, y)
                ..lineTo(158, y)
                ..lineTo(154, y + 8)
                ..lineTo(138, y + 8)
                ..close(),
              paint,
            );
          }
        case 'DE':
        case 'KR':
          line(144, 9, 144, 100, 2);
          line(144, 43, 144, 100, 5);
          if (code == 'DE') {
            canvas.drawCircle(const Offset(144, 41), 10, paint);
          } else {
            box(134, 30, 20, 16);
            box(129, 45, 30, 4);
          }
        default:
          line(117, 39, 117, 100, 3);
          line(195, 35, 195, 100, 3);
          canvas.drawPath(
            Path()
              ..moveTo(75, 76)
              ..lineTo(117, 39)
              ..quadraticBezierTo(160, 94, 195, 35)
              ..lineTo(235, 74)
              ..close(),
            paint
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.4,
          );
          paint.style = PaintingStyle.fill;
      }
    }

    for (var layer = 0; layer < 3; layer++) {
      if (layer == 1) landmark();
      for (var x = 0.0; x < 240;) {
        final w = 5 + random.nextDouble() * 13;
        final h =
            10 +
            random.nextDouble() *
                (layer == 0
                    ? 59
                    : layer == 1
                    ? 39
                    : 20);
        final y = 114 - h;
        paint.color = Color.lerp(blue, c.drawer, [.49, .33, .65][layer])!;
        box(x, y, w, 120 - y);
        for (var a = x + 2; a < x + w - 1; a += 3) {
          for (var b = y + 3; b < 114; b += 4) {
            if (random.nextDouble() < .32) {
              paint.color = random.nextBool()
                  ? const Color(0xafffdbbc)
                  : const Color(0x959ed5ff);
              box(a, b, 1.4, 1.2);
            }
          }
        }
        x += w + .4;
      }
    }
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 240, 120),
      Paint()
        ..blendMode = BlendMode.dstIn
        ..shader = const LinearGradient(
          colors: [Color(0x00000000), Color(0xff000000)],
          stops: [0, .5],
        ).createShader(const Rect.fromLTWH(0, 0, 240, 120)),
    );
    canvas.restore();
    return recorder.endRecording();
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 240, size.height / 120);
    canvas.drawPicture(_pictures.putIfAbsent((code, c.isDark), _record));
  }

  @override
  bool shouldRepaint(_Skyline oldDelegate) =>
      oldDelegate.code != code || oldDelegate.c != c;
}
