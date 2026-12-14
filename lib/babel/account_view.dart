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
import 'tidal/ui/icons.dart';
import 'tidal/ui/overlays.dart';
import 'tidal/ui/primitives.dart';
import 'tidal/ui/tokens.dart';
import 'tidal/ui/typography.dart';

class BabelAccountView extends ConsumerStatefulWidget {
  const BabelAccountView({super.key});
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
    final account = ref.watch(babelAccountProvider);
    final phase = ref.watch(tidalPhaseProvider);
    final tunnel = ref.watch(tidalTunnelProvider);
    final vpn = system.isAndroid && tunnel
        ? ref.watch(runningVpnOptionsProvider)
        : null;
    final scoped =
        vpn != null &&
        (vpn.accessControlProps.enable || vpn.routeAddress.isNotEmpty);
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
    final version = _version();
    final identity = TidalSurface(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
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
                      style: TidalType.title.copyWith(color: c.ink),
                    ),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        TidalBadge(
                          tidalStatusLabel(l, phase),
                          color: phase == TidalConnectionPhase.protected
                              ? c.mint
                              : c.muted,
                        ),
                        TidalBadge(
                          syncLabel,
                          color: syncError == null ? c.blue : c.failure,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          TidalSegmented(
            options: {
              ThemeMode.system: (l.followSystem, TidalGlyph.swap),
              ThemeMode.dark: (l.dark, TidalGlyph.moon),
              ThemeMode.light: (l.light, TidalGlyph.sun),
            },
            value: ref.watch(themeSettingProvider.select((s) => s.themeMode)),
            onChanged: (mode) => ref
                .read(themeSettingProvider.notifier)
                .update((s) => s.copyWith(themeMode: mode)),
          ),
        ],
      ),
    );
    final subscription = _Section(
      title: l.subscriptionInfo,
      children: [
        _Line(
          icon: TidalGlyph.refresh,
          title: l.tidalSync,
          subtitle: '${l.tidalLastSync} · ${account.lastSync?.showFull ?? '—'}',
          busy: account.syncing,
          onTap: () =>
              ref.read(babelAccountProvider.notifier).sync(userInitiated: true),
        ),
        if (profile != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                TidalBadge('${l.tidalNodes} · ${profile.nodeCount}'),
                TidalBadge(
                  '${l.autoUpdate} · ${profile.updateIntervalHours} ${l.hours}',
                  color: c.violet,
                ),
              ],
            ),
          ),
        if (syncError != null)
          Padding(
            padding: const EdgeInsets.all(12),
            child: TidalBanner(message: syncError, color: c.failure),
          ),
      ],
    );
    final security = _Section(
      title: l.tidalSafety,
      children: [
        _Line(
          icon: TidalGlyph.shield,
          title: l.tidalTunnel,
          subtitle: tunnel
              ? (scoped
                    ? l.tidalScopedVpn
                    : system.isAndroid
                    ? l.tidalVpn
                    : l.tidalStrict)
              : phase == TidalConnectionPhase.protected
              ? l.unknown
              : tidalStatusLabel(l, phase),
          tone: tunnel ? c.mint : c.warning,
        ),
        _Line(
          icon: TidalGlyph.globe,
          title: l.tidalLeak,
          onTap: () => _sheet(l.tidalLeak, const _LeakCheck()),
        ),
        if (system.isAndroid)
          _Line(
            icon: TidalGlyph.lock,
            title: l.tidalKillSwitch,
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
          ),
      ],
    );
    final tools = _Section(
      title: l.app,
      children: [
        _Line(
          icon: TidalGlyph.update,
          title: l.checkUpdate,
          subtitle: version,
          busy: _checking,
          onTap: _check,
        ),
        _Line(
          icon: TidalGlyph.rule,
          title: l.disclaimer,
          onTap: () => _sheet(l.disclaimer, const TidalTerms()),
        ),
        _Line(
          icon: TidalGlyph.info,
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
      ],
    );
    final left = [
      identity,
      if (notice.isNotEmpty)
        _Section(
          title: l.tidalNotice,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(notice, style: TidalType.body.copyWith(color: c.ink)),
            ),
          ],
        ),
      subscription,
    ];
    final right = [
      security,
      _Section(
        title: l.logsAndDiagnostics,
        children: [
          _Line(
            icon: TidalGlyph.history,
            title: l.tidalRecords,
            onTap: _records,
          ),
        ],
      ),
      tools,
      if (_error != null) TidalBanner(message: _error!, color: c.failure),
      TidalSurface(
        child: _Line(
          icon: TidalGlyph.power,
          title: l.tidalLogout,
          tone: c.failure,
          busy: _loggingOut,
          onTap: _logout,
        ),
      ),
    ];
    Widget stack(List<Widget> children) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: children,
    );
    final wide = MediaQuery.sizeOf(context).width >= TidalSpace.desktop;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 26),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: wide ? 1040 : 540),
          child: wide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 24,
                  children: [
                    Expanded(child: stack(left)),
                    Expanded(child: stack(right)),
                  ],
                )
              : stack([...left, ...right]),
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

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});
  final String title;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 8,
    children: [
      Padding(
        padding: const EdgeInsets.only(left: 6),
        child: Text(
          title,
          style: TidalType.strong.copyWith(color: context.tidal.ink),
        ),
      ),
      TidalSurface(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    ],
  );
}

class _Line extends StatelessWidget {
  const _Line({
    required this.icon,
    required this.title,
    this.subtitle,
    this.onTap,
    this.busy = false,
    this.tone,
  });
  final TidalGlyph icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final bool busy;
  final Color? tone;
  @override
  Widget build(BuildContext context) {
    final c = context.tidal;
    final row = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      child: Row(
        spacing: 12,
        children: [
          TidalIcon(icon, color: tone ?? c.blue),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 3,
              children: [
                Text(
                  title,
                  style: TidalType.body.copyWith(
                    color: tone == c.failure ? c.failure : c.ink,
                  ),
                ),
                if (subtitle?.isNotEmpty ?? false)
                  Text(
                    subtitle!,
                    style: TidalType.caption.copyWith(color: tone ?? c.muted),
                  ),
              ],
            ),
          ),
          if (busy)
            const TidalSpinner()
          else if (onTap != null)
            TidalIcon(TidalGlyph.right, size: 16, color: c.muted),
        ],
      ),
    );
    return onTap == null
        ? row
        : TidalPressable(onPressed: busy ? null : onTap, child: row);
  }
}
