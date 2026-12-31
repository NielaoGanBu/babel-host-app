import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

/// The landmarks a beam can carry, drawn as data for its shader rather than as
/// a picture: red is where an edge is, green how much glass stands there, and
/// blue the two blurred, which is where the light around them gives way.
abstract final class TidalLandmark {
  static const size = Size(220, 200);
  static const _ground = 199.0;

  static final Map<String, void Function(_Pen)> _drawings = {
    'JP': _tokyoTower,
    'HK': _bankOfChina,
    'SG': _marinaBay,
    'US': _empireState,
    'GB': _elizabethTower,
    'DE': _brandenburgGate,
    'TW': _taipei101,
    'KR': _seoulTower,
  };

  static Iterable<String> get regions => _drawings.keys;

  /// The region whose landmark stands for [code], null where there is none.
  static String? of(String? code) {
    final region = code?.toUpperCase();
    return _drawings.containsKey(region) ? region : null;
  }

  static ui.Image image(String region, int width) {
    final scale = width / size.width;
    final drawing = _record((canvas) => _drawings[region]!(_Pen(canvas)));
    final data = _record((canvas) {
      canvas
        ..scale(scale)
        ..drawColor(const Color(0xff000000), BlendMode.src)
        ..drawPicture(drawing)
        ..saveLayer(
          Offset.zero & size,
          Paint()
            ..blendMode = BlendMode.plus
            ..imageFilter = ui.ImageFilter.blur(sigmaX: 6, sigmaY: 6)
            ..colorFilter = const ColorFilter.matrix([
              ...[0, 0, 0, 0, 0],
              ...[0, 0, 0, 0, 0],
              ...[.7, .8, 0, 0, 0],
              ...[0, 0, 0, 1, 0],
            ]),
        )
        ..drawPicture(drawing)
        ..restore();
    });
    try {
      return data.toImageSync(width, (size.height * scale).round());
    } finally {
      drawing.dispose();
      data.dispose();
    }
  }

  static ui.Image blank() {
    final picture = _record(
      (canvas) => canvas.drawColor(const Color(0xff000000), BlendMode.src),
    );
    try {
      return picture.toImageSync(1, 1);
    } finally {
      picture.dispose();
    }
  }

  static ui.Picture _record(void Function(Canvas) draw) {
    final recorder = ui.PictureRecorder();
    draw(Canvas(recorder));
    return recorder.endRecording();
  }

  static void _tokyoTower(_Pen pen) {
    double half(double y) => 2.2 + 27 * math.exp((y - _ground) / 40);
    const x = 126.0;
    pen
      ..curve((4, 199), (42, 172), (58, 143), ink: .42)
      ..line([(58, 143), (62, 141.5), (67, 143), (72, 141.5)], ink: .42)
      ..curve((72, 141.5), (88, 172), (128, 199), ink: .42)
      ..line([
        (50, 156),
        (55, 160),
        (59, 155),
        (64, 162),
        (69, 155),
        (74, 160),
        (80, 155),
      ], ink: .34);
    final levels = [199.0, 176.0, 157.0, 141.0, 128.0, 117.0];
    final upper = [107.0, 98.0, 89.0, 81.0, 73.0, 66.0, 60.0];
    pen.shape([
      for (var y = 199.0; y > 30; y -= 6) (x - half(y), y),
      for (var y = 31.0; y <= 199; y += 6) (x + half(y), y),
    ], glass: .5);
    for (final run in [levels, upper]) {
      for (var i = 0; i < run.length; i++) {
        final y = run[i];
        final w = half(y);
        if (i > 0 || run == upper) pen.line([(x - w, y), (x + w, y)], ink: .6);
        if (i == run.length - 1) continue;
        final next = run[i + 1];
        final v = half(next);
        if (i == 0 && run == levels) continue;
        pen
          ..line([(x - w, y), (x + v, next)], ink: .5, width: .7)
          ..line([(x + w, y), (x - v, next)], ink: .5, width: .7);
      }
    }
    pen
      ..curve((x - 21, 199), (x, 160), (x + 21, 199), ink: .8)
      ..line([(x - half(187), 187), (x - 16, 187)], ink: .5)
      ..line([(x + half(187), 187), (x + 16, 187)], ink: .5)
      ..box(x - 9, 189, 18, 10, glass: .3, ink: .5)
      ..shape([
        (x - 11, 116),
        (x - 12.5, 107),
        (x + 12.5, 107),
        (x + 11, 116),
      ], glass: .9)
      ..line([(x - 12, 111.5), (x + 12, 111.5)], ink: .8)
      ..box(x - 9, 103.5, 18, 3.5, glass: .6, ink: .7)
      ..shape([
        (x - 5.5, 60),
        (x - 6.5, 54),
        (x + 6.5, 54),
        (x + 5.5, 60),
      ], glass: .9)
      ..box(x - 2, 30, 4, 24, glass: .6, ink: .9)
      ..line([(x - 2, 46), (x + 2, 40)], ink: .5, width: .7)
      ..line([(x - 2, 40), (x + 2, 46)], ink: .5, width: .7)
      ..line([(x, 30), (x, 6)], width: 1.3)
      ..line([(x - 2, 22), (x + 2, 22)], ink: .8)
      ..line([(x - 1.5, 15), (x + 1.5, 15)], ink: .8);
  }

  static void _bankOfChina(_Pen pen) {
    pen
      ..box(38, 118, 20, 81, glass: .2, ink: .36)
      ..rows(38, 58, 124, 198, 7, ink: .16)
      ..box(20, 146, 20, 53, glass: .2, ink: .3)
      ..rows(20, 40, 152, 198, 7, ink: .14)
      ..shape(
        [
          (144, 199),
          (144, 74),
          (147, 62),
          (150, 56),
          (166, 56),
          (169, 62),
          (172, 74),
          (172, 199),
        ],
        glass: .32,
        ink: .55,
      );
    for (final x in [149.0, 153.5, 158.0, 162.5, 167.0]) {
      pen.line([(x, 57), (x, 199)], ink: .22, width: .7);
    }
    for (final y in [74.0, 104.0, 134.0, 164.0]) {
      pen.line([(144, y), (172, y)], ink: .4, width: .7);
    }
    const left = 80.0, mid = 105.0, right = 130.0;
    pen
      ..shape([(left, 199), (left, 104), (mid, 79), (mid, 199)], glass: .5)
      ..shape([(mid, 199), (mid, 32), (right, 57), (right, 199)], glass: .85)
      ..line([(mid, 79), (right, 104)], ink: .9)
      ..line([(left, 104), (mid, 129), (right, 104)], ink: .9)
      ..line([(right, 57), (mid, 82)], ink: .9)
      ..line([(left, 154), (mid, 129), (right, 154)], ink: .9)
      ..line([(left, 154), (mid, 179), (right, 154)], ink: .9)
      ..line([(left, 199), (mid, 179), (right, 199)], ink: .9)
      ..line([(left, 154), (right, 154)], ink: .5)
      ..line([(left, 104), (right, 104)], ink: .3)
      ..rows(left, right, 110, 198, 6.2, ink: .13)
      ..line([(109, 36), (109, 6)], width: 1.3)
      ..line([(115, 42), (115, 12)], width: 1.3)
      ..shape([(170, 190), (208, 190), (203, 198.5), (176, 198.5)], glass: .9);
    for (final (x, top, w) in [(178.0, 170.0, 11.0), (191.0, 163.0, 14.0)]) {
      pen
        ..sail(x, top, w, 188)
        ..line([(x, top - 4), (x, 190)], ink: .8);
    }
  }

  static void _marinaBay(_Pen pen) {
    for (final x in [47.0, 104.0, 161.0]) {
      pen
        ..shape([
          (x - 15, 90),
          (x + 15, 90),
          (x + 20, 199),
          (x - 20, 199),
        ], glass: .5)
        ..shape(
          [(x + 1, 90), (x + 15, 90), (x + 20, 199), (x + 7, 199)],
          glass: .85,
          ink: .75,
        );
      for (var y = 97.0; y < 196; y += 6.4) {
        final spread = (y - 90) / 109 * 5;
        pen.line([(x - 15 - spread, y), (x + 15 + spread, y)], ink: .26);
      }
      pen
        ..curve((x + 1, 90), (x + 1, 160), (x - 8, 199), ink: .75)
        ..box(x - 12, 86, 24, 4, glass: .3, ink: .5);
    }
    final deck = Path()
      ..moveTo(12, 76)
      ..quadraticBezierTo(110, 70, 209, 72)
      ..quadraticBezierTo(203, 85, 180, 86)
      ..lineTo(34, 87)
      ..quadraticBezierTo(18, 86, 12, 76)
      ..close();
    pen
      ..path(deck, glass: 1)
      ..curve((16, 80), (110, 75), (206, 77), ink: .5);
    for (final (x, r) in [
      (32.0, 1.6),
      (37.0, 2.2),
      (43.0, 1.8),
      (49.0, 2.3),
      (55.0, 1.6),
      (86.0, 1.8),
      (92.0, 2.3),
      (98.0, 1.8),
      (150.0, 1.7),
      (156.0, 2.2),
      (162.0, 1.7),
    ]) {
      pen
        ..line([(x, 74), (x, 71)], ink: .6, width: .8)
        ..circle(x, 71.5 - r, r, glass: .4, ink: .5, width: .7);
    }
    pen.box(120, 69, 18, 4, glass: .5, ink: .6);
    for (final (tip, lift) in [
      (-26.0, 14.0),
      (26.0, 15.0),
      (-19.0, 26.0),
      (19.0, 27.0),
      (-8.0, 32.0),
      (8.0, 33.0),
    ]) {
      const x = 132.0;
      pen.path(
        Path()
          ..moveTo(x - 4, 198)
          ..quadraticBezierTo(x + tip * .8 - 5, 194, x + tip - 3, 198 - lift)
          ..quadraticBezierTo(x + tip, 196 - lift, x + tip + 3, 198 - lift)
          ..quadraticBezierTo(x + tip * .8 + 5, 194, x + 4, 198)
          ..close(),
        glass: .8,
        ink: .8,
      );
    }
  }

  static void _empireState(_Pen pen) {
    for (final (x, y, w) in [
      (18.0, 160.0, 17.0),
      (35.0, 138.0, 18.0),
      (54.0, 168.0, 18.0),
      (152.0, 150.0, 17.0),
      (169.0, 170.0, 14.0),
      (183.0, 142.0, 18.0),
    ]) {
      pen
        ..box(x, y, w, _ground - y, glass: .2, ink: .3)
        ..rows(x, x + w, y + 6, 198, 6, ink: .13);
    }
    const x = 106.0;
    const steps = [
      (199.0, 178.0, 35.0),
      (178.0, 152.0, 28.0),
      (152.0, 86.0, 21.0),
      (86.0, 74.0, 17.0),
      (74.0, 63.0, 13.0),
      (63.0, 54.0, 9.0),
    ];
    for (final (bottom, top, half) in steps) {
      final depth = half * .4;
      pen
        ..shape(
          [
            (x + half, bottom),
            (x + half, top),
            (x + half + depth, top + depth * .35),
            (x + half + depth, bottom),
          ],
          glass: .95,
          ink: .8,
        )
        ..box(x - half, top, half * 2, bottom - top, glass: .5);
      for (var i = -3; i <= 3; i++) {
        pen.line(
          [(x + i * half / 4, top + 2), (x + i * half / 4, bottom)],
          ink: i.abs() == 2 ? .6 : .3,
          width: .8,
        );
      }
    }
    pen
      ..line([(x + 25, 100), (x + 25, 150)], ink: .3, width: .8)
      ..box(x - 5, 36, 10, 18, glass: .8)
      ..line([(x - 1.8, 38), (x - 1.8, 54)], ink: .5, width: .8)
      ..line([(x + 1.8, 38), (x + 1.8, 54)], ink: .5, width: .8)
      ..path(
        Path()
          ..moveTo(x - 5, 36)
          ..quadraticBezierTo(x - 4, 28, x, 27)
          ..quadraticBezierTo(x + 4, 28, x + 5, 36)
          ..close(),
        glass: .9,
      )
      ..line([(x, 27), (x, 4)], width: 1.4)
      ..line([(x - 2, 19), (x + 2, 19)], ink: .8);
  }

  static void _elizabethTower(_Pen pen) {
    const x = 92.0;
    pen.box(x + 14, 167, 94, 32, glass: .32, ink: .4);
    for (var i = 0; i < 6; i++) {
      final at = x + 27.0 + i * 16;
      pen.shape(
        [(at - 2, 199), (at - 2, 163), (at, 152), (at + 2, 163), (at + 2, 199)],
        glass: .6,
        ink: .55,
      );
      if (i == 5) break;
      for (final window in [5.4, 10.6]) {
        pen
          ..arch(at + window, 197, 1.7, 12, ink: .3)
          ..arch(at + window, 181, 1.7, 10, ink: .3);
      }
    }
    for (final at in [14.0, 38.0, 62.0]) {
      pen.curve((at - 11, 199), (at, 183), (at + 11, 199), ink: .4);
    }
    pen
      ..line([(2, 188), (77, 188)], ink: .42)
      ..line([(2, 185.6), (77, 185.6)], ink: .3)
      ..box(x - 15, 78, 30, 121, glass: .55);
    for (final at in [-11.0, -5.5, 0.0, 5.5, 11.0]) {
      pen.line([(x + at, 80), (x + at, 199)], ink: at.abs() > 9 ? .7 : .38);
    }
    for (final y in [84.0, 107.0, 130.0, 153.0, 176.0]) {
      pen
        ..line([(x - 15, y), (x + 15, y)], ink: .7)
        ..line([(x - 15, y + 3), (x + 15, y + 3)], ink: .35);
    }
    pen
      ..shape([
        (x - 15, 82),
        (x - 18, 77),
        (x - 18, 44),
        (x + 18, 44),
        (x + 18, 77),
        (x + 15, 82),
      ], glass: .8)
      ..circle(x, 61, 14, glass: .15, width: 1.5)
      ..circle(x, 61, 11, glass: .15, ink: .5, width: .7);
    for (var i = 0; i < 12; i++) {
      final (cos, sin) = (math.cos(i * math.pi / 6), math.sin(i * math.pi / 6));
      pen.line([
        (x + cos * 11, 61 + sin * 11),
        (x + cos * 13.4, 61 + sin * 13.4),
      ], ink: .8);
    }
    pen
      ..line([(x, 61), (x, 51)], width: 1.4)
      ..line([(x, 61), (x + 6, 65)], width: 1.6)
      ..box(x - 16, 35, 32, 9, glass: .6);
    for (var i = -3; i <= 3; i++) {
      pen.arch(x + i * 4.2, 43.5, 1.5, 6.5, ink: .55);
    }
    for (final side in [-1, 1]) {
      pen.line([(x + 17 * side, 44), (x + 17 * side, 30)], ink: .9);
    }
    pen
      ..shape([(x - 15, 35), (x - 8, 23), (x + 8, 23), (x + 15, 35)], glass: .9)
      ..box(x - 7, 18, 14, 5, glass: .5, ink: .8)
      ..shape([(x - 7.5, 18), (x, 3), (x + 7.5, 18)], glass: .9)
      ..line([(x, 6), (x, 0)]);
  }

  static void _brandenburgGate(_Pen pen) {
    const tower = 166.0;
    pen
      ..shape(
        [
          (tower - 6, 199),
          (tower - 2.6, 70),
          (tower + 2.6, 70),
          (tower + 6, 199),
        ],
        glass: .3,
        ink: .6,
      )
      ..circle(tower, 60, 12, glass: .5, ink: .75)
      ..curve((tower - 12, 60), (tower, 65), (tower + 12, 60), ink: .55)
      ..curve((tower - 10.5, 54), (tower, 58), (tower + 10.5, 54), ink: .35)
      ..curve((tower - 10.5, 66), (tower, 71), (tower + 10.5, 66), ink: .35)
      ..box(tower - 2.4, 36, 4.8, 12, glass: .4, ink: .6)
      ..line([(tower, 36), (tower, 5)], ink: .8, width: 1.3);
    const x = 96.0;
    pen
      ..box(x - 80, 196, 160, 3, glass: .5, ink: .8)
      ..box(x - 72, 141, 144, 9, glass: .75)
      ..line([(x - 72, 145), (x + 72, 145)], ink: .5)
      ..box(x - 76, 137, 152, 4, glass: .6)
      ..box(x - 58, 124, 116, 13, glass: .75)
      ..box(x - 61, 121, 122, 3.4, glass: .5)
      ..box(x - 21, 113, 42, 8, glass: .7);
    for (var i = -12; i <= 12; i++) {
      pen.line([(x + i * 5.6, 146), (x + i * 5.6, 149)], ink: .55, width: .8);
    }
    for (final (at, w) in [(-41.0, 28.0), (0.0, 34.0), (41.0, 28.0)]) {
      pen.box(x + at - w / 2, 127, w, 7, glass: .4, ink: .5);
    }
    for (final at in [-65.0, -40.0, -14.0, 14.0, 40.0, 65.0]) {
      pen
        ..shape([
          (x + at - 4.4, 154),
          (x + at + 4.4, 154),
          (x + at + 5.6, 193),
          (x + at - 5.6, 193),
        ], glass: .85)
        ..box(x + at - 6.4, 150, 12.8, 4, glass: .6, ink: .9)
        ..box(x + at - 7, 193, 14, 3.4, glass: .6, ink: .9);
      for (final flute in [-1.6, 1.6]) {
        pen.line([(x + at + flute, 155), (x + at + flute, 192)], ink: .4);
      }
    }
    for (final (at, side) in [
      (-13.0, -1.0),
      (-5.5, -1.0),
      (5.5, 1.0),
      (13.0, 1.0),
    ]) {
      final base = x + at;
      pen.path(
        Path()
          ..moveTo(base - side * 2.4, 113)
          ..quadraticBezierTo(base - side * 3.4, 105, base - side * .6, 101)
          ..lineTo(base + side * .8, 97)
          ..lineTo(base + side * 4.4, 100.4)
          ..lineTo(base + side * 3.4, 102)
          ..lineTo(base + side * 1.8, 101.6)
          ..quadraticBezierTo(base + side * 3, 106, base + side * 2, 113),
        glass: .8,
        ink: .85,
        width: .75,
      );
    }
    pen
      ..shape([
        (x - 3.4, 104),
        (x - 2, 91),
        (x + 2, 91),
        (x + 3.4, 104),
      ], glass: 1)
      ..circle(x, 88, 2.2, glass: 1)
      ..curve((x - 2, 93), (x - 9, 85), (x - 8, 97), ink: .8)
      ..line([(x + 5, 104), (x + 5, 78)])
      ..circle(x + 5, 79, 2.4, glass: .6, ink: .9);
  }

  static void _taipei101(_Pen pen) {
    pen
      ..curve((2, 199), (22, 182), (36, 180), ink: .36)
      ..curve((36, 180), (54, 164), (68, 166), ink: .36)
      ..curve((68, 166), (80, 168), (94, 184), ink: .36)
      ..curve((122, 188), (146, 170), (164, 176), ink: .36)
      ..curve((164, 176), (188, 182), (218, 199), ink: .36)
      ..box(54, 180, 20, 19, glass: .2, ink: .34)
      ..box(148, 174, 18, 25, glass: .2, ink: .34)
      ..rows(54, 74, 185, 198, 5, ink: .16)
      ..rows(148, 166, 179, 198, 5, ink: .16);
    const x = 108.0;
    pen
      ..shape([(x - 27, 199), (x - 17, 151), (x + 17, 151), (x + 27, 199)])
      ..line([(x - 16, 199), (x - 10, 151)], ink: .5)
      ..line([(x + 16, 199), (x + 10, 151)], ink: .5);
    for (var y = 158.0; y < 198; y += 6.5) {
      final w = 17 + (y - 151) / 48 * 10;
      pen.line([(x - w, y), (x + w, y)], ink: .3);
    }
    pen.circle(x, 158, 4.6, glass: .9);
    for (var i = 0; i < 8; i++) {
      final bottom = 151.0 - i * 11;
      final top = bottom - 11;
      pen
        ..shape([
          (x - 12.4, bottom),
          (x - 17.4, top),
          (x + 17.4, top),
          (x + 12.4, bottom),
        ], glass: .55)
        ..shape(
          [(x + 7, bottom), (x + 10, top), (x + 17.4, top), (x + 12.4, bottom)],
          glass: .95,
          ink: .6,
        )
        ..line([(x - 7, bottom), (x - 10, top)], ink: .6)
        ..line([(x - 15, top + 4.6), (x + 15, top + 4.6)], ink: .32)
        ..line([(x - 13.8, top + 7.8), (x + 13.8, top + 7.8)], ink: .32)
        ..circle(x, top + 1.6, 1.7, glass: 1, ink: .8);
    }
    pen
      ..shape([(x - 10, 63), (x - 12, 53), (x + 12, 53), (x + 10, 63)])
      ..line([(x - 11, 58), (x + 11, 58)], ink: .4)
      ..box(x - 8, 46, 16, 7, glass: .8)
      ..box(x - 5.4, 39, 10.8, 7, glass: .8)
      ..shape([(x - 3, 39), (x - 1.8, 29), (x + 1.8, 29), (x + 3, 39)])
      ..line([(x, 29), (x, 4)], width: 1.5)
      ..line([(x - 1.8, 22), (x + 1.8, 22)], ink: .8);
  }

  static void _seoulTower(_Pen pen) {
    const x = 158.0;
    pen
      ..path(
        Path()
          ..moveTo(70, 199)
          ..quadraticBezierTo(112, 172, 132, 150)
          ..quadraticBezierTo(158, 128, 184, 150)
          ..quadraticBezierTo(198, 166, 218, 199),
        glass: .16,
        ink: .45,
      )
      ..shape([
        (x - 5.4, 140),
        (x - 3.8, 78),
        (x + 3.8, 78),
        (x + 5.4, 140),
      ], glass: .7)
      ..line([(x - 1.4, 80), (x - 1.4, 140)], ink: .45)
      ..line([(x + 1.6, 80), (x + 1.6, 140)], ink: .45)
      ..shape([
        (x - 6, 78),
        (x - 13, 72),
        (x - 13, 66),
        (x + 13, 66),
        (x + 13, 72),
        (x + 6, 78),
      ], glass: .9)
      ..line([(x - 13, 69), (x + 13, 69)], ink: .6)
      ..box(x - 14.5, 61, 29, 5, glass: .7)
      ..box(x - 11, 55, 22, 6, glass: .9)
      ..box(x - 6, 50, 12, 5, glass: .7)
      ..box(x - 2.6, 32, 5.2, 18, glass: .6)
      ..line([(x - 2.6, 44), (x + 2.6, 38)], ink: .5, width: .8)
      ..line([(x, 32), (x, 5)], width: 1.4)
      ..line([(x - 2.4, 24), (x + 2.4, 24)], ink: .8)
      ..line([(x - 2, 16), (x + 2, 16)], ink: .8);
    const gate = 74.0;
    pen.box(gate - 60, 178, 120, 21, glass: .6);
    for (final (at, w) in [(-32.0, 7.0), (0.0, 9.0), (32.0, 7.0)]) {
      pen.arch(gate + at, 199, w, w + 7);
    }
    pen
      ..line([(gate - 60, 182), (gate + 60, 182)], ink: .5)
      ..box(gate - 44, 162, 88, 16, glass: .35, ink: .8);
    for (var i = -3; i <= 3; i++) {
      pen.line([(gate + i * 12.4, 163), (gate + i * 12.4, 178)], ink: .7);
    }
    pen
      ..line([(gate - 44, 174), (gate + 44, 174)], ink: .4)
      ..roof(gate, 163, 58, 42, 15)
      ..box(gate - 35, 139, 70, 9, glass: .35, ink: .8);
    for (var i = -3; i <= 3; i++) {
      pen.line([(gate + i * 9.8, 139), (gate + i * 9.8, 148)], ink: .7);
    }
    pen.roof(gate, 140, 50, 30, 21);
  }
}

/// Lays down edges and glass. What is nearer is drawn later and clears what
/// stands behind it.
class _Pen {
  _Pen(this._canvas);
  final Canvas _canvas;

  void path(
    Path path, {
    double glass = .6,
    double ink = 1,
    double width = .95,
  }) {
    _canvas.drawPath(
      path,
      Paint()..color = Color.from(alpha: 1, red: 0, green: glass, blue: 0),
    );
    _stroke(path, ink, width);
  }

  void _stroke(Path path, double ink, double width) => _canvas.drawPath(
    path,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..blendMode = BlendMode.plus
      ..color = Color.from(alpha: 1, red: ink, green: 0, blue: 0),
  );

  void shape(
    List<(double, double)> points, {
    double glass = .6,
    double ink = 1,
  }) => path(_through(points)..close(), glass: glass, ink: ink);

  void line(List<(double, double)> points, {double ink = 1, double? width}) =>
      _stroke(_through(points), ink, width ?? (ink < .5 ? .65 : .9));

  void curve(
    (double, double) from,
    (double, double) bend,
    (double, double) to, {
    double ink = 1,
  }) => _stroke(
    Path()
      ..moveTo(from.$1, from.$2)
      ..quadraticBezierTo(bend.$1, bend.$2, to.$1, to.$2),
    ink,
    .8,
  );

  void box(
    double x,
    double y,
    double w,
    double h, {
    double glass = .6,
    double ink = 1,
  }) =>
      path(Path()..addRect(Rect.fromLTWH(x, y, w, h)), glass: glass, ink: ink);

  void circle(
    double x,
    double y,
    double r, {
    double glass = .6,
    double ink = 1,
    double width = .9,
  }) => path(
    Path()..addOval(Rect.fromCircle(center: Offset(x, y), radius: r)),
    glass: glass,
    ink: ink,
    width: width,
  );

  void rows(
    double left,
    double right,
    double top,
    double bottom,
    double gap, {
    double ink = .2,
  }) {
    for (var y = top; y < bottom; y += gap) {
      line([(left, y), (right, y)], ink: ink);
    }
  }

  void arch(double x, double base, double half, double h, {double ink = .9}) =>
      path(
        Path()
          ..moveTo(x - half, base)
          ..lineTo(x - half, base - h + half)
          ..arcToPoint(
            Offset(x + half, base - h + half),
            radius: Radius.circular(half),
          )
          ..lineTo(x + half, base),
        glass: .1,
        ink: ink,
        width: .9,
      );

  void sail(double x, double top, double w, double base) {
    path(
      Path()
        ..moveTo(x - 3, top)
        ..lineTo(x + w * .5, top + 2)
        ..quadraticBezierTo(x + w * 1.1, (top + base) / 2, x + w * .8, base)
        ..lineTo(x - 5, base)
        ..close(),
      glass: .7,
      ink: .85,
    );
    for (var i = 1; i < 4; i++) {
      final y = top + (base - top) * i / 4;
      line([(x - 4, y), (x + w * .8, y + 1)], ink: .5);
    }
  }

  /// A hipped tile roof whose eaves sweep up to their corners.
  void roof(double x, double eave, double half, double ridge, double h) {
    final top = eave - h;
    path(
      Path()
        ..moveTo(x - half, eave - 4)
        ..quadraticBezierTo(x - ridge - 4, eave - 5, x - ridge, top)
        ..quadraticBezierTo(x, top + 3, x + ridge, top)
        ..quadraticBezierTo(x + ridge + 4, eave - 5, x + half, eave - 4)
        ..quadraticBezierTo(x + half * .6, eave + 1, x, eave + 1)
        ..quadraticBezierTo(x - half * .6, eave + 1, x - half, eave - 4)
        ..close(),
      glass: .95,
    );
    for (var i = -6; i <= 6; i++) {
      final t = i / 7;
      line([(x + ridge * t, top + 3), (x + half * t, eave - 1)], ink: .38);
    }
    line([(x - ridge - 2, top - 1.6), (x - ridge, top)], width: 1.6);
    line([(x + ridge + 2, top - 1.6), (x + ridge, top)], width: 1.6);
  }

  static Path _through(List<(double, double)> points) =>
      Path()..addPolygon([for (final (x, y) in points) Offset(x, y)], false);
}
