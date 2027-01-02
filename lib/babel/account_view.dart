import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/plugins/app.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/theme_data.dart' show ThemeMode;

import 'brand.dart';
import 'home_view.dart' show tidalStatusLabel;
import 'tidal/desk.dart';
import 'tidal/screens/exit.dart';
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
      destructive: true,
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
    final desk = TidalDesk.of(context);
    final logout = TidalPressable(
      onPressed: _loggingOut ? null : _logout,
      radius: TidalRadius.pill,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 8,
          children: [
            if (_loggingOut) TidalSpinner(color: c.failure),
            Flexible(
              child: Text(
                l.tidalLogout,
                textAlign: TextAlign.center,
                style: TidalType.bodyStrong.copyWith(color: c.failure),
              ),
            ),
          ],
        ),
      ),
    );
    final right = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        TidalSurface(
          child: _Rows([
            _Line(
              glyph: TidalGlyph.shield,
              title: l.tidalTunnel,
              detail: protected,
              tone: tunnel ? c.mint : c.warning,
            ),
            _Line(
              glyph: TidalGlyph.globe,
              title: l.tidalLeak,
              detail: verified ? l.tidalVerified : l.tidalUnconfirmed,
              tone: verified ? c.mint : c.warning,
              onTap: () => _sheet(l.tidalLeak, const _LeakCheck()),
            ),
            if (android)
              _Line(
                glyph: TidalGlyph.lock,
                title: l.tidalKillSwitch,
                detail: l.tidalSettings,
                onTap: () => _sheet(l.tidalKillSwitch, const _KillSwitch()),
              ),
          ]),
        ),
        const TidalSurface(padding: EdgeInsets.all(16), child: _Appearance()),
        TidalSurface(
          child: _Rows([
            _Line(
              glyph: TidalGlyph.update,
              title: l.checkUpdate,
              detail: version.isEmpty ? null : 'v$version',
              busy: _checking,
              onTap: _check,
            ),
            _Line(
              glyph: TidalGlyph.page,
              title: l.disclaimer,
              onTap: () => _sheet(l.disclaimer, const TidalTerms()),
            ),
            _Line(
              glyph: TidalGlyph.info,
              title: l.about,
              onTap: () => _sheet(
                l.about,
                Column(
                  spacing: 16,
                  children: [
                    const BabelLogo(size: 84),
                    Text(
                      'Babel Host $version',
                      textAlign: TextAlign.center,
                      style: TidalType.title.copyWith(color: c.ink),
                    ),
                    Text(
                      l.disclaimerSoftwareContent,
                      style: TidalType.reading.copyWith(color: c.muted),
                    ),
                    Text(
                      l.disclaimerLicenseContent,
                      style: TidalType.reading.copyWith(color: c.muted),
                    ),
                  ],
                ),
              ),
            ),
          ]),
        ),
        if (_error != null) TidalBanner(message: _error!, color: c.failure),
        if (!desk) logout,
      ],
    );
    if (desk) {
      final inset = TidalDesk.inset(context);
      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          inset,
          8,
          inset,
          TidalGlassDock.clearance(context),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 40,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 20,
                children: [
                  const _Identity(padding: EdgeInsets.zero),
                  logout,
                ],
              ),
            ),
            Expanded(child: right),
          ],
        ),
      );
    }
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
                      padding: const EdgeInsets.symmetric(horizontal: 16),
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
  const _Identity({this.padding = const EdgeInsets.fromLTRB(20, 20, 20, 22)});
  final EdgeInsets padding;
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
    final stamp = account.lastSync?.showFull;
    return Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 20,
        children: [
          Row(
            spacing: 16,
            children: [
              const BabelLogo(size: 64),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 6,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        account.username,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style:
                            (account.username.length > 16
                                    ? TidalType.title
                                    : TidalType.brand)
                                .copyWith(color: c.ink),
                      ),
                    ),
                    _Status(
                      tidalStatusLabel(l, phase),
                      protected ? c.mint : c.muted,
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (notice.isNotEmpty)
            TidalBanner(message: notice, label: l.tidalNotice),
          _Metrics([
            (l.tidalNodes, profile?.nodeCount.toString() ?? '—'),
            (
              l.autoUpdate,
              profile == null ? '—' : l.tidalHours(profile.updateIntervalHours),
            ),
            (
              l.tidalSafety,
              tunnel
                  ? l.tidalSecured
                  : protected
                  ? l.unknown
                  : l.tidalWaiting,
            ),
          ]),
          TidalButton(
            label: account.syncing ? l.tidalSyncing : l.tidalSync,
            glyph: TidalGlyph.refresh,
            busy: account.syncing,
            quiet: account.lastSync != null && syncError == null,
            onPressed: account.syncing
                ? null
                : () => ref
                      .read(babelAccountProvider.notifier)
                      .sync(userInitiated: true),
          ),
          if (syncError != null)
            TidalBanner(message: syncError, color: c.failure)
          else
            Text(
              stamp == null ? syncLabel : '$syncLabel · $stamp',
              textAlign: TextAlign.center,
              semanticsLabel: stamp == null
                  ? null
                  : '$syncLabel, ${l.tidalLastSync} $stamp',
              style: TidalType.caption.copyWith(color: c.muted),
            ),
        ],
      ),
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
      ThemeMode.system: (l.followSystem, TidalGlyph.device),
      ThemeMode.dark: (l.dark, TidalGlyph.moon),
      ThemeMode.light: (l.light, TidalGlyph.sun),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 12,
          children: [
            Text(
              l.tidalAppearance,
              style: TidalType.body.copyWith(color: c.ink),
            ),
            Text(
              options[current]!.$1,
              style: TidalType.caption.copyWith(color: c.muted),
            ),
          ],
        ),
        TidalSegmented(
          options: options,
          value: current,
          iconOnly: true,
          onChanged: (mode) => ref
              .read(themeSettingProvider.notifier)
              .update((s) => s.copyWith(themeMode: mode)),
        ),
      ],
    );
  }
}

class _Status extends StatelessWidget {
  const _Status(this.label, this.color);
  final String label;
  final Color color;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 8,
    children: [
      SizedBox.square(
        dimension: 7,
        child: DecoratedBox(
          decoration: BoxDecoration(shape: BoxShape.circle, color: color),
        ),
      ),
      Flexible(
        child: Text(
          label,
          style: TidalType.captionStrong.copyWith(color: color),
        ),
      ),
    ],
  );
}

/// Figures side by side, or listed once enlarged text leaves them no room.
class _Metrics extends StatelessWidget {
  const _Metrics(this.items);
  final List<(String, String)> items;
  @override
  Widget build(BuildContext context) {
    final c = context.tidal;
    if (MediaQuery.textScalerOf(context).scale(10) > 13) {
      return Column(
        children: [for (final (label, value) in items) TidalFact(label, value)],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, (label, value)) in items.indexed) ...[
          if (i > 0) const TidalHairline(vertical: true),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Column(
                spacing: 3,
                children: [
                  Text(
                    value,
                    textAlign: TextAlign.center,
                    style: TidalType.address.copyWith(color: c.ink),
                  ),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: TidalType.label.copyWith(color: c.muted),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _Rows extends StatelessWidget {
  const _Rows(this.rows);
  final List<Widget> rows;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, row) in rows.indexed) ...[
        if (i > 0) const TidalHairline(indent: 54),
        row,
      ],
    ],
  );
}

class _Line extends StatelessWidget {
  const _Line({
    required this.glyph,
    required this.title,
    this.onTap,
    this.detail,
    this.tone,
    this.busy = false,
  });
  final TidalGlyph glyph;
  final String title;
  final String? detail;
  final Color? tone;
  final VoidCallback? onTap;
  final bool busy;
  @override
  Widget build(BuildContext context) {
    final c = context.tidal;
    final detail = this.detail;
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 60),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 16),
        child: Row(
          spacing: 16,
          children: [
            TidalIcon(glyph, size: 22, color: tone ?? c.muted),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 1,
                children: [
                  Text(title, style: TidalType.body.copyWith(color: c.ink)),
                  if (detail != null)
                    Text(
                      detail,
                      style: TidalType.caption.copyWith(color: tone ?? c.muted),
                    ),
                ],
              ),
            ),
            if (busy)
              const TidalSpinner()
            else if (onTap != null)
              TidalIcon(TidalGlyph.right, color: c.muted, size: 14),
          ],
        ),
      ),
    );
    return onTap == null
        ? row
        : TidalPressable(onPressed: busy ? null : onTap, child: row);
  }
}

class _KillSwitch extends StatelessWidget {
  const _KillSwitch();
  @override
  Widget build(BuildContext context) {
    final l = context.appLocalizations;
    final c = context.tidal;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        for (final (i, step) in [l.tidalAlways, l.tidalBlock].indexed)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 14,
            children: [
              TidalBadge('${i + 1}', color: c.ink),
              Expanded(
                child: Text(
                  step,
                  style: TidalType.reading.copyWith(color: c.ink),
                ),
              ),
            ],
          ),
        TidalButton(
          label: l.tidalSettings,
          onPressed: () => app?.openVpnSettings(),
        ),
      ],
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        Text(l.tidalExit, style: TidalType.caption.copyWith(color: c.muted)),
        if (ip == null)
          Text(
            l.tidalUnconfirmed,
            style: TidalType.strong.copyWith(color: c.warning),
          )
        else
          Align(
            alignment: Alignment.centerLeft,
            child: TidalExitAddress(ip: ip),
          ),
        Text(
          l.tidalLeakHint,
          style: TidalType.reading.copyWith(color: c.muted),
        ),
        TidalButton(
          label: l.tidalOpenTest,
          onPressed: () => dialogs.openUrl('https://browserleaks.com/webrtc'),
        ),
      ],
    );
  }
}
