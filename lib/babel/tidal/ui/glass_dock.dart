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

  static const height = 66.0;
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

  void _press(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  void _finish() {
    final page = _drag;
    _drag = null;
    _press(false);
    if (page != null) widget.onSelect(page.round());
  }

  @override
  Widget build(BuildContext context) {
    final c = context.tidal;
    final count = widget.items.length;
    final pixel = 1 / MediaQuery.devicePixelRatioOf(context);
    return SizedBox(
      height: TidalGlassDock.height,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          shape: TidalRadius.shape(TidalRadius.pill),
          shadows: [
            BoxShadow(
              color: Color(c.isDark ? 0x55000618 : 0x241b4678),
              blurRadius: 22,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: ClipRSuperellipse(
          borderRadius: BorderRadius.circular(TidalRadius.pill),
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 22, sigmaY: 22),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth / count;
                double pageAt(double x) =>
                    (x / width - .5).clamp(0.0, count - 1.0);
                void move(double x) {
                  final page = pageAt(x);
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
                  onHorizontalDragEnd: (_) => _finish(),
                  onHorizontalDragCancel: _finish,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: _pressed ? 1 : 0),
                    duration: TidalMotion.of(
                      context,
                      _pressed ? TidalMotion.press : TidalMotion.panel,
                    ),
                    curve: _pressed ? Curves.easeOut : Curves.easeOutBack,
                    builder: (_, t, child) => CustomPaint(
                      painter: _GlassPainter(c, pixel, widget.page, width, t),
                      child: child,
                    ),
                    child: Row(
                      children: [
                        for (final (i, item) in widget.items.indexed)
                          Expanded(
                            child: Semantics(
                              selected: widget.page.round() == i,
                              button: true,
                              onTap: () => widget.onSelect(i),
                              child: _Destination(
                                item: item,
                                color: Color.lerp(
                                  c.muted,
                                  c.blue,
                                  (1 - (widget.page - i).abs()).clamp(0.0, 1.0),
                                )!,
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
  const _Destination({required this.item, required this.color});
  final (String, TidalGlyph) item;
  final Color color;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 7),
    child: Column(
      spacing: 3,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        TidalIcon(item.$2, size: 23, color: color),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(item.$1, style: TidalType.label.copyWith(color: color)),
          ),
        ),
      ],
    ),
  );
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
      c.isDark
          ? const [Color(0xcc263650), Color(0xb0132039), Color(0xc81a2947)]
          : const [Color(0xebffffff), Color(0xb3eff7ff), Color(0xccf9fbff)],
    );
    layer(rect, [
      white.withValues(alpha: c.isDark ? .75 : 1),
      c.blue.withValues(alpha: .09),
      c.violet.withValues(alpha: .32),
    ], rim: true);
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
      Paint()
        ..color = c.blue.withValues(alpha: .12 + .14 * press)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );
    layer(lens, [
      white.withValues(alpha: (c.isDark ? .15 : .65) + .19 * press),
      c.blue.withValues(alpha: .10 + .08 * press),
      c.mint.withValues(alpha: .08 + .06 * press),
    ]);
    layer(lens, [
      white.withValues(alpha: .72 + .24 * press),
      c.mint.withValues(alpha: .28 + .25 * press),
      c.violet.withValues(alpha: .26 + .24 * press),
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
