import 'dart:math' as math;
import 'package:flutter/widgets.dart';

import 'icons.dart';
import 'tokens.dart';
import 'typography.dart';

typedef TidalRate = ({
  String label,
  String value,
  String unit,
  List<num> samples,
});

class TidalSpeedGraph extends StatelessWidget {
  const TidalSpeedGraph({
    super.key,
    required this.download,
    required this.upload,
    this.wide = false,
  });
  final TidalRate download, upload;
  final bool wide;
  @override
  Widget build(BuildContext context) {
    final c = context.tidal;
    return RepaintBoundary(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: _Meter(
              rate: download,
              wide: wide,
              color: c.blue,
              glyph: TidalGlyph.down,
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 18),
            child: SizedBox(
              width: 1,
              height: wide ? 52 : 40,
              child: ColoredBox(color: c.line),
            ),
          ),
          Expanded(
            child: _Meter(
              rate: upload,
              wide: wide,
              color: c.violet,
              glyph: TidalGlyph.up,
            ),
          ),
        ],
      ),
    );
  }
}

class _Meter extends StatelessWidget {
  const _Meter({
    required this.rate,
    required this.wide,
    required this.color,
    required this.glyph,
  });
  final TidalRate rate;
  final bool wide;
  final Color color;
  final TidalGlyph glyph;
  @override
  Widget build(BuildContext context) {
    final c = context.tidal;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RepaintBoundary(
          child: Padding(
            padding: EdgeInsets.fromLTRB(wide ? 22 : 15, wide ? 19 : 13, 12, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Row(
                  spacing: 5,
                  children: [
                    TidalIcon(glyph, size: 16, color: color),
                    Flexible(
                      child: Text(
                        rate.label,
                        style: TidalType.label.copyWith(color: c.muted),
                      ),
                    ),
                  ],
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text.rich(
                    TextSpan(
                      text: rate.value,
                      children: [
                        TextSpan(
                          text: ' ${rate.unit}/s',
                          style: TidalType.label.copyWith(color: c.muted),
                        ),
                      ],
                    ),
                    style: TidalType.speed(wide).copyWith(color: c.ink),
                  ),
                ),
              ],
            ),
          ),
        ),
        SizedBox(
          height: wide ? 70 : 48,
          child: RepaintBoundary(
            child: _Plot(samples: rate.samples, color: color),
          ),
        ),
      ],
    );
  }
}

class _Plot extends StatefulWidget {
  const _Plot({required this.samples, required this.color});
  final List<num> samples;
  final Color color;
  @override
  State<_Plot> createState() => _PlotState();
}

class _PlotState extends State<_Plot> with SingleTickerProviderStateMixin {
  late final _progress = AnimationController(
    vsync: this,
    duration: TidalMotion.panel,
    value: 1,
  );
  List<num> _before = const [];
  bool get _sameSamples {
    final values = widget.samples;
    if (values.length != _before.length) return false;
    for (var i = 0; i < values.length; i++) {
      if (_before[i] != values[i]) return false;
    }
    return true;
  }

  @override
  void didUpdateWidget(_Plot oldWidget) {
    super.didUpdateWidget(oldWidget);
    _before = oldWidget.samples;
    if (!_sameSamples &&
        widget.samples.isNotEmpty &&
        TickerMode.valuesOf(context).enabled &&
        !MediaQuery.disableAnimationsOf(context)) {
      _progress.forward(from: 0);
    } else {
      _progress.value = 1;
    }
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _Curve(_before, widget.samples, widget.color, _progress),
  );
}

class _Curve extends CustomPainter {
  _Curve(this.before, this.values, this.color, this.progress)
    : super(repaint: progress);
  final List<num> before, values;
  final Color color;
  final Animation<double> progress;
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final high = values.fold<num>(1, math.max);
    final count = math.max(18, values.length);
    final dx = size.width / (count - 1);
    final t = Curves.easeOut.transform(progress.value);
    double y(int i) {
      num sample(List<num> data) =>
          i < data.length ? data[data.length - i - 1] : 0;
      final amount = sample(before) * (1 - t) + sample(values) * t;
      return size.height * (.93 - .83 * (amount / high).clamp(0, 1));
    }

    var last = y(count - 1);
    final path = Path()..moveTo(0, last);
    for (var i = 1; i < count; i++) {
      final next = y(count - 1 - i);
      final mid = (i - .5) * dx;
      path.cubicTo(mid, last, mid, next, i * dx, next);
      last = next;
    }
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..color = color.withValues(alpha: .14);
    canvas.drawPath(path, pen);
    canvas.drawPath(
      path,
      pen
        ..strokeWidth = 1.7
        ..color = color,
    );
    path
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: .42), color.withValues(alpha: .025)],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_Curve oldDelegate) =>
      values != oldDelegate.values || color != oldDelegate.color;
}
