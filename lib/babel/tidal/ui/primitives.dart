import 'dart:math' as math;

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
        shape: TidalRadius.shape(radius),
        gradient: c.glass,
        shadows: [
          BoxShadow(
            color: Color(c.isDark ? 0x30000000 : 0x13244d88),
            blurRadius: 22,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: ClipRSuperellipse(
        borderRadius: BorderRadius.circular(radius),
        child: Stack(
          children: [
            Padding(padding: padding, child: child),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 1 / MediaQuery.devicePixelRatioOf(context),
              child: ColoredBox(
                color: Color(c.isDark ? 0x44ffffff : 0xffffffff),
              ),
            ),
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

class _TidalPressableState extends State<TidalPressable> {
  bool _pressed = false, _hover = false, _focus = false;
  void _press(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.tidal;
    final action = widget.onPressed;
    final enabled = action != null;
    final duration = TidalMotion.of(context, TidalMotion.press);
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
          onTapDown: enabled ? (_) => _press(true) : null,
          onTapUp: (_) => _press(false),
          onTapCancel: () => _press(false),
          child: AnimatedScale(
            scale: _pressed && enabled ? .966 : 1,
            duration: duration,
            curve: Curves.easeOut,
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: ShapeDecoration(
                shape: TidalRadius.shape(
                  widget.radius,
                  side: _focus
                      ? BorderSide(color: c.blue, width: 2)
                      : BorderSide.none,
                ),
                color: enabled && (_hover || _pressed)
                    ? c.fill
                    : const Color(0x00000000),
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
  });
  final String label;
  final VoidCallback? onPressed;
  final bool busy;
  @override
  Widget build(BuildContext context) {
    final c = context.tidal;
    final enabled = onPressed != null || busy;
    final fg = enabled ? c.canvas : c.muted;
    return TidalPressable(
      onPressed: busy ? null : onPressed,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          shape: TidalRadius.shape(TidalRadius.control),
          gradient: LinearGradient(
            colors: enabled ? [c.blue, c.violet] : [c.fill, c.fill],
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 8,
            children: [
              if (busy) TidalSpinner(color: fg),
              Flexible(
                child: Text(label, style: TidalType.strong.copyWith(color: fg)),
              ),
            ],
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
          dimension: 44,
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
    final tone = color ?? context.tidal.blue;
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
    this.tone,
  });
  final String label;
  final VoidCallback onPressed;
  final bool selected;
  final TidalGlyph? glyph;
  final Color? tone;
  @override
  Widget build(BuildContext context) {
    final c = context.tidal;
    final color = selected ? (tone ?? c.blue) : c.muted;
    return TidalPressable(
      onPressed: onPressed,
      selected: selected,
      radius: TidalRadius.chip,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          shape: TidalRadius.shape(TidalRadius.chip),
          color: selected
              ? color.withValues(alpha: .15)
              : const Color(0x00000000),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 11),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 6,
            children: [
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
  });
  final Map<T, (String, TidalGlyph)> options;
  final T value;
  final ValueChanged<T> onChanged;
  final Color? tone;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: ShapeDecoration(
      shape: TidalRadius.shape(TidalRadius.control),
      color: context.tidal.fill,
    ),
    child: Padding(
      padding: const EdgeInsets.all(4),
      child: Row(
        children: [
          for (final item in options.entries)
            Expanded(
              child: TidalChip(
                label: item.value.$1,
                glyph: item.value.$2,
                selected: item.key == value,
                tone: tone,
                onPressed: () => onChanged(item.key),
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
      painter: _Arc(widget.color ?? context.tidal.blue),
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
