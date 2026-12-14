import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/plugins/app.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/theme_data.dart' show ThemeMode;

import 'brand.dart';
import 'home_view.dart' show tidalStatusLabel;
import 'tidal/screens/records_view.dart';
import 'tidal/screens/terms.dart';
import 'tidal/state.dart';
import 'tidal/ui/glass_dock.dart';
import 'tidal/ui/icons.dart';
import 'tidal/ui/overlays.dart';
import 'tidal/ui/primitives.dart';
import 'tidal/ui/tokens.dart';
import 'tidal/ui/typography.dart';

class BabelAccountView extends ConsumerStatefulWidget {
  const BabelAccountView({super.key, this.isAndroid});
  final bool? isAndroid;
  @override
  ConsumerState<BabelAccountView> createState() => _BabelAccountViewState();
}

class _BabelAccountViewState extends ConsumerState<BabelAccountView> {
  bool _checking = false, _loggingOut = false;
  String? _error;

  String _version() {
    try {
      return globalState.packageInfo.version;
    } on Error {
      return '';
    }
  }

  Future<void> _check() async {
    if (_checking) return;
    setState(() {
      _checking = true;
      _error = null;
    });
    final l = context.appLocalizations;
    try {
      final data = await request.checkForUpdate();
      if (!mounted) return;
      await ref
          .read(commonActionProvider.notifier)
          .checkUpdateResultHandle(
            data: data,
            isUser: true,
            present: (title, message, confirm) => TidalDialog.confirm(
              context,
              title: title,
              message: message,
              confirmLabel: confirm,
              cancelLabel: data == null ? null : l.cancel,
            ),
          );
    } catch (_) {
      if (mounted) setState(() => _error = l.tidalError);
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _logout() async {
    final l = context.appLocalizations;
    final confirmed = await TidalDialog.confirm(
      context,
      title: l.tidalLogout,
      message: l.tidalLogoutHint,
      confirmLabel: l.tidalLogout,
      cancelLabel: l.cancel,
    );
    if (!mounted || !confirmed) return;
    setState(() {
      _loggingOut = true;
      _error = null;
    });
    try {
      await ref.read(babelAccountProvider.notifier).logout();
    } catch (_) {
      if (mounted) setState(() => _error = l.tidalError);
    } finally {
      if (mounted) setState(() => _loggingOut = false);
    }
  }

  void _sheet(String title, Widget body) {
    TidalSheet.show<void>(
      context,
      title: title,
      closeLabel: context.appLocalizations.close,
      builder: (_) => body,
    );
  }

  void _records() {
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        transitionDuration: TidalMotion.of(context, TidalMotion.panel),
        reverseTransitionDuration: TidalMotion.of(context, TidalMotion.press),
        pageBuilder: (_, _, _) => const TidalRecordsPage(),
        transitionsBuilder: (_, animation, _, child) => SlideTransition(
          position: animation.drive(
            Tween(
              begin: const Offset(1, 0),
              end: Offset.zero,
            ).chain(CurveTween(curve: Curves.easeOutCubic)),
          ),
          child: child,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.appLocalizations;
    final c = context.tidal;

    final android = widget.isAndroid ?? system.isAndroid;
    final wide = MediaQuery.sizeOf(context).width >= TidalSpace.desktop;
    final phase = ref.watch(tidalPhaseProvider);
    final tunnel = ref.watch(tidalTunnelProvider);
    final vpn = android && tunnel ? ref.watch(runningVpnOptionsProvider) : null;
    final scoped =
        vpn != null &&
        (vpn.accessControlProps.enable || vpn.routeAddress.isNotEmpty);
    final verified = phase == TidalConnectionPhase.protected;
    final protected = tunnel
        ? (scoped
              ? l.tidalScopedVpn
              : android
              ? l.tidalVpn
              : l.tidalStrict)
        : verified
        ? l.unknown
        : tidalStatusLabel(l, phase);
    final version = _version();
    final records = _Tile(
      glyph: TidalGlyph.history,
      title: l.tidalRecords,
      color: c.blue,
      status: ref.watch(isStartProvider) ? l.tidalLive : l.tidalRecent,
      onTap: _records,
    );
    final security = _Tile(
      glyph: TidalGlyph.shield,
      title: l.tidalTunnel,
      color: tunnel ? c.mint : c.warning,
      status: protected,
    );
    final leak = _Tile(
      glyph: TidalGlyph.globe,
      title: l.tidalLeak,
      color: verified ? c.mint : c.violet,
      status: verified ? l.tidalVerified : l.tidalUnconfirmed,
      onTap: () => _sheet(l.tidalLeak, const _LeakCheck()),
    );
    final protection = _Tile(
      glyph: TidalGlyph.lock,
      title: l.tidalKillSwitch,
      color: c.violet,
      status: l.tidalSettings,
      onTap: () => _sheet(
        l.tidalKillSwitch,
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 16,
          children: [
            Text(
              '1. ${l.tidalAlways}',
              style: TidalType.body.copyWith(color: c.ink),
            ),
            Text(
              '2. ${l.tidalBlock}',
              style: TidalType.body.copyWith(color: c.ink),
            ),
            TidalButton(
              label: l.tidalSettings,
              onPressed: () => app?.openVpnSettings(),
            ),
          ],
        ),
      ),
    );
    Widget pair(Widget first, Widget second) => Row(
      spacing: 12,
      children: [
        Expanded(child: first),
        Expanded(child: second),
      ],
    );
    final right = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (android) pair(records, security) else records,
        const SizedBox(height: 12),
        if (android) pair(leak, protection) else pair(security, leak),
        const SizedBox(height: 14),
        _Line(
          title: l.checkUpdate,
          subtitle: version.isEmpty ? null : 'v$version',
          busy: _checking,
          onTap: _check,
        ),
        const _Hairline(),
        _Line(
          title: l.disclaimer,
          onTap: () => _sheet(l.disclaimer, const TidalTerms()),
        ),
        const _Hairline(),
        _Line(
          title: l.about,
          onTap: () => _sheet(
            l.about,
            Column(
              spacing: 16,
              children: [
                const BabelLogo(),
                Text(
                  'Babel Host $version',
                  style: TidalType.title.copyWith(color: c.ink),
                ),
                Text(
                  l.disclaimerSoftwareContent,
                  style: TidalType.body.copyWith(color: c.muted),
                ),
                Text(
                  l.disclaimerLicenseContent,
                  style: TidalType.caption.copyWith(color: c.muted),
                ),
              ],
            ),
          ),
        ),
        if (_error != null) TidalBanner(message: _error!, color: c.failure),
        const SizedBox(height: 18),
        Center(
          child: TidalPressable(
            onPressed: _loggingOut ? null : _logout,
            radius: TidalRadius.pill,
            child: DecoratedBox(
              decoration: ShapeDecoration(
                shape: TidalRadius.shape(TidalRadius.pill),
                color: c.failure.withValues(alpha: .09),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 28,
                  vertical: 12,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 8,
                  children: [
                    if (_loggingOut)
                      TidalSpinner(color: c.failure)
                    else
                      TidalIcon(TidalGlyph.power, color: c.failure, size: 16),
                    Text(
                      l.tidalLogout,
                      style: TidalType.body.copyWith(color: c.failure),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
    const left = _Identity();
    return SingleChildScrollView(
      padding: EdgeInsets.only(bottom: TidalGlassDock.clearance(context)),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: wide ? 1080 : 560),
          child: wide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Expanded(child: left),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(22),
                        child: right,
                      ),
                    ),
                  ],
                )
              : Column(
                  children: [
                    left,
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      child: right,
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _Identity extends ConsumerWidget {
  const _Identity();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.tidal;
    final l = context.appLocalizations;
    final account = ref.watch(babelAccountProvider);
    final phase = ref.watch(tidalPhaseProvider);
    final tunnel = ref.watch(tidalTunnelProvider);
    final profile = account.profile;
    final notice = profile?.notice.trim() ?? '';
    final syncError = account.syncError;
    final syncLabel = account.syncing
        ? l.tidalSyncing
        : syncError != null
        ? l.updateFailed
        : account.lastSync == null
        ? l.tidalNeedsSync
        : l.tidalSynced;

    final protected = phase == TidalConnectionPhase.protected;
    final tint = protected ? c.mint : c.blue;
    final stamp = account.lastSync?.showFull ?? '—';
    return Stack(
      children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(-.55, -.63),
                radius: .72,
                colors: [
                  tint.withValues(alpha: .21),
                  c.blue.withValues(alpha: .075),
                  c.blue.withValues(alpha: 0),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 26, 18, 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 20,
            children: [
              Row(
                spacing: 16,
                children: [
                  const BabelLogo(),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 6,
                      children: [
                        Text(
                          account.username,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TidalType.brand.copyWith(color: c.ink),
                        ),
                        Wrap(
                          spacing: 14,
                          runSpacing: 4,
                          children: [
                            _Status(
                              tidalStatusLabel(l, phase),
                              protected ? c.mint : c.muted,
                            ),
                            _Status(
                              syncLabel,
                              syncError == null ? c.blue : c.failure,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  _Metric(l.tidalNodes, profile?.nodeCount.toString() ?? '—'),
                  const _Hairline(vertical: true),
                  _Metric(
                    l.autoUpdate,
                    profile == null
                        ? '—'
                        : l.tidalHours(profile.updateIntervalHours),
                  ),
                  const _Hairline(vertical: true),
                  _Metric(
                    l.tidalSafety,
                    tunnel
                        ? l.tidalSecured
                        : protected
                        ? l.unknown
                        : l.tidalWaiting,
                  ),
                ],
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 12,
                children: [
                  Expanded(
                    child: Column(
                      spacing: 6,
                      children: [
                        TidalPressable(
                          radius: TidalRadius.pill,
                          onPressed: account.syncing
                              ? null
                              : () => ref
                                    .read(babelAccountProvider.notifier)
                                    .sync(userInitiated: true),
                          child: DecoratedBox(
                            decoration: ShapeDecoration(
                              shape: TidalRadius.shape(TidalRadius.pill),
                              gradient: LinearGradient(
                                colors: [
                                  c.blue,
                                  Color.lerp(c.blue, c.violet, .55)!,
                                ],
                              ),
                            ),
                            child: SizedBox(
                              height: 46,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  spacing: 8,
                                  children: [
                                    if (account.syncing)
                                      TidalSpinner(color: c.canvas)
                                    else
                                      TidalIcon(
                                        TidalGlyph.refresh,
                                        size: 17,
                                        color: c.canvas,
                                      ),
                                    Flexible(
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          l.tidalSync,
                                          style: TidalType.strong.copyWith(
                                            color: c.canvas,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        Semantics(
                          label: l.tidalLastSync,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              stamp,
                              style: TidalType.label.copyWith(color: c.muted),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Expanded(child: _Appearance()),
                ],
              ),
              if (syncError != null)
                TidalBanner(message: syncError, color: c.failure),
              if (notice.isNotEmpty)
                Semantics(
                  label: l.tidalNotice,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          tint.withValues(alpha: .10),
                          tint.withValues(alpha: 0),
                        ],
                      ),
                      border: Border(
                        left: BorderSide(color: tint, width: 2),
                        top: BorderSide(
                          color: c.top,
                          width: 1 / MediaQuery.devicePixelRatioOf(context),
                        ),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      child: Text(
                        notice,
                        style: TidalType.caption.copyWith(color: c.ink),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Appearance extends ConsumerWidget {
  const _Appearance();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.tidal;
    final l = context.appLocalizations;
    final current = ref.watch(themeSettingProvider.select((s) => s.themeMode));
    final options = {
      ThemeMode.system: (l.followSystem, TidalGlyph.swap),
      ThemeMode.dark: (l.dark, TidalGlyph.moon),
      ThemeMode.light: (l.light, TidalGlyph.sun),
    };
    return Column(
      spacing: 6,
      children: [
        DecoratedBox(
          decoration: ShapeDecoration(
            shape: TidalRadius.shape(TidalRadius.pill),
            gradient: c.glass,
          ),
          child: SizedBox(
            height: 46,
            child: Row(
              children: [
                for (final entry in options.entries)
                  Expanded(
                    child: TidalPressable(
                      selected: current == entry.key,
                      label: entry.value.$1,
                      radius: TidalRadius.pill,
                      onPressed: () => ref
                          .read(themeSettingProvider.notifier)
                          .update((s) => s.copyWith(themeMode: entry.key)),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Center(
                            child: TidalIcon(
                              entry.value.$2,
                              size: 19,
                              color: current == entry.key ? c.blue : c.muted,
                            ),
                          ),
                          if (current == entry.key)
                            Positioned(bottom: 5, child: _Dot(c.blue)),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        Text(
          '${l.tidalAppearance} · ${options[current]!.$1}',
          style: TidalType.label.copyWith(color: c.muted),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot(this.color);
  final Color color;
  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 5,
    child: DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
        boxShadow: [
          BoxShadow(color: color.withValues(alpha: .4), blurRadius: 5),
        ],
      ),
    ),
  );
}

class _Status extends StatelessWidget {
  const _Status(this.label, this.color);
  final String label;
  final Color color;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 6,
    children: [
      _Dot(color),
      Flexible(
        child: Text(
          label,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TidalType.label.copyWith(color: color),
        ),
      ),
    ],
  );
}

class _Metric extends StatelessWidget {
  const _Metric(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Expanded(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Column(
        spacing: 4,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TidalType.ip(false).copyWith(color: context.tidal.ink),
            ),
          ),
          Text(
            label,
            style: TidalType.label.copyWith(color: context.tidal.muted),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    ),
  );
}

class _Hairline extends StatelessWidget {
  const _Hairline({this.vertical = false});
  final bool vertical;
  @override
  Widget build(BuildContext context) {
    final pixel = 1 / MediaQuery.devicePixelRatioOf(context);
    return SizedBox(
      width: vertical ? pixel : double.infinity,
      height: vertical ? 35 : pixel,
      child: ColoredBox(color: context.tidal.line),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.glyph,
    required this.color,
    required this.title,
    required this.status,
    this.onTap,
  });
  final TidalGlyph glyph;
  final Color color;
  final String title, status;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.tidal;
    final scale = MediaQuery.textScalerOf(context);
    final tile = TidalSurface(
      child: SizedBox(
        height: 60 + scale.scale(64),
        child: Stack(
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(-.65, 0),
                  radius: .88,
                  colors: [
                    color.withValues(alpha: .16),
                    color.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
            if (glyph == TidalGlyph.history)
              RepaintBoundary(child: _Trace(color))
            else
              Positioned(
                left: 0,
                bottom: 22,
                width: 68,
                height: 68,
                child: CustomPaint(painter: _Rings(color, glyph)),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Align(
                    alignment: Alignment.centerRight,
                    child: _Status(status, color),
                  ),
                  const Spacer(),
                  Padding(
                    padding: const EdgeInsets.only(left: 5, bottom: 8),
                    child: TidalIcon(glyph, color: color, size: 30),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      title,
                      style: TidalType.strong.copyWith(color: c.ink),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    return onTap == null
        ? tile
        : TidalPressable(
            onPressed: onTap,
            radius: TidalRadius.card,
            child: tile,
          );
  }
}

class _Rings extends CustomPainter {
  const _Rings(this.color, this.glyph);
  final Color color;
  final TidalGlyph glyph;
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final r in [23.0, 30.0]) {
      canvas.drawCircle(center, r, pen..color = color.withValues(alpha: .14));
    }
    if (glyph == TidalGlyph.globe) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: 30),
        -1.35,
        .95,
        false,
        pen..color = color.withValues(alpha: .65),
      );
      canvas.drawCircle(
        center + const Offset(27.6, -11.7),
        2.4,
        Paint()..color = color,
      );
    } else if (glyph == TidalGlyph.lock) {
      final path = Path()
        ..moveTo(34, 10)
        ..lineTo(53, 18)
        ..quadraticBezierTo(53, 47, 34, 57)
        ..quadraticBezierTo(15, 47, 15, 18)
        ..close();
      canvas.drawPath(path, pen..color = color.withValues(alpha: .4));
    }
  }

  @override
  bool shouldRepaint(_Rings old) => old.color != color || old.glyph != glyph;
}

class _Trace extends ConsumerWidget {
  const _Trace(this.color);
  final Color color;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(trafficsProvider.select((s) => s.revision));
    final history = ref.read(trafficsProvider).list;
    final samples = history.map((v) => v.down + v.up).toList(growable: false);
    return CustomPaint(painter: _TracePainter(color, samples));
  }
}

class _TracePainter extends CustomPainter {
  const _TracePainter(this.color, this.samples);
  final Color color;
  final List<num> samples;
  @override
  void paint(Canvas canvas, Size size) {
    final max = samples.fold<num>(1, (a, b) => a > b ? a : b);
    final path = Path()..moveTo(0, size.height * .68);
    if (samples.length < 2) {
      path.cubicTo(
        size.width * .4,
        size.height * .15,
        size.width * .6,
        size.height * .8,
        size.width,
        size.height * .28,
      );
    } else {
      for (final (i, v) in samples.indexed) {
        path.lineTo(
          size.width * i / (samples.length - 1),
          size.height * (.68 - .4 * v / max),
        );
      }
    }
    final gradient = LinearGradient(
      colors: [color.withValues(alpha: 0), color.withValues(alpha: .54)],
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeJoin = StrokeJoin.round
        ..shader = gradient.createShader(Offset.zero & size),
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
          colors: [color.withValues(alpha: .25), color.withValues(alpha: 0)],
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(_TracePainter old) =>
      old.samples != samples || old.color != color;
}

class _Line extends StatelessWidget {
  const _Line({
    required this.title,
    required this.onTap,
    this.subtitle,
    this.busy = false,
  });
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  final bool busy;
  @override
  Widget build(BuildContext context) {
    final c = context.tidal;
    return TidalPressable(
      onPressed: busy ? null : onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 5),
        child: Row(
          spacing: 8,
          children: [
            Expanded(
              child: Text(title, style: TidalType.body.copyWith(color: c.ink)),
            ),
            if (subtitle != null)
              Text(
                subtitle!,
                style: TidalType.caption.copyWith(color: c.muted),
              ),
            if (busy)
              const TidalSpinner()
            else
              TidalIcon(TidalGlyph.right, color: c.muted, size: 15),
          ],
        ),
      ),
    );
  }
}

class _LeakCheck extends ConsumerWidget {
  const _LeakCheck();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.appLocalizations;
    final c = context.tidal;
    final confirmed =
        ref.watch(tidalPhaseProvider) == TidalConnectionPhase.protected;
    final ip = confirmed ? ref.watch(tidalExitProvider).value?.ip : null;
    final hidden = ref.watch(appSettingProvider.select((s) => s.hideIp));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l.tidalExit,
                style: TidalType.caption.copyWith(color: c.muted),
              ),
            ),
            if (ip != null)
              TidalIconButton(
                glyph: hidden ? TidalGlyph.mask : TidalGlyph.eye,
                tooltip: hidden ? l.tidalShowIp : l.hideIp,
                onPressed: () => ref
                    .read(appSettingProvider.notifier)
                    .update((s) => s.copyWith(hideIp: !s.hideIp)),
              ),
          ],
        ),
        if (ip == null)
          Text(
            l.tidalUnconfirmed,
            style: TidalType.strong.copyWith(color: c.warning),
          )
        else
          Text(
            hidden ? '•••.•••.•••.•••' : ip,
            style: TidalType.ip(
              true,
            ).copyWith(fontFamily: 'monospace', color: c.ink),
          ),
        Text(l.tidalLeakHint, style: TidalType.body.copyWith(color: c.muted)),
        TidalButton(
          label: l.tidalOpenTest,
          onPressed: () => dialogs.openUrl('https://browserleaks.com/webrtc'),
        ),
      ],
    );
  }
}
