import 'dart:math' as math;

import 'package:flutter/widgets.dart';

class TidalColors {
  const TidalColors._(
    this.isDark,
    this.canvas,
    this.card,
    this.drawer,
    this.ink,
    this.muted,
    this.blue,
    this.violet,
    this.mint,
    this.warning,
    this.failure, {
    this.increased = false,
  });

  static const dark = TidalColors._(
    true,
    Color(0xff0a101e),
    Color(0xff162135),
    Color(0xff101a2b),
    Color(0xfff4f8ff),
    Color(0xffa3b2cc),
    Color(0xff85c6ff),
    Color(0xffbea1ff),
    Color(0xff5ee3c1),
    Color(0xffffb087),
    Color(0xffff8297),
  );
  static const light = TidalColors._(
    false,
    Color(0xffedf3fc),
    Color(0xfffcfdff),
    Color(0xfff4f8ff),
    Color(0xff13243c),
    Color(0xff425a78),
    Color(0xff1559c6),
    Color(0xff6640bb),
    Color(0xff006652),
    Color(0xff954010),
    Color(0xffad2046),
  );
  static const _darkIncreased = TidalColors._(
    true,
    Color(0xff000000),
    Color(0xff141d2e),
    Color(0xff0d1524),
    Color(0xffffffff),
    Color(0xffd0dbee),
    Color(0xffa9d7ff),
    Color(0xffd6c3ff),
    Color(0xff8bf0d6),
    Color(0xffffcbb0),
    Color(0xffffb0bd),
    increased: true,
  );
  static const _lightIncreased = TidalColors._(
    false,
    Color(0xffe6edf8),
    Color(0xffffffff),
    Color(0xffffffff),
    Color(0xff000a1a),
    Color(0xff2b3f5a),
    Color(0xff0a3f97),
    Color(0xff4c2a99),
    Color(0xff004c3d),
    Color(0xff6f2c06),
    Color(0xff860f30),
    increased: true,
  );

  final bool isDark, increased;
  final Color canvas,
      card,
      drawer,
      ink,
      muted,
      blue,
      violet,
      mint,
      warning,
      failure;
  Color get fill => muted.withValues(alpha: isDark ? .11 : .08);
  Color get active => blue.withValues(alpha: .16);
  Color get line => muted.withValues(alpha: increased ? .55 : .18);
  TidalColors get contrast => isDark ? _darkIncreased : _lightIncreased;
}

abstract final class TidalSpace {
  static const small = 6.0, gap = 12.0, inset = 18.0, panel = 24.0;
  static const target = 44.0;
  static const desktop = 760.0;
}

abstract final class TidalRadius {
  static const chip = 12.0,
      control = 17.0,
      card = 23.0,
      sheet = 28.0,
      pill = 1000.0;
  static RoundedSuperellipseBorder shape(
    double radius, {
    BorderSide side = BorderSide.none,
  }) => RoundedSuperellipseBorder(
    borderRadius: BorderRadius.circular(radius),
    side: side,
  );
}

abstract final class TidalMotion {
  static const press = Duration(milliseconds: 160),
      release = Duration(milliseconds: 240),
      panel = Duration(milliseconds: 340),
      spin = Duration(milliseconds: 2700),
      drift = Duration(seconds: 13);
  static const settle = _Settle();
  static Duration of(BuildContext context, Duration value) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : value;
}

/// A critically damped spring normalized to a unit duration.
class _Settle extends Curve {
  const _Settle();
  static const _rate = 9.0;
  static double _at(double t) => 1 - (1 + _rate * t) * math.exp(-_rate * t);
  static final _end = _at(1);
  @override
  double transformInternal(double t) => _at(t) / _end;
}

class TidalTheme extends InheritedWidget {
  const TidalTheme({super.key, required this.colors, required super.child});
  final TidalColors colors;
  @override
  bool updateShouldNotify(TidalTheme oldWidget) => colors != oldWidget.colors;
}

extension TidalContext on BuildContext {
  TidalColors get tidal {
    final colors =
        dependOnInheritedWidgetOfExactType<TidalTheme>()?.colors ??
        (MediaQuery.platformBrightnessOf(this) == Brightness.dark
            ? TidalColors.dark
            : TidalColors.light);
    return MediaQuery.highContrastOf(this) ? colors.contrast : colors;
  }
}
