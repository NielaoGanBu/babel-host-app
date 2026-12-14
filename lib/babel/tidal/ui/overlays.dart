import 'dart:async';

import 'package:flutter/widgets.dart';

import 'icons.dart';
import 'primitives.dart';
import 'tokens.dart';
import 'typography.dart';

abstract final class TidalSheet {
  static Future<T?> show<T>(
    BuildContext context, {
    required String title,
    required String closeLabel,
    required WidgetBuilder builder,
    bool scrollable = true,
  }) {
    final c = context.tidal;
    final wide = MediaQuery.sizeOf(context).width >= TidalSpace.desktop;
    final duration = TidalMotion.of(context, TidalMotion.panel);
    return showGeneralDialog<T>(
      context: context,
      useRootNavigator: false,
      barrierDismissible: true,
      barrierLabel: closeLabel,
      barrierColor: const Color(0x70030712),
      transitionDuration: duration,
      transitionBuilder: (_, animation, _, child) => SlideTransition(
        position: animation.drive(
          Tween(
            begin: wide ? const Offset(1, 0) : const Offset(0, 1),
            end: Offset.zero,
          ).chain(CurveTween(curve: Curves.easeOutCubic)),
        ),
        child: child,
      ),
      pageBuilder: (context, _, _) => TidalTheme(
        colors: c,
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Align(
            alignment: wide ? Alignment.centerRight : Alignment.bottomCenter,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: wide ? 436 : double.infinity,
                maxHeight: MediaQuery.sizeOf(context).height * (wide ? 1 : .87),
              ),
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  color: c.drawer,
                  shape: RoundedSuperellipseBorder(
                    borderRadius: wide
                        ? const BorderRadius.horizontal(
                            left: Radius.circular(TidalRadius.sheet),
                          )
                        : const BorderRadius.vertical(
                            top: Radius.circular(TidalRadius.sheet),
                          ),
                  ),
                ),
                child: SafeArea(
                  top: wide,
                  minimum: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                  child: Column(
                    mainAxisSize: wide ? MainAxisSize.max : MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 12,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              style: TidalType.title.copyWith(color: c.ink),
                            ),
                          ),
                          TidalIconButton(
                            glyph: TidalGlyph.close,
                            tooltip: closeLabel,
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                        ],
                      ),
                      Flexible(
                        child: scrollable
                            ? SingleChildScrollView(
                                child: Builder(builder: builder),
                              )
                            : Builder(builder: builder),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

abstract final class TidalDialog {
  static Future<bool> confirm(
    BuildContext context, {
    required String title,
    required String message,
    required String confirmLabel,
    String? cancelLabel,
  }) async {
    return await choice(
          context,
          title: title,
          message: message,
          confirmLabel: confirmLabel,
          cancelLabel: cancelLabel,
        ) ??
        false;
  }

  static Future<bool?> choice(
    BuildContext context, {
    required String title,
    required String message,
    required String confirmLabel,
    String? cancelLabel,
  }) {
    final c = context.tidal;
    return showGeneralDialog<bool>(
      context: context,
      useRootNavigator: false,
      transitionDuration: TidalMotion.of(context, TidalMotion.press),
      barrierColor: const Color(0x66030712),
      pageBuilder: (context, _, _) => TidalTheme(
        colors: c,
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    color: c.drawer,
                    shape: TidalRadius.shape(TidalRadius.sheet),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(22),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 16,
                      children: [
                        Text(
                          title,
                          style: TidalType.title.copyWith(color: c.ink),
                        ),
                        Text(
                          message,
                          style: TidalType.body.copyWith(color: c.muted),
                        ),
                        TidalButton(
                          label: confirmLabel,
                          onPressed: () => Navigator.of(context).pop(true),
                        ),
                        if (cancelLabel != null)
                          TidalChip(
                            label: cancelLabel,
                            onPressed: () => Navigator.of(context).pop(false),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class TidalBanner extends StatelessWidget {
  const TidalBanner({
    super.key,
    required this.message,
    this.action,
    this.color,
    this.label,
  });
  final String message;
  final String? label;
  final Widget? action;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final c = context.tidal;
    final tone = color ?? c.blue;
    return Semantics(
      container: true,
      liveRegion: true,
      label: label,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          shape: TidalRadius.shape(TidalRadius.control),
          color: Color.alphaBlend(tone.withValues(alpha: .11), c.drawer),
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: 14,
            vertical: action == null ? 10 : 3,
          ),
          child: Row(
            spacing: 9,
            children: [
              TidalIcon(TidalGlyph.info, size: 17, color: tone),
              Expanded(
                child: Text(
                  message,
                  style: TidalType.caption.copyWith(color: c.ink),
                ),
              ),
              ?action,
            ],
          ),
        ),
      ),
    );
  }
}

abstract final class TidalToast {
  static VoidCallback show(
    BuildContext context, {
    required String message,
    required String action,
    required VoidCallback onAction,
  }) {
    final c = context.tidal;
    late final OverlayEntry entry;
    Timer? timer;
    void remove() {
      if (timer == null) return;
      timer!.cancel();
      timer = null;
      entry.remove();
      entry.dispose();
    }

    entry = OverlayEntry(
      builder: (context) => Positioned(
        bottom: 84 + MediaQuery.paddingOf(context).bottom,
        left: 16,
        right: 16,
        child: TidalTheme(
          colors: c,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: TidalBanner(
                message: message,
                color: c.warning,
                action: TidalChip(
                  label: action,
                  selected: true,
                  onPressed: () {
                    remove();
                    onAction();
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
    Overlay.of(context).insert(entry);
    timer = Timer(const Duration(seconds: 5), remove);
    return remove;
  }
}
