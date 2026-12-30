import 'dart:math' as math;

import 'package:fl_clash/common/context.dart';
import 'package:fl_clash/common/datetime.dart';
import 'package:fl_clash/common/num.dart';
import 'package:fl_clash/common/service_probe.dart' show routedOutbound;
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/outbound_ip.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/providers/routed_probe.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_list.dart' show PrismListView;

import 'tidal/screens/exit.dart';
import 'tidal/state.dart';
import 'tidal/ui/glass_dock.dart';
import 'tidal/ui/icons.dart';
import 'tidal/ui/lens_orb.dart';
import 'tidal/ui/overlays.dart';
import 'tidal/ui/primitives.dart';
import 'tidal/ui/speed_graph.dart';
import 'tidal/ui/tokens.dart';
import 'tidal/ui/typography.dart';

class BabelHomeView extends ConsumerWidget {
  const BabelHomeView({super.key, this.onOpenGroup});
  final ValueChanged<String>? onOpenGroup;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notice = ref.watch(
      babelAccountProvider.select((s) => s.profile?.notice.trim() ?? ''),
    );
    final scale = math.max(1.0, MediaQuery.textScalerOf(context).scale(1));
    return ColoredBox(
      color: context.tidal.canvas,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth / scale >= TidalSpace.desktop;
          final inset = math.max(
            wide ? 26.0 : 16.0,
            (constraints.maxWidth - (wide ? 1120 : 536)) / 2,
          );
          final hero = _Hero(wide: wide, notice: notice.isNotEmpty);
          final exit = _RouteCard(wide: wide, onOpenGroup: onOpenGroup);
          final speed = _Speed(wide: wide);
          final banner = notice.isEmpty
              ? null
              : TidalBanner(
                  message: notice,
                  label: context.appLocalizations.tidalNotice,
                );
          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              inset,
              wide ? 20 : 4,
              inset,
              TidalGlassDock.clearance(context),
            ),
            child: wide
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 28,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 16,
                          children: [?banner, hero, const _Mode()],
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 16,
                          children: [exit, speed],
                        ),
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: TidalSpace.gap,
                    children: [?banner, hero, exit, speed, const _Mode()],
                  ),
          );
        },
      ),
    );
  }
}

String tidalStatusLabel(AppLocalizations l, TidalConnectionPhase phase) =>
    switch (phase) {
      TidalConnectionPhase.needsSync => l.tidalNeedsSync,
      TidalConnectionPhase.disconnected => l.tidalDisconnected,
      TidalConnectionPhase.connecting => l.tidalConnecting,
      TidalConnectionPhase.verifyingExit => l.tidalVerifying,
      TidalConnectionPhase.protected => l.tidalProtected,
      TidalConnectionPhase.exitUnconfirmed => l.tidalUnconfirmed,
      TidalConnectionPhase.direct => l.actionDirectMode,
      TidalConnectionPhase.suspended => l.tidalPaused,
      TidalConnectionPhase.failed => l.tidalFailed,
    };

String _modeHint(AppLocalizations l, Mode mode) => switch (mode) {
  Mode.direct => l.tidalDirectHint,
  Mode.global => l.tidalGlobalHint,
  Mode.rule => l.tidalRuleHint,
};

class _Hero extends ConsumerWidget {
  const _Hero({required this.wide, required this.notice});
  final bool wide, notice;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.appLocalizations;
    final c = context.tidal;
    final phase = ref.watch(tidalPhaseProvider);
    final running = ref.watch(isStartProvider);
    final (state, glyph, color) = switch (phase) {
      TidalConnectionPhase.protected => (
        TidalLensState.verified,
        TidalGlyph.shield,
        c.mint,
      ),
      TidalConnectionPhase.connecting || TidalConnectionPhase.verifyingExit => (
        TidalLensState.spinning,
        TidalGlyph.refresh,
        c.blue,
      ),
      TidalConnectionPhase.failed => (
        TidalLensState.failed,
        TidalGlyph.refresh,
        c.failure,
      ),
      TidalConnectionPhase.direct => (
        TidalLensState.direct,
        TidalGlyph.direct,
        c.warning,
      ),
      TidalConnectionPhase.suspended => (
        TidalLensState.paused,
        TidalGlyph.pause,
        c.warning,
      ),
      TidalConnectionPhase.exitUnconfirmed => (
        TidalLensState.uncertain,
        TidalGlyph.alert,
        c.warning,
      ),
      _ => (TidalLensState.idle, TidalGlyph.power, c.muted),
    };
    void toggle() {
      HapticFeedback.mediumImpact();
      if (phase == TidalConnectionPhase.failed) {
        ref
            .read(setupActionProvider.notifier)
            .setRunning(true, initialize: true);
      } else {
        ref.read(commonActionProvider.notifier).toggleRunning();
      }
    }

    return Column(
      children: [
        TidalLensOrb(
          state: state,
          size: wide
              ? 330
              : notice
              ? 205
              : 228,
          label: phase == TidalConnectionPhase.failed
              ? l.retry
              : running
              ? l.tidalStop
              : l.tidalConnectHint,
          onPressed: phase == TidalConnectionPhase.needsSync && !running
              ? null
              : toggle,
        ),
        TidalPressable(
          label: l.tidalStatus,
          onPressed: () => TidalSheet.show<void>(
            context,
            title: l.tidalStatus,
            closeLabel: l.close,
            builder: (_) => const _Evidence(),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 7,
              children: [
                TidalIcon(glyph, size: 21, color: color),
                Flexible(
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      tidalStatusLabel(l, phase),
                      style: TidalType.status(wide).copyWith(color: color),
                    ),
                  ),
                ),
                TidalIcon(TidalGlyph.right, size: 14, color: c.muted),
              ],
            ),
          ),
        ),
        _Subtitle(phase: phase),
      ],
    );
  }
}

class _Subtitle extends ConsumerWidget {
  const _Subtitle({required this.phase});
  final TidalConnectionPhase phase;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.appLocalizations;
    final c = context.tidal;
    final style = TidalType.caption.copyWith(color: c.muted);
    switch (phase) {
      case TidalConnectionPhase.needsSync:
        final info = ref.watch(
          babelAccountProvider.select((s) => (s.syncing, s.syncError)),
        );
        return Text(
          info.$1 ? l.tidalSyncing : info.$2 ?? l.tidalSyncHint,
          textAlign: TextAlign.center,
          style: info.$2 != null && !info.$1
              ? style.copyWith(color: c.failure)
              : style,
        );
      case TidalConnectionPhase.exitUnconfirmed:
        return TidalChip(
          label: l.retry,
          glyph: TidalGlyph.refresh,
          onPressed: () => ref.read(outboundIpProbeProvider.notifier).refresh(
            const [routedOutbound],
          ),
        );
      case TidalConnectionPhase.protected:
        return RepaintBoundary(
          child: Text(
            getTimeText(ref.watch(runTimeProvider)),
            style: TidalType.digits.copyWith(
              color: c.muted,
              letterSpacing: 1.2,
            ),
          ),
        );
      default:
        return Text(
          switch (phase) {
            TidalConnectionPhase.suspended => l.tidalPauseHint,
            TidalConnectionPhase.direct => l.tidalDirectHint,
            TidalConnectionPhase.connecting => l.startVpn,
            TidalConnectionPhase.verifyingExit => l.tidalExitHint,
            TidalConnectionPhase.failed => l.retry,
            _ => l.tidalConnectHint,
          },
          textAlign: TextAlign.center,
          style: style,
        );
    }
  }
}

class _Evidence extends ConsumerWidget {
  const _Evidence();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.tidal;
    final l = context.appLocalizations;
    final phase = ref.watch(tidalPhaseProvider);
    final entry = ref.watch(tidalExitProvider);
    final mode = ref.watch(tidalModeProvider);
    final lines = {
      l.status: tidalStatusLabel(l, phase),
      l.serviceStatus: ref.watch(suspendProvider)
          ? l.tidalPaused
          : ref.watch(isStartProvider)
          ? l.running
          : l.notRunning,
      l.core: switch (ref.watch(coreStatusProvider)) {
        CoreStatus.connected => l.connected,
        CoreStatus.connecting => l.tidalConnecting,
        CoreStatus.disconnected => l.disconnected,
      },
      l.mode: switch (mode) {
        Mode.rule => l.rule,
        Mode.direct => l.direct,
        Mode.global => l.global,
      },
      l.tidalExit: phase == TidalConnectionPhase.protected
          ? l.serviceAvailable
          : entry.phase == ProbePhase.failed
          ? l.tidalUnconfirmed
          : phase == TidalConnectionPhase.verifyingExit
          ? l.tidalVerifying
          : l.servicePending,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        for (final line in lines.entries)
          Row(
            spacing: 10,
            children: [
              Expanded(
                child: Text(
                  line.key,
                  style: TidalType.body.copyWith(color: c.muted),
                ),
              ),
              Flexible(
                child: Text(
                  line.value,
                  textAlign: TextAlign.end,
                  style: TidalType.strong.copyWith(color: c.ink),
                ),
              ),
            ],
          ),
        TidalBanner(
          message: _modeHint(l, mode),
          color: mode == Mode.direct ? c.warning : c.blue,
        ),
      ],
    );
  }
}

class _RouteCard extends ConsumerWidget {
  const _RouteCard({required this.wide, required this.onOpenGroup});
  final bool wide;
  final ValueChanged<String>? onOpenGroup;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.tidal;
    final l = context.appLocalizations;
    final groups = ref.watch(tidalGroupsProvider);
    final main = groups.firstOrNull;
    void open(String name) {
      if (onOpenGroup != null) {
        onOpenGroup!(name);
        return;
      }
      ref.read(proxiesActionProvider.notifier).updateCurrentGroupName(name);
      ref.read(currentPageLabelProvider.notifier).toPage(PageLabel.proxies);
    }

    Future<void> all() async {
      final name = await TidalSheet.show<String>(
        context,
        title: l.tidalAllGroups,
        closeLabel: l.close,
        scrollable: false,
        builder: (_) => Consumer(
          builder: (context, ref, _) {
            final items = ref.watch(tidalGroupsProvider);
            return PrismListView(
              itemCount: items.length,
              estimatedItemExtent: 72,
              itemBuilder: (context, i) => _GroupRow(
                group: items[i],
                onPressed: () => Navigator.pop(context, items[i].name),
              ),
            );
          },
        ),
      );
      if (context.mounted &&
          name != null &&
          ref.read(tidalGroupsProvider).any((g) => g.name == name)) {
        open(name);
      }
    }

    return TidalSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TidalExitCard(wide: wide),
          const TidalHairline(indent: 16),
          if (main == null)
            Padding(
              padding: const EdgeInsets.all(18),
              child: Text(
                ref.watch(tidalModeProvider) == Mode.direct
                    ? '${l.tidalCurrent} · ${l.direct}'
                    : ref.watch(coreStatusProvider) == CoreStatus.connected
                    ? l.proxyGroupEmpty
                    : l.proxyGroupsAfterStart,
                style: TidalType.caption.copyWith(color: c.muted),
              ),
            )
          else
            Row(
              children: [
                Expanded(
                  child: _GroupRow(
                    group: main,
                    onPressed: () => open(main.name),
                    primary: true,
                  ),
                ),
                if (groups.length > 1)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: TidalIconButton(
                      glyph: TidalGlyph.filter,
                      tooltip: l.tidalAllGroups,
                      onPressed: all,
                      color: c.blue,
                    ),
                  ),
              ],
            ),
          for (final group in groups.skip(1).take(2)) ...[
            const TidalHairline(indent: 50),
            _GroupRow(
              group: group,
              summary: true,
              onPressed: () => open(group.name),
            ),
          ],
        ],
      ),
    );
  }
}

class _GroupRow extends ConsumerWidget {
  const _GroupRow({
    required this.group,
    required this.onPressed,
    this.primary = false,
    this.summary = false,
  });
  final Group group;
  final VoidCallback onPressed;
  final bool primary, summary;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.tidal;
    final l = context.appLocalizations;
    final name =
        ref.watch(selectedProxyNameProvider(group.name)) ?? group.now ?? '';
    final delay = ref.watch(
      delayProvider(proxyName: group.name, testUrl: group.testUrl),
    );
    return TidalPressable(
      onPressed: onPressed,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          spacing: 10,
          children: [
            TidalIcon(TidalGlyph.globe, color: c.blue, size: 24),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(
                    primary
                        ? '${l.tidalCurrent} · ${group.name}'
                        : summary
                        ? '${group.name} · ${group.all.length}'
                        : group.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TidalType.label.copyWith(
                      color: primary ? c.blue : c.muted,
                    ),
                  ),
                  Text(
                    name.isEmpty ? '—' : name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TidalType.strong.copyWith(color: c.ink),
                  ),
                ],
              ),
            ),
            if (delay != null && delay != 0)
              Text(
                delay < 0 ? l.timeout : '$delay ms',
                style: TidalType.digits.copyWith(
                  color: delay < 0
                      ? c.failure
                      : delay >= 175
                      ? c.warning
                      : c.blue,
                ),
              ),
            TidalIcon(TidalGlyph.right, size: 14, color: c.muted),
          ],
        ),
      ),
    );
  }
}

class _Speed extends ConsumerWidget {
  const _Speed({required this.wide});
  final bool wide;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.appLocalizations;
    ref.watch(trafficsProvider.select((s) => s.revision));
    final history = ref.read(trafficsProvider).list;
    TidalRate rate(String label, num Function(Traffic) read) {
      final samples = history.map(read).toList(growable: false);
      final latest = (samples.lastOrNull ?? 0).traffic;
      return (
        label: label,
        value: latest.value,
        unit: latest.unit,
        samples: samples,
      );
    }

    return TidalSurface(
      child: TidalSpeedGraph(
        wide: wide,
        download: rate(l.download, (v) => v.down),
        upload: rate(l.upload, (v) => v.up),
      ),
    );
  }
}

class _Mode extends ConsumerStatefulWidget {
  const _Mode();
  @override
  ConsumerState<_Mode> createState() => _ModeState();
}

class _ModeState extends ConsumerState<_Mode> {
  VoidCallback? _dismiss;
  @override
  void dispose() {
    _dismiss?.call();
    super.dispose();
  }

  void _change(Mode next) {
    final previous = ref.read(tidalModeProvider);
    if (previous == next) return;
    _dismiss?.call();
    ref.read(setupActionProvider.notifier).changeMode(next);
    if (next == Mode.direct) {
      final l = context.appLocalizations;
      _dismiss = TidalToast.show(
        context,
        message: l.tidalDirectHint,
        action: l.undo,
        onAction: () {
          if (mounted && ref.read(tidalModeProvider) == Mode.direct) {
            _change(previous);
          }
        },
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.tidal;
    final l = context.appLocalizations;
    final mode = ref.watch(tidalModeProvider);
    ref.listen(tidalModeProvider, (_, next) {
      if (next != Mode.direct) _dismiss?.call();
    });
    return Column(
      spacing: 7,
      children: [
        TidalSegmented(
          options: {
            Mode.rule: (l.rule, TidalGlyph.rule),
            Mode.global: (l.global, TidalGlyph.globe),
            Mode.direct: (l.direct, TidalGlyph.direct),
          },
          value: mode,
          onChanged: _change,
          tone: mode == Mode.direct ? c.warning : c.blue,
        ),
        Text(
          _modeHint(l, mode),
          textAlign: TextAlign.center,
          style: TidalType.label.copyWith(
            color: mode == Mode.direct ? c.warning : c.muted,
          ),
        ),
      ],
    );
  }
}
