import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import 'icons.dart';
import 'landmark.dart';
import 'tokens.dart';

enum TidalLight {
  /// A thin beam passing straight through.
  idle(0),

  /// Light runs along the beam towards the middle until the way is known.
  seeking(.16),

  /// Unfolded into its colors.
  open(1),
  uncertain(.5),
  direct(.3),
  paused(.12),
  failed(0);

  const TidalLight(this._open);
  final double _open;

  bool get _flows => _open > 0 && this != paused;

  Color? _tone(TidalColors c) => switch (this) {
    uncertain || direct || paused => c.warning,
    failed => c.failure,
    _ => null,
  };
}

/// A beam of light refracted into a slowly folding sheet, and the control it
/// is when [onPressed] is set.
///
/// It runs at the frame rate of the screen only while it changes shape. The
/// drift of a settled sheet moves about a pixel in [_calm] and is paced by a
/// timer, and a beam that is closed, hidden or asked to hold still is drawn
/// once.
class TidalBeam extends StatefulWidget {
  const TidalBeam({
    super.key,
    required this.light,
    this.onPressed,
    this.label,
    this.power = false,
    this.progress = 0,
    this.caption,
    this.action,
    this.on,
    this.pace,
    this.region,
  });
  final TidalLight light;
  final VoidCallback? onPressed;

  /// What a press does, for assistive technology.
  final String? label;
  final bool? on;

  final bool power;

  /// How much of the ring is drawn while [TidalLight.seeking].
  final double progress;

  /// Said below the key, as a part of what is pressed.
  final Widget? caption;

  /// A control over the stage that takes the beam's place for assistive
  /// technology and the keyboard.
  final Widget? action;

  /// How fast the sheet drifts, read as it moves.
  final double Function()? pace;

  /// The country the light comes out in. Its landmark, where it has one, stands
  /// in the beam only while that is [TidalLight.open].
  final String? region;

  @override
  State<TidalBeam> createState() => _TidalBeamState();
}

class _TidalBeamState extends State<TidalBeam>
    with SingleTickerProviderStateMixin {
  static const _calm = Duration(milliseconds: 33);
  static const _asset = 'assets/shaders/refraction.frag';
  static ui.FragmentProgram? _program;
  ui.FragmentShader? _shader;

  final _frame = _Frame();
  late final _ticker = createTicker(_tick);
  Timer? _drift;
  Duration _last = Duration.zero;
  bool _held = false, _focus = false, _ready = false;
  Offset _aim = Offset.zero;

  bool get _still => MediaQuery.disableAnimationsOf(context);

  String? get _region =>
      widget.light == TidalLight.open ? TidalLandmark.of(widget.region) : null;

  double get _goal => widget.light._open * (_held ? .9 : 1);

  double get _key => !widget.power
      ? 0
      : widget.onPressed == null
      ? .5
      : 1;

  bool get _breathes => _key == 1 && widget.light == TidalLight.idle;

  @override
  void initState() {
    super.initState();
    _shader = _program?.fragmentShader();
    if (_shader == null) unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final program = _program ??= await ui.FragmentProgram.fromAsset(_asset);
      if (mounted) setState(() => _shader = program.fragmentShader());
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'tidal beam',
        ),
      );
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_ready) {
      _ready = true;
      _frame
        ..open = _goal
        ..key = _key
        ..ring = widget.progress
        ..stand(_region);
    }
    _run();
  }

  @override
  void didUpdateWidget(TidalBeam old) {
    super.didUpdateWidget(old);
    if (old.power &&
        old.light == TidalLight.seeking &&
        widget.light == TidalLight.open) {
      _ripple(1);
    }
    if (old.light != widget.light ||
        old.region != widget.region ||
        old.power != widget.power ||
        old.progress != widget.progress ||
        (old.onPressed == null) != (widget.onPressed == null)) {
      _run();
    }
  }

  @override
  void dispose() {
    _drift?.cancel();
    _ticker.dispose();
    _frame.dispose();
    _shader?.dispose();
    super.dispose();
  }

  bool get _settled =>
      (_frame.open - _goal).abs() < .002 &&
      _frame.speed.abs() < .01 &&
      _frame.pulse < .01 &&
      (_frame.touch - _aim).distance < .004 &&
      (_frame.key - _key).abs() < .004 &&
      _frame.press < .01 &&
      !_held &&
      _frame.wave >= 1 &&
      _frame.stands(_region);

  void _run() {
    if (_still) {
      _drift?.cancel();
      _drift = null;
      _ticker.stop();
      _frame
        ..stand(_region)
        ..rest(_goal, _key)
        ..seek(widget.light == TidalLight.seeking, widget.progress);
      return;
    }
    if (widget.light == TidalLight.seeking || !_settled) {
      _drift?.cancel();
      _drift = null;
      if (!_ticker.isActive) {
        _last = Duration.zero;
        _ticker.start();
      }
      return;
    }
    _ticker.stop();
    _frame
      ..stand(_region)
      ..rest(_goal, _key, touch: _aim);
    if ((widget.light._flows || _breathes) &&
        TickerMode.valuesOf(context).enabled) {
      _drift ??= Timer.periodic(_calm, (_) {
        _frame.flow(_calm.inMicroseconds / 1e6, _pace);
        _frame.changed();
      });
    } else {
      _drift?.cancel();
      _drift = null;
    }
  }

  double get _pace => widget.light._flows ? widget.pace?.call() ?? .55 : .25;

  void _tick(Duration now) {
    final dt = (now - _last).inMicroseconds / 1e6;
    _last = now;
    _frame
      ..approach(_goal, _aim, dt)
      ..raise(_region, dt)
      ..hold(_key, _held, widget.progress, dt)
      ..flow(math.min(dt, .1), _pace);
    final seeking = widget.light == TidalLight.seeking;
    _frame
      ..pulse += ((seeking ? 1 : 0) - _frame.pulse) * (1 - math.exp(-7 * dt))
      ..run = (_frame.run + dt * .9) % 1
      ..changed();
    if (!seeking && _settled) _run();
  }

  void _point(Offset position) {
    final size = context.size;
    if (size == null || _still) return;
    _aim = Offset(
      ((position.dx / size.width * 2 - 1) * .9).clamp(-.9, .9),
      (1 - position.dy / size.height * 2).clamp(-1, 1),
    );
    _run();
  }

  void _leave([Object? _]) {
    _aim = Offset.zero;
    _run();
  }

  void _hold(bool value) {
    if (_held == value) return;
    _held = value;
    _run();
  }

  void _ripple(double strength) {
    if (_still) return;
    _frame
      ..wave = 0
      ..strength = strength;
    _run();
  }

  void _press() {
    if (widget.power) _ripple(.6);
    widget.onPressed!();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.tidal;
    final enabled = widget.onPressed != null;
    final exposed = widget.action == null;
    final caption = _shown(widget.caption);
    final stage = Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: CustomPaint(
            isComplex: true,
            painter: _Refraction(
              _frame,
              _shader,
              c,
              widget.light._tone(c),
              MediaQuery.devicePixelRatioOf(context),
            ),
          ),
        ),
        if (_shader == null && widget.power)
          LayoutBuilder(
            builder: (_, constraints) {
              final (_, center, radius) = _stage(constraints.biggest);
              return Align(
                alignment: Alignment.topCenter,
                child: Padding(
                  padding: EdgeInsets.only(top: center - radius * .5),
                  child: TidalIcon(TidalGlyph.power, size: radius),
                ),
              );
            },
          ),
        LayoutBuilder(
          builder: (_, constraints) {
            final (_, center, radius) = _stage(constraints.biggest);
            return Padding(
              padding: EdgeInsets.fromLTRB(24, center + radius * 1.38, 24, 0),
              child: Align(alignment: Alignment.topCenter, child: caption),
            );
          },
        ),
        if (_focus)
          Padding(
            padding: const EdgeInsets.all(8),
            child: DecoratedBox(
              decoration: ShapeDecoration(
                shape: TidalRadius.shape(
                  TidalRadius.sheet,
                  side: BorderSide(color: c.accent, width: 2),
                ),
              ),
            ),
          ),
      ],
    );
    if (widget.label == null) return stage;
    final control = Semantics(
      container: true,
      button: true,
      enabled: enabled,
      toggled: widget.on,
      label: widget.label,
      excludeSemantics: true,
      onTap: enabled ? _press : null,
      child: FocusableActionDetector(
        enabled: enabled && exposed,
        mouseCursor: enabled
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        onShowFocusHighlight: (v) => setState(() => _focus = v),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              _press();
              return null;
            },
          ),
        },
        // The pointer only steers the light, so it stays out of the arena and
        // leaves swipes to the pages and scrolling around the beam.
        child: MouseRegion(
          onExit: _leave,
          child: Listener(
            onPointerHover: (e) => _point(e.localPosition),
            onPointerDown: (e) => _point(e.localPosition),
            onPointerMove: (e) => _point(e.localPosition),
            onPointerUp: _leave,
            onPointerCancel: _leave,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: enabled ? _press : null,
              onTapDown: enabled ? (_) => _hold(true) : null,
              onTapUp: enabled ? (_) => _hold(false) : null,
              onTapCancel: enabled ? () => _hold(false) : null,
              child: stage,
            ),
          ),
        ),
      ),
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        ExcludeSemantics(excluding: !exposed, child: control),
        Align(alignment: Alignment.bottomCenter, child: _shown(widget.action)),
      ],
    );
  }

  Widget _shown(Widget? child) => AnimatedSwitcher(
    duration: TidalMotion.of(context, const Duration(milliseconds: 520)),
    reverseDuration: TidalMotion.of(context, TidalMotion.press),
    switchInCurve: const Interval(.5, 1, curve: Curves.easeOut),
    layoutBuilder: (current, previous) => Stack(
      alignment: Alignment.topCenter,
      children: [...previous, ?current],
    ),
    child: child ?? const SizedBox.shrink(),
  );
}

/// Half a phone's width, the height of the beam and the size of its key.
(double unit, double center, double radius) _stage(Size size) {
  final unit = math.min(size.width, size.height * 1.04) / 2;
  return (
    unit,
    size.height / 2 - unit * .07,
    (unit * .36).clamp(40, 78).toDouble(),
  );
}

/// The shape of the light at one moment.
class _Frame extends ChangeNotifier {
  static const _stiffness = 6.5, _rising = 4.2, _sinking = 15.0;
  static const _turns = [.22, .17, .31, .23];

  final drift = [for (final turn in _turns) turn * 7];
  double open = 0, speed = 0, pulse = 0, run = 0;
  Offset touch = Offset.zero;

  /// The landmark in the beam, how far it has risen, and how fast it does.
  String? region;
  double rise = 0, lift = 0;
  ui.Image? _mark;

  /// The glass key, the arc of its ring and the ripple it sends out.
  double key = 0, keyPace = 0, press = 0, ring = 0, wave = 1, strength = 0;
  double breath = 0;

  void hold(double goal, bool held, double progress, double dt) {
    // The key comes back once the landmark has made room for it.
    final (at, pace) = _spring(key, keyPace, rise > .3 ? 0 : goal, 9, dt);
    key = at;
    keyPace = pace;
    press += ((held ? 1 : 0) - press) * (1 - math.exp(-24 * dt));
    ring += (progress - ring) * (1 - math.exp(-3.2 * dt));
    wave = math.min(wave + dt / .95, 1);
  }

  void seek(bool seeking, double progress) {
    pulse = seeking ? 1 : 0;
    ring = progress;
    changed();
  }

  /// Moves [dt] seconds along a critically damped spring from the present
  /// place and speed, whatever they are.
  void approach(double goal, Offset aim, double dt) {
    final (at, pace) = _spring(open, speed, goal, _stiffness, dt);
    open = at;
    speed = pace;
    touch = Offset.lerp(touch, aim, 1 - math.exp(-9 * dt))!;
  }

  static (double, double) _spring(
    double at,
    double speed,
    double goal,
    double stiffness,
    double dt,
  ) {
    final away = at - goal;
    final push = speed + stiffness * away;
    final decay = math.exp(-stiffness * dt);
    return (
      goal + (away + push * dt) * decay,
      (speed - stiffness * push * dt) * decay,
    );
  }

  /// Lets the landmark of [next] rise once the sheet has room for it and the
  /// one before it has sunk.
  void raise(String? next, double dt) {
    if (region != next && rise < .01) _place(next);
    final up = region != null && region == next && open > .5 && key < .4;
    if (!up && lift > 0) lift = 0;
    final (at, pace) = up
        ? _spring(rise, lift, 1, _rising, dt)
        : _spring(rise, lift, 0, _sinking, dt);
    rise = at;
    lift = pace;
  }

  bool stands(String? next) =>
      region == next && (next == null || (1 - rise).abs() < .004);

  void stand(String? next) {
    if (region != next) _place(next);
    rise = next == null ? 0 : 1;
    lift = 0;
  }

  void _place(String? next) {
    region = next;
    rise = lift = 0;
    _mark?.dispose();
    _mark = null;
  }

  ui.Image? mark(int width) {
    final region = this.region;
    if (region == null) return null;
    if (_mark case final mark? when mark.width == width) return mark;
    _mark?.dispose();
    return _mark = TidalLandmark.image(region, width);
  }

  @override
  void dispose() {
    _mark?.dispose();
    super.dispose();
  }

  void flow(double dt, double pace) {
    breath = (breath + dt * math.pi / 2.1) % (2 * math.pi);
    for (var i = 0; i < drift.length; i++) {
      drift[i] = (drift[i] + _turns[i] * dt * pace) % (2 * math.pi);
    }
  }

  void rest(double goal, double key, {Offset touch = Offset.zero}) {
    open = goal;
    this.key = key;
    wave = 1;
    keyPace = press = strength = 0;
    this.touch = touch;
    speed = pulse = run = 0;
    changed();
  }

  void changed() => notifyListeners();
}

class _Refraction extends CustomPainter {
  _Refraction(this.frame, this.shader, this.c, this.tone, this.ratio)
    : super(repaint: frame);
  final _Frame frame;
  final ui.FragmentShader? shader;
  final TidalColors c;
  final Color? tone;
  final double ratio;
  static final _blank = TidalLandmark.blank();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    final shader = this.shader;
    if (shader == null) {
      _line(canvas, size);
      return;
    }
    final tone = this.tone ?? const Color(0x00000000);
    final (unit, _, radius) = _stage(size);
    final sign = this.tone ?? c.ink;
    final values = [
      size.width,
      size.height,
      ratio,
      frame.open,
      frame.pulse,
      frame.run,
      frame.touch.dx,
      frame.touch.dy,
      ...frame.drift,
      c.canvas.r,
      c.canvas.g,
      c.canvas.b,
      c.isDark ? 1.0 : 0.0,
      tone.r,
      tone.g,
      tone.b,
      tone.a * .72,
      frame.rise,
      frame.key.clamp(0.0, 1.0),
      radius /
          unit *
          (1 + .4 * math.max(0, .5 - frame.key) - .045 * frame.press),
      frame.press,
      math.sin(frame.breath),
      frame.ring,
      frame.wave,
      frame.strength,
      sign.r,
      sign.g,
      sign.b,
      1 - .25 * frame.pulse,
    ];
    shader.setImageSampler(
      0,
      frame.mark((unit * 1.1 * ratio / 32).ceil() * 32) ?? _blank,
      filterQuality: FilterQuality.low,
    );
    for (var i = 0; i < values.length; i++) {
      shader.setFloat(i, values[i]);
    }
    canvas.drawRect(rect, Paint()..shader = shader);
  }

  void _line(Canvas canvas, Size size) => canvas.drawRect(
    Rect.fromLTWH(0, _stage(size).$2, size.width, 1.5),
    Paint()..color = (tone ?? c.ink).withValues(alpha: .6),
  );

  @override
  bool shouldRepaint(_Refraction old) =>
      old.shader != shader ||
      old.c != c ||
      old.tone != tone ||
      old.ratio != ratio;
}
