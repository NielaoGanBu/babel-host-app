import 'dart:math' as math;

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/widgets.dart';

import 'ui/tokens.dart';

/// Asked by platform too: a tablet is as wide as a window and keeps its layout.
abstract final class TidalDesk {
  static const _frame = 1160.0, _margin = 28.0;

  static bool get platform => switch (defaultTargetPlatform) {
    TargetPlatform.windows ||
    TargetPlatform.macOS ||
    TargetPlatform.linux => true,
    _ => false,
  };

  static bool of(BuildContext context) =>
      platform && MediaQuery.sizeOf(context).width >= TidalSpace.desktop;

  static double inset(BuildContext context) =>
      math.max(_margin, (MediaQuery.sizeOf(context).width - _frame) / 2);
}
