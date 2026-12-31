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
    this.accent,
    this.violet,
    this.mint,
    this.warning,
    this.failure,
    this.action,
    this.onAction, {
    this.increased = false,
  });

  static const dark = TidalColors._(
    true,
    Color(0xff07080a),
    Color(0xff131518),
    Color(0xff17191d),
    Color(0xfff3f5f6),
    Color(0xffa5abb2),
    Color(0xffa9dbe8),
    Color(0xffc5bdf0),
    Color(0xff9be3c6),
    Color(0xfff3c184),
    Color(0xffff959b),
    Color(0xfff3f5f6),
    Color(0xff0d0f11),
  );
  static const light = TidalColors._(
    false,
    Color(0xfff5f6f7),
    Color(0xffffffff),
    Color(0xfffbfcfc),
    Color(0xff14171a),
    Color(0xff525a62),
    Color(0xff17596a),
    Color(0xff5e459c),
    Color(0xff0b614d),
    Color(0xff7d450d),
    Color(0xffa8283b),
    Color(0xff14171a),
    Color(0xffffffff),
  );
  static const _darkIncreased = TidalColors._(
    true,
    Color(0xff000000),
    Color(0xff141619),
    Color(0xff101215),
    Color(0xffffffff),
    Color(0xffd6dade),
    Color(0xffc9f2fc),
    Color(0xffddd5ff),
    Color(0xffb2f5dc),
    Color(0xffffd9a8),
    Color(0xffffbcc1),
    Color(0xffffffff),
    Color(0xff000000),
    increased: true,
  );
  static const _lightIncreased = TidalColors._(
    false,
    Color(0xffffffff),
    Color(0xffffffff),
    Color(0xffffffff),
    Color(0xff000000),
    Color(0xff2f353b),
    Color(0xff0a3f4d),
    Color(0xff442d80),
    Color(0xff04463a),
    Color(0xff5e3104),
    Color(0xff7d1526),
    Color(0xff000000),
    Color(0xffffffff),
    increased: true,
  );

  final bool isDark, increased;
  final Color canvas,
      card,
      drawer,
      ink,
      muted,
      accent,
      violet,
      mint,
      warning,
      failure,
      action,
      onAction;
  Color get fill => muted.withValues(alpha: isDark ? .13 : .1);
  Color get active => accent.withValues(alpha: .16);
  Color get line => muted.withValues(alpha: increased ? .55 : .2);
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
      panel = Duration(milliseconds: 340);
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
