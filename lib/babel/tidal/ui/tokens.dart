import 'package:flutter/widgets.dart';

class TidalColors {
  const TidalColors._(
    this.isDark,
    this.canvas,
    this.top,
    this.base,
    this.drawer,
    this.ink,
    this.muted,
    this.blue,
    this.violet,
    this.mint,
    this.warning,
    this.failure,
  );

  static const dark = TidalColors._(
    true,
    Color(0xff0a101e),
    Color(0xde1b273c),
    Color(0xd9121c2f),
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
    Color(0xeeffffff),
    Color(0xbff9fbff),
    Color(0xfff4f8ff),
    Color(0xff13243c),
    Color(0xff49617f),
    Color(0xff1559c6),
    Color(0xff7653cd),
    Color(0xff007961),
    Color(0xffac4f1c),
    Color(0xffc72f54),
  );

  final bool isDark;
  final Color canvas,
      top,
      base,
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
  Color get line => muted.withValues(alpha: .18);
  LinearGradient get glass => LinearGradient(
    begin: const Alignment(-.82, -.574),
    end: const Alignment(.82, .574),
    colors: [top, base],
  );
}

abstract final class TidalSpace {
  static const small = 6.0, gap = 12.0, inset = 18.0, panel = 24.0;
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
      panel = Duration(milliseconds: 300),
      spin = Duration(milliseconds: 2700),
      drift = Duration(seconds: 13);
  static Duration of(BuildContext context, Duration value) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : value;
}

class TidalTheme extends InheritedWidget {
  const TidalTheme({super.key, required this.colors, required super.child});
  final TidalColors colors;
  @override
  bool updateShouldNotify(TidalTheme oldWidget) => colors != oldWidget.colors;
}

extension TidalContext on BuildContext {
  TidalColors get tidal =>
      dependOnInheritedWidgetOfExactType<TidalTheme>()?.colors ??
      (MediaQuery.platformBrightnessOf(this) == Brightness.dark
          ? TidalColors.dark
          : TidalColors.light);
}
