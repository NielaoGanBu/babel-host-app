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
    fontSize: 13,
    height: 1.35,
    fontWeight: FontWeight.w500,
  );
  static const caption = TextStyle(
    inherit: false,
    decoration: TextDecoration.none,
    fontFamily: 'Segoe UI',
    fontFamilyFallback: _fallback,
    fontSize: 14,
    height: 1.4,
  );
  static const captionStrong = TextStyle(
    inherit: false,
    decoration: TextDecoration.none,
    fontFamily: 'Segoe UI',
    fontFamilyFallback: _fallback,
    fontSize: 14,
    height: 1.4,
    fontWeight: FontWeight.w600,
  );
  static const body = TextStyle(
    inherit: false,
    decoration: TextDecoration.none,
    fontFamily: 'Segoe UI',
    fontFamilyFallback: _fallback,
    fontSize: 16,
    height: 1.4,
  );
  static const strong = TextStyle(
    inherit: false,
    decoration: TextDecoration.none,
    fontFamily: 'Segoe UI',
    fontFamilyFallback: _fallback,
    fontSize: 17,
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
  static final _tab = label.copyWith(fontSize: 12);
  static final _tabChosen = _tab.copyWith(fontWeight: FontWeight.w600);
  static TextStyle tab(bool chosen) => chosen ? _tabChosen : _tab;
  static final bodyStrong = body.copyWith(fontWeight: FontWeight.w600);
  static final reading = body.copyWith(height: 1.65);

  /// How the connection stands, the one large line of the home page.
  static final state = page.copyWith(
    fontSize: 36,
    height: 1.25,
    fontWeight: FontWeight.w500,
    letterSpacing: .4,
  );
  static final address = digits.copyWith(fontSize: 20, letterSpacing: -.2);
  static TextStyle speed(bool wide) =>
      digits.copyWith(fontSize: wide ? 28 : 23, letterSpacing: -.7);
  static final clock = digits.copyWith(
    fontSize: 16,
    height: 1.4,
    fontWeight: FontWeight.w400,
  );
  static final rate = digits.copyWith(fontSize: 22, letterSpacing: -.2);
}

abstract final class TidalFlagType {
  static TextStyle at(double size) => TextStyle(
    inherit: false,
    fontFamily: 'Twemoji',
    fontSize: size,
    height: 1200 / 1024,
  );
}
