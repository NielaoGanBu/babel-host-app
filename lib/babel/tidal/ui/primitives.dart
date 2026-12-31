import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'icons.dart';
import 'tokens.dart';
import 'typography.dart';

class TidalSurface extends StatelessWidget {
  const TidalSurface({
    super.key,
    this.radius = TidalRadius.card,
    this.padding = EdgeInsets.zero,
    required this.child,
  });
  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;
  @override
  Widget build(BuildContext context) {
    final c = context.tidal;
    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: TidalRadius.shape(
          radius,
          side: c.increased ? BorderSide(color: c.line) : BorderSide.none,
        ),
        color: c.card,
        shadows: c.isDark
            ? null
            : const [
                BoxShadow(
                  color: Color(0x0f14171a),
                  blurRadius: 14,
                  offset: Offset(0, 4),
                ),
              ],
      ),
      child: ClipRSuperellipse(
        borderRadius: BorderRadius.circular(radius),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

class TidalHairline extends StatelessWidget {
  const TidalHairline({super.key, this.vertical = false, this.indent = 0});
  final bool vertical;
  final double indent;
  @override
  Widget build(BuildContext context) {
    final pixel = 1 / MediaQuery.devicePixelRatioOf(context);
    return Padding(
      padding: EdgeInsetsDirectional.only(start: indent),
      child: SizedBox(
        width: vertical ? pixel : double.infinity,
        height: vertical ? 35 : pixel,
        child: ColoredBox(color: context.tidal.line),
      ),
    );
  }
}

/// A label with its value at the far side, moved below once it needs the room.
class TidalFact extends StatelessWidget {
  const TidalFact(this.label, this.value, {super.key});
  final String label, value;
  @override
  Widget build(BuildContext context) {
    final c = context.tidal;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 20,
          runSpacing: 2,
          children: [
            Text(label, style: TidalType.body.copyWith(color: c.muted)),
            Text(value, style: TidalType.bodyStrong.copyWith(color: c.ink)),
          ],
        ),
      ),
    );
  }
}

class TidalPressable extends StatefulWidget {
  const TidalPressable({
    super.key,
    required this.onPressed,
    this.label,
    this.selected,
    this.radius = TidalRadius.control,
    required this.child,
  });
  final VoidCallback? onPressed;
  final String? label;
  final bool? selected;
  final double radius;
  final Widget child;
  @override
  State<TidalPressable> createState() => _TidalPressableState();
}

class _TidalPressableState extends State<TidalPressable>
    with SingleTickerProviderStateMixin {
  bool _held = false, _hover = false, _focus = false;
  late final AnimationController _press =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 90),
        reverseDuration: TidalMotion.release,
      )..addStatusListener((status) {
        if (status == AnimationStatus.completed && !_held) _press.reverse();
      });
  late final _depth = CurvedAnimation(
    parent: _press,
    curve: Curves.easeOut,
    reverseCurve: Curves.easeInOut,
  );
  late final _scale = Tween(begin: 1.0, end: .966).animate(_depth);

  void _down() {
    _held = true;
    _press.forward();
  }

  // A quick tap reports down and up in one frame, so the press plays out first.
  void _up() {
    _held = false;
    if (_press.isCompleted) _press.reverse();
  }

  void _cancel() {
    _held = false;
    _press.reverse();
  }

  @override
  void didUpdateWidget(TidalPressable oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.onPressed == null && _held) _cancel();
  }

  @override
  void dispose() {
    _depth.dispose();
    _press.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.tidal;
    final action = widget.onPressed;
    final enabled = action != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      selected: widget.selected,
      child: FocusableActionDetector(
        enabled: enabled,
        mouseCursor: enabled
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        onShowFocusHighlight: (v) => setState(() => _focus = v),
        onShowHoverHighlight: (v) => setState(() => _hover = v),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              action?.call();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: action,
          onTapDown: enabled ? (_) => _down() : null,
          onTapUp: enabled ? (_) => _up() : null,
          onTapCancel: enabled ? _cancel : null,
          child: ScaleTransition(
            scale: MediaQuery.disableAnimationsOf(context)
                ? kAlwaysCompleteAnimation
                : _scale,
            child: AnimatedBuilder(
              animation: _depth,
              builder: (_, child) => DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: ShapeDecoration(
                  shape: TidalRadius.shape(
                    widget.radius,
                    side: _focus
                        ? BorderSide(color: c.accent, width: 2)
                        : BorderSide.none,
                  ),
                  color: c.fill.withValues(
                    alpha: c.fill.a * (enabled && _hover ? 1 : _depth.value),
                  ),
                ),
                child: child,
              ),
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

class TidalButton extends StatelessWidget {
  const TidalButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.busy = false,
    this.destructive = false,
    this.quiet = false,
    this.glyph,
  });
  final String label;
  final VoidCallback? onPressed;

  /// [quiet] is for an action that should be easy to reach but not inviting.
  final bool busy, destructive, quiet;
  final TidalGlyph? glyph;
  @override
  Widget build(BuildContext context) {
    final c = context.tidal;
    final enabled = onPressed != null;
    final soft = !enabled || quiet;
    final fg = !enabled
        ? c.muted
        : quiet
        ? c.ink
        : destructive
        ? c.canvas
        : c.onAction;
    return TidalPressable(
      onPressed: onPressed,
      radius: TidalRadius.pill,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: soft
              ? Color.alphaBlend(c.fill, c.card)
              : destructive
              ? c.failure
              : c.action,
          shape: TidalRadius.shape(
            TidalRadius.pill,
            side: soft && c.increased
                ? BorderSide(color: c.line, width: 1.5)
                : BorderSide.none,
          ),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 54),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 10,
              children: [
                if (busy)
                  TidalSpinner(color: fg)
                else if (glyph != null)
                  TidalIcon(glyph!, size: 19, color: fg),
                Flexible(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: TidalType.strong.copyWith(color: fg),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class TidalIconButton extends StatelessWidget {
  const TidalIconButton({
    super.key,
    required this.glyph,
    required this.tooltip,
    required this.onPressed,
    this.color,
    this.size = 18,
  });
  final TidalGlyph glyph;
  final String tooltip;
  final VoidCallback? onPressed;
  final Color? color;
  final double size;
  @override
  Widget build(BuildContext context) {
    final c = context.tidal;
    return RawTooltip(
      semanticsTooltip: tooltip,
      hoverDelay: const Duration(milliseconds: 420),
      tooltipBuilder: (_, animation) => FadeTransition(
        opacity: animation,
        child: DecoratedBox(
          decoration: ShapeDecoration(
            shape: TidalRadius.shape(TidalRadius.chip),
            color: c.ink,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            child: Text(
              tooltip,
              style: TidalType.label.copyWith(color: c.canvas),
            ),
          ),
        ),
      ),
      child: TidalPressable(
        onPressed: onPressed,
        child: SizedBox.square(
          dimension: TidalSpace.target,
          child: Center(
            child: TidalIcon(glyph, size: size, color: color ?? c.muted),
          ),
        ),
      ),
    );
  }
}

class TidalBadge extends StatelessWidget {
  const TidalBadge(this.label, {super.key, this.color});
  final String label;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final tone = color ?? context.tidal.accent;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: tone.withValues(alpha: .12),
        shape: TidalRadius.shape(TidalRadius.pill),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        child: Text(label, style: TidalType.label.copyWith(color: tone)),
      ),
    );
  }
}

class TidalChip extends StatelessWidget {
  const TidalChip({
    super.key,
    required this.label,
    required this.onPressed,
    this.selected = false,
    this.glyph,
    this.leading,
    this.tone,
  });
  final String label;
  final VoidCallback onPressed;
  final bool selected;
  final Widget? leading;
  final TidalGlyph? glyph;
  final Color? tone;
  @override
  Widget build(BuildContext context) {
    final c = context.tidal;
    final color = selected ? (tone ?? c.accent) : c.muted;
    return TidalPressable(
      onPressed: onPressed,
      selected: selected,
      radius: TidalRadius.chip,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          shape: TidalRadius.shape(TidalRadius.chip),
          color: selected ? color.withValues(alpha: .15) : c.fill,
        ),
        child: Container(
          constraints: const BoxConstraints(minHeight: TidalSpace.target),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 6,
            children: [
              ?leading,
              if (glyph != null) TidalIcon(glyph!, size: 17, color: color),
              Flexible(
                child: Text(
                  label,
                  style: TidalType.caption.copyWith(color: color),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class TidalSegmented<T> extends StatelessWidget {
  const TidalSegmented({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.tone,
    this.iconOnly = false,
    this.radius = TidalRadius.control,
  });
  final Map<T, (String, TidalGlyph)> options;
  final T value;
  final ValueChanged<T> onChanged;
  final Color? tone;
  final bool iconOnly;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final c = context.tidal;
    final count = options.length;
    final index = options.keys.toList().indexOf(value);
    final inner = radius == TidalRadius.pill ? radius : radius - 3;
    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: TidalRadius.shape(radius),
        color: c.fill,
      ),
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: Stack(
          children: [
            Positioned.fill(
              child: AnimatedAlign(
                duration: TidalMotion.of(context, TidalMotion.panel),
                curve: TidalMotion.settle,
                alignment: AlignmentDirectional(
                  count < 2 ? 0 : 2 * index / (count - 1) - 1,
                  0,
                ),
                child: FractionallySizedBox(
                  widthFactor: 1 / count,
                  heightFactor: 1,
                  child: DecoratedBox(
                    decoration: ShapeDecoration(
                      shape: TidalRadius.shape(
                        inner,
                        side: c.increased
                            ? BorderSide(color: tone ?? c.accent)
                            : BorderSide.none,
                      ),
                      color: c.isDark ? const Color(0xff33383f) : c.card,
                      shadows: const [
                        BoxShadow(
                          color: Color(0x1f14171a),
                          blurRadius: 6,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Row(
              children: [
                for (final item in options.entries)
                  Expanded(
                    child: _Segment(
                      label: item.value.$1,
                      glyph: item.value.$2,
                      iconOnly: iconOnly,
                      radius: inner,
                      selected: item.key == value,
                      color: item.key == value ? tone ?? c.accent : c.muted,
                      onPressed: () {
                        if (item.key != value) HapticFeedback.selectionClick();
                        onChanged(item.key);
                      },
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.label,
    required this.glyph,
    required this.iconOnly,
    required this.radius,
    required this.selected,
    required this.color,
    required this.onPressed,
  });
  final String label;
  final TidalGlyph glyph;
  final bool iconOnly, selected;
  final double radius;
  final Color color;
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) => TidalPressable(
    onPressed: onPressed,
    selected: selected,
    label: iconOnly ? label : null,
    radius: radius,
    child: Container(
      constraints: const BoxConstraints(minHeight: TidalSpace.target),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 6,
        children: [
          TidalIcon(glyph, size: iconOnly ? 19 : 17, color: color),
          if (!iconOnly)
            Flexible(
              child: Text(
                label,
                style: (selected ? TidalType.captionStrong : TidalType.caption)
                    .copyWith(color: color),
                textAlign: TextAlign.center,
              ),
            ),
        ],
      ),
    ),
  );
}

class TidalSpinner extends StatefulWidget {
  const TidalSpinner({super.key, this.color, this.size = 18});
  final Color? color;
  final double size;
  @override
  State<TidalSpinner> createState() => _TidalSpinnerState();
}

class _TidalSpinnerState extends State<TidalSpinner>
    with SingleTickerProviderStateMixin {
  late final _turn = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 950),
  );
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _turn.stop();
    } else if (!_turn.isAnimating) {
      _turn.repeat();
    }
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RotationTransition(
    turns: _turn,
    child: CustomPaint(
      size: Size.square(widget.size),
      painter: _Arc(widget.color ?? context.tidal.accent),
    ),
  );
}

class _Arc extends CustomPainter {
  const _Arc(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(1.5);
    canvas.drawArc(
      rect,
      0,
      math.pi * 1.95,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round
        ..shader = SweepGradient(
          colors: [color.withValues(alpha: 0), color],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_Arc oldDelegate) => oldDelegate.color != color;
}
