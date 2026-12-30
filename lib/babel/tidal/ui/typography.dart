import 'package:flutter/widgets.dart';

abstract final class TidalType {
  static const _fallback = [
    'Microsoft YaHei UI',
    'Microsoft YaHei',
    'Noto Sans CJK SC',
  ];
  static const label = TextStyle(
    inherit: false,
    decoration: TextDecoration.none,
    fontFamily: 'Segoe UI',
    fontFamilyFallback: _fallback,
    fontSize: 12,
    height: 1.35,
    fontWeight: FontWeight.w500,
  );
  static const caption = TextStyle(
    inherit: false,
    decoration: TextDecoration.none,
    fontFamily: 'Segoe UI',
    fontFamilyFallback: _fallback,
    fontSize: 13,
    height: 1.4,
  );
  static const tab = TextStyle(
    inherit: false,
    decoration: TextDecoration.none,
    fontFamily: 'Segoe UI',
    fontFamilyFallback: _fallback,
    fontSize: 12,
    height: 1.35,
    fontWeight: FontWeight.w600,
  );
  static const captionStrong = TextStyle(
    inherit: false,
    decoration: TextDecoration.none,
    fontFamily: 'Segoe UI',
    fontFamilyFallback: _fallback,
    fontSize: 13,
    height: 1.4,
    fontWeight: FontWeight.w600,
  );
  static const body = TextStyle(
    inherit: false,
    decoration: TextDecoration.none,
    fontFamily: 'Segoe UI',
    fontFamilyFallback: _fallback,
    fontSize: 15,
    height: 1.4,
  );
  static const strong = TextStyle(
    inherit: false,
    decoration: TextDecoration.none,
    fontFamily: 'Segoe UI',
    fontFamilyFallback: _fallback,
    fontSize: 16,
    height: 1.35,
    fontWeight: FontWeight.w600,
  );
  static const title = TextStyle(
    inherit: false,
    decoration: TextDecoration.none,
    fontFamily: 'Segoe UI',
    fontFamilyFallback: _fallback,
    fontSize: 21,
    height: 1.25,
    fontWeight: FontWeight.w600,
    letterSpacing: -.35,
  );
  static const page = TextStyle(
    inherit: false,
    decoration: TextDecoration.none,
    fontFamily: 'Segoe UI',
    fontFamilyFallback: _fallback,
    fontSize: 28,
    height: 1.2,
    fontWeight: FontWeight.w700,
    letterSpacing: -.4,
  );
  static const brand = TextStyle(
    inherit: false,
    decoration: TextDecoration.none,
    fontFamily: 'Segoe UI',
    fontFamilyFallback: _fallback,
    fontSize: 30,
    height: 1.2,
    fontWeight: FontWeight.w600,
    letterSpacing: -.6,
  );
  static const digits = TextStyle(
    inherit: false,
    decoration: TextDecoration.none,
    fontFamily: 'Segoe UI',
    fontFamilyFallback: _fallback,
    fontSize: 14,
    height: 1.25,
    fontFeatures: [FontFeature.tabularFigures()],
    fontWeight: FontWeight.w600,
  );
  static TextStyle status(bool wide) =>
      title.copyWith(fontSize: wide ? 27 : 22);
  static TextStyle ip(bool wide) =>
      digits.copyWith(fontSize: wide ? 27 : 21, letterSpacing: -.45);
  static TextStyle speed(bool wide) =>
      digits.copyWith(fontSize: wide ? 28 : 23, letterSpacing: -.7);
}
