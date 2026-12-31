import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'icons.dart';
import 'tokens.dart';
import 'typography.dart';

class TidalGlassDock extends StatefulWidget {
  const TidalGlassDock({
    super.key,
    required this.items,
    required this.page,
    required this.onSelect,
    required this.onDrag,
  });

  final List<(String, TidalGlyph)> items;
  final double page;
  final ValueChanged<int> onSelect;
  final ValueChanged<double> onDrag;

  static const height = 64.0;
  static const margin = 10.0;

  static double clearance(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= TidalSpace.desktop
      ? 20
      : height + margin + 20 + MediaQuery.paddingOf(context).bottom;

  @override
  State<TidalGlassDock> createState() => _TidalGlassDockState();
}

class _TidalGlassDockState extends State<TidalGlassDock> {
  bool _pressed = false;
  double? _drag;
  double _grab = 0;

  void _press(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  /// Settles on the tab nearest to where the release [velocity], in tabs per
  /// second, would carry the lens.
  void _finish([double velocity = 0]) {
    final page = _drag;
    _drag = null;
    _press(false);
    if (page == null) return;
    final landing = page + (velocity * .1).clamp(-.75, .75);
    widget.onSelect(landing.round().clamp(0, widget.items.length - 1));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.tidal;
    final count = widget.items.length;
    final pixel = 1 / MediaQuery.devicePixelRatioOf(context);
    final still = MediaQuery.disableAnimationsOf(context);
    return SizedBox(
      height: TidalGlassDock.height,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          shape: TidalRadius.shape(TidalRadius.pill),
          shadows: [
            BoxShadow(
              color: Color(c.isDark ? 0x66000000 : 0x1f14171a),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: ClipRSuperellipse(
          borderRadius: BorderRadius.circular(TidalRadius.pill),
          child: BackdropFilter(
            enabled: !c.increased,
            filter: ui.ImageFilter.blur(sigmaX: 22, sigmaY: 22),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth / count;
                double pageAt(double x) =>
                    (x / width - .5).clamp(0.0, count - 1.0);
                void move(double x) {
                  final page = pageAt(x + _grab * width);
                  final crossed =
                      (page.round() - (_drag ?? widget.page).round()).abs();
                  for (var i = 0; i < crossed; i++) {
                    HapticFeedback.selectionClick();
                  }
                  _drag = page;
                  widget.onDrag(page);
                }

                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  onTapDown: (_) => _press(true),
                  onHorizontalDragDown: (event) {
                    final offset =
                        widget.page - (event.localPosition.dx / width - .5);
                    _grab = offset.abs() <= .5 ? offset : 0;
                  },
                  onTapCancel: () => _press(false),
                  onTapUp: (event) {
                    _press(false);
                    widget.onSelect(pageAt(event.localPosition.dx).round());
                  },
                  onHorizontalDragStart: (event) {
                    _press(true);
                    move(event.localPosition.dx);
                  },
                  onHorizontalDragUpdate: (event) =>
                      move(event.localPosition.dx),
                  onHorizontalDragEnd: (event) =>
                      _finish(event.velocity.pixelsPerSecond.dx / width),
                  onHorizontalDragCancel: _finish,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: _pressed && !still ? 1 : 0),
                    duration: TidalMotion.of(
                      context,
                      _pressed ? TidalMotion.press : TidalMotion.panel,
                    ),
                    curve: _pressed ? Curves.easeOut : TidalMotion.settle,
                    builder: (_, t, child) => CustomPaint(
                      painter: _GlassPainter(c, pixel, widget.page, width, t),
                      child: child,
                    ),
                    child: Row(
                      children: [
                        for (final (i, item) in widget.items.indexed)
                          Expanded(
                            child: Semantics(
                              container: true,
                              selected: widget.page.round() == i,
                              button: true,
                              onTap: () => widget.onSelect(i),
                              child: _Destination(
                                item: item,
                                chosen: (1 - (widget.page - i).abs()).clamp(
                                  0.0,
                                  1.0,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _Destination extends StatelessWidget {
  const _Destination({required this.item, required this.chosen});
  final (String, TidalGlyph) item;
  final double chosen;
  @override
  Widget build(BuildContext context) {
    final c = context.tidal;
    final color = Color.lerp(c.muted, c.ink, chosen)!;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Column(
        spacing: 3,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          TidalIcon(item.$2, size: 23, color: color, solid: chosen),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                item.$1,
                style: TidalType.tab(chosen > .5).copyWith(color: color),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GlassPainter extends CustomPainter {
  const _GlassPainter(this.c, this.pixel, this.page, this.width, this.press);
  final TidalColors c;
  final double pixel, page, width, press;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    const white = Color(0xffffffff);
    void layer(Rect bounds, List<Color> colors, {bool rim = false}) {
      final paint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors,
        ).createShader(bounds);
      if (rim) {
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = pixel;
      }
      canvas.drawRSuperellipse(
        RSuperellipse.fromRectAndRadius(
          rim ? bounds.deflate(pixel / 2) : bounds,
          const Radius.circular(TidalRadius.pill),
        ),
        paint,
      );
    }

    layer(
      rect,
      c.increased
          ? [c.card, c.card]
          : c.isDark
          ? const [Color(0xd91d1f23), Color(0xd9181a1d)]
          : const [Color(0xe6ffffff), Color(0xe0fbfcfc)],
    );
    layer(
      rect,
      c.increased
          ? [c.line, c.line]
          : [
              white.withValues(alpha: c.isDark ? .22 : 1),
              c.muted.withValues(alpha: c.isDark ? .08 : .16),
            ],
      rim: true,
    );
    if (press == 0) return;
    final lens = Rect.fromCenter(
      center: Offset((page + .5) * width, size.height / 2),
      width: (width - 10) * (1 + .06 * press),
      height: (size.height - 10) * (1 + .06 * press),
    );
    canvas.drawRSuperellipse(
      RSuperellipse.fromRectAndRadius(
        lens,
        const Radius.circular(TidalRadius.pill),
      ),
      Paint()..color = c.ink.withValues(alpha: .13 * press),
    );
    layer(lens, [
      white.withValues(alpha: (c.isDark ? .4 : 1) * press),
      c.ink.withValues(alpha: .16 * press),
    ], rim: true);
  }

  @override
  bool shouldRepaint(_GlassPainter old) =>
      old.page != page ||
      old.width != width ||
      old.press != press ||
      old.c != c ||
      old.pixel != pixel;
}
