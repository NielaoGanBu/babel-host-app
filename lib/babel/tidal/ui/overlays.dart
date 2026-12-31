import 'dart:async';
import 'dart:math' as math;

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
    final still = MediaQuery.disableAnimationsOf(context);
    return showGeneralDialog<T>(
      context: context,
      useRootNavigator: false,
      barrierDismissible: true,
      barrierLabel: closeLabel,
      barrierColor: Color(c.isDark ? 0x99000000 : 0x59000000),
      transitionDuration: still ? TidalMotion.press : TidalMotion.panel,
      transitionBuilder: (_, animation, _, child) => still
          ? FadeTransition(opacity: animation, child: child)
          : SlideTransition(
              position: animation.drive(
                Tween(
                  begin: wide ? const Offset(1, 0) : const Offset(0, 1),
                  end: Offset.zero,
                ).chain(CurveTween(curve: TidalMotion.settle)),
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
              child: _SheetPanel(
                title: title,
                closeLabel: closeLabel,
                wide: wide,
                child: scrollable
                    ? SingleChildScrollView(child: Builder(builder: builder))
                    : Builder(builder: builder),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SheetPanel extends StatefulWidget {
  const _SheetPanel({
    required this.title,
    required this.closeLabel,
    required this.wide,
    required this.child,
  });
  final String title, closeLabel;
  final bool wide;
  final Widget child;
  @override
  State<_SheetPanel> createState() => _SheetPanelState();
}

class _SheetPanelState extends State<_SheetPanel>
    with SingleTickerProviderStateMixin {
  static final _spring = SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: 438,
  );
  late final _drag = AnimationController.unbounded(vsync: this);

  @override
  void dispose() {
    _drag.dispose();
    super.dispose();
  }

  void _move(DragUpdateDetails details) =>
      _drag.value = math.max(0, _drag.value + details.delta.dy);

  void _settle(double velocity) {
    if (_drag.value == 0) return;
    final height = context.size?.height ?? double.infinity;
    final landing = _drag.value + velocity * .1;
    if (landing > height * .4) {
      Navigator.of(context).pop();
    } else if (MediaQuery.disableAnimationsOf(context)) {
      _drag.value = 0;
    } else {
      _drag.animateWith(
        BouncingScrollSimulation(
          position: _drag.value,
          velocity: velocity,
          leadingExtent: 0,
          trailingExtent: 0,
          spring: _spring,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.tidal;
    final wide = widget.wide;
    final title = Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              widget.title,
              style: TidalType.title.copyWith(color: c.ink),
            ),
          ),
        ),
        DecoratedBox(
          decoration: ShapeDecoration(
            shape: TidalRadius.shape(TidalRadius.pill),
            color: c.fill,
          ),
          child: TidalIconButton(
            glyph: TidalGlyph.close,
            tooltip: widget.closeLabel,
            size: 15,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ),
      ],
    );
    final panel = DecoratedBox(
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
        minimum: EdgeInsets.fromLTRB(20, wide ? 12 : 0, 20, 24),
        child: Column(
          mainAxisSize: wide ? MainAxisSize.max : MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            if (wide)
              title
            else
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onVerticalDragStart: (_) => _drag.stop(),
                onVerticalDragUpdate: _move,
                onVerticalDragEnd: (d) =>
                    _settle(d.velocity.pixelsPerSecond.dy),
                onVerticalDragCancel: () => _settle(0),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 8, bottom: 6),
                      child: SizedBox(
                        width: 36,
                        height: 5,
                        child: DecoratedBox(
                          decoration: ShapeDecoration(
                            shape: TidalRadius.shape(TidalRadius.pill),
                            color: c.muted.withValues(alpha: .45),
                          ),
                        ),
                      ),
                    ),
                    title,
                  ],
                ),
              ),
            Flexible(child: widget.child),
          ],
        ),
      ),
    );
    if (wide) return panel;
    return AnimatedBuilder(
      animation: _drag,
      builder: (_, child) => Transform.translate(
        offset: Offset(0, math.max(0, _drag.value)),
        child: child,
      ),
      child: RepaintBoundary(child: panel),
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
    bool destructive = false,
  }) async {
    return await choice(
          context,
          title: title,
          message: message,
          confirmLabel: confirmLabel,
          cancelLabel: cancelLabel,
          destructive: destructive,
        ) ??
        false;
  }

  static Future<bool?> choice(
    BuildContext context, {
    required String title,
    required String message,
    required String confirmLabel,
    String? cancelLabel,
    bool destructive = false,
  }) {
    final c = context.tidal;
    final still = MediaQuery.disableAnimationsOf(context);
    return showGeneralDialog<bool>(
      context: context,
      useRootNavigator: false,
      transitionDuration: TidalMotion.press,
      barrierColor: Color(c.isDark ? 0x99000000 : 0x59000000),
      transitionBuilder: (_, animation, _, child) => FadeTransition(
        opacity: animation,
        child: still
            ? child
            : ScaleTransition(
                scale: animation.drive(
                  Tween(
                    begin: 1.08,
                    end: 1.0,
                  ).chain(CurveTween(curve: Curves.easeOutCubic)),
                ),
                child: child,
              ),
      ),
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
                      spacing: 12,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            title,
                            textAlign: TextAlign.center,
                            style: TidalType.title.copyWith(color: c.ink),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            message,
                            style: TidalType.body.copyWith(color: c.muted),
                          ),
                        ),
                        TidalButton(
                          label: confirmLabel,
                          destructive: destructive,
                          onPressed: () => Navigator.of(context).pop(true),
                        ),
                        if (cancelLabel != null)
                          TidalButton(
                            label: cancelLabel,
                            quiet: true,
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
    final tone = color ?? c.accent;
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
        bottom: 92 + MediaQuery.paddingOf(context).bottom,
        left: 16,
        right: 16,
        child: TidalTheme(
          colors: c,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: TidalMotion.of(context, TidalMotion.panel),
                curve: TidalMotion.settle,
                builder: (_, t, child) => Transform.translate(
                  offset: Offset(0, 16 * (1 - t)),
                  child: Opacity(opacity: t.clamp(0, 1), child: child),
                ),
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
      ),
    );
    Overlay.of(context).insert(entry);
    timer = Timer(const Duration(seconds: 5), remove);
    return remove;
  }
}
