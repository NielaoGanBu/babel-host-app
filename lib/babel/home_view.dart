import 'dart:async';
import 'dart:math' as math;

import 'package:collection/collection.dart' show IterableExtension;
import 'package:fl_clash/common/app_localizations.dart' show delayFailureText;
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
import 'package:prism_ui/inherited.dart' show sheetScrollController;

import 'tidal/desk.dart';
import 'tidal/screens/exit.dart';
import 'tidal/screens/node_picker.dart';
import 'tidal/screens/region_badge.dart';
import 'tidal/screens/regions.dart';
import 'tidal/state.dart';
import 'tidal/ui/beam.dart';
import 'tidal/ui/glass_dock.dart';
import 'tidal/ui/icons.dart';
import 'tidal/ui/overlays.dart';
import 'tidal/ui/primitives.dart';
import 'tidal/ui/speed_graph.dart';
import 'tidal/ui/tokens.dart';
import 'tidal/ui/typography.dart';

class BabelHomeView extends ConsumerStatefulWidget {
  const BabelHomeView({super.key, this.onOpenGroup});
  final ValueChanged<String>? onOpenGroup;

  @override
  ConsumerState<BabelHomeView> createState() => _BabelHomeViewState();
}

class _BabelHomeViewState extends ConsumerState<BabelHomeView> {
  late final ScrollController _scroll;
  VoidCallback? _dismiss;

  @override
  void initState() {
    super.initState();
    _scroll = sheetScrollController(context);
  }

  @override
  void dispose() {
    _dismiss?.call();
    _scroll.dispose();
    super.dispose();
  }

  void _changeMode(Mode next) {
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
            _changeMode(previous);
          }
        },
      );
    }
  }

  Future<void> _adjust() async {
    final l = context.appLocalizations;
    final next = await TidalSheet.show<Mode>(
      context,
      title: l.tidalModeTitle,
      closeLabel: l.close,
      builder: (_) => const _Modes(),
    );
    if (mounted && next != null) _changeMode(next);
  }

  Future<void> _pick() async {
    final name = await pickTidalNode(context);
    if (!mounted ||
        name == null ||
        !ref.read(tidalGroupsProvider).any((g) => g.name == name)) {
      return;
    }
    if (widget.onOpenGroup case final open?) {
      open(name);
      return;
    }
    ref.read(proxiesActionProvider.notifier).updateCurrentGroupName(name);
    ref.read(currentPageLabelProvider.notifier).toPage(PageLabel.proxies);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(tidalModeProvider, (_, next) {
      if (next != Mode.direct) _dismiss?.call();
    });
    final l = context.appLocalizations;
    final c = context.tidal;
    final notice = ref.watch(
      babelAccountProvider.select((s) => s.profile?.notice.trim() ?? ''),
    );
    final scale = math.max(1.0, MediaQuery.textScalerOf(context).scale(1));
    final status = MediaQuery.paddingOf(context).top;
    final route = _Route(onNode: _pick, onMode: _adjust);
    final banner = notice.isEmpty
        ? null
        : Padding(
            padding: const EdgeInsets.only(top: 6),
            child: TidalBanner(message: notice, label: l.tidalNotice),
          );
    return ColoredBox(
      color: c.canvas,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth / scale >= TidalSpace.desktop;
          final inset = math.max(
            wide ? 28.0 : 24.0,
            (constraints.maxWidth - (wide ? 980 : 480)) / 2,
          );
          final bottom = TidalGlassDock.clearance(context);
          final room = constraints.maxHeight - bottom;
          if (wide && TidalDesk.platform) {
            final below = (banner == null ? 250 : 310) * scale;
            return SingleChildScrollView(
              padding: EdgeInsets.only(bottom: bottom),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: room),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: double.infinity,
                      height: (room - below).clamp(220.0, 520.0),
                      child: const _Beam(),
                    ),
                    Padding(
                      padding: EdgeInsets.fromLTRB(inset, 18, inset, 0),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 56,
                        children: [
                          Expanded(
                            child: Column(
                              children: [
                                const _State(),
                                const SizedBox(height: 6),
                                route,
                                const SizedBox(height: 14),
                                const RepaintBoundary(child: _Delay()),
                                ?banner,
                              ],
                            ),
                          ),
                          Expanded(
                            child: Column(
                              spacing: 24,
                              children: [
                                _ModeSwitch(onChanged: _changeMode),
                                const _Speed(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          }
          if (wide) {
            return SingleChildScrollView(
              padding: EdgeInsets.only(bottom: bottom),
              child: Column(
                children: [
                  SizedBox(
                    width: double.infinity,
                    height: (room - 330).clamp(260.0, 440.0),
                    child: const _Beam(),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(inset, 18, inset, 0),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 56,
                      children: [
                        Expanded(
                          child: Column(
                            children: [
                              const _State(),
                              const SizedBox(height: 6),
                              route,
                              const SizedBox(height: 14),
                              const _Figures(),
                              ?banner,
                            ],
                          ),
                        ),
                        Expanded(
                          child: Column(
                            spacing: 24,
                            children: [
                              _ModeSwitch(onChanged: _changeMode),
                              const _Speed(),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }
          return Stack(
            children: [
              SingleChildScrollView(
                controller: _scroll,
                padding: EdgeInsets.only(top: status, bottom: bottom),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(28, 7, 15, 0),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Babel Host',
                              style: TidalType.strong.copyWith(color: c.ink),
                            ),
                          ),
                          TidalIconButton(
                            glyph: TidalGlyph.sliders,
                            tooltip: l.tidalModeTitle,
                            size: 23,
                            color: c.ink,
                            onPressed: _adjust,
                          ),
                        ],
                      ),
                    ),
                    if (banner != null)
                      Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: math.min(inset, 20),
                        ),
                        child: banner,
                      ),
                    SizedBox(
                      width: double.infinity,
                      height:
                          (room -
                                  status -
                                  54 -
                                  242 * scale -
                                  (banner == null ? 0 : 56 * scale))
                              .clamp(
                                (TidalDesk.platform ? 190.0 : 250.0) +
                                    60 * (scale - 1),
                                420.0,
                              ),
                      child: const _Beam(),
                    ),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: inset),
                      child: Column(
                        children: [
                          const SizedBox(height: 14),
                          const _State(),
                          route,
                          const SizedBox(height: 14),
                          const _Figures(),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (status > 0)
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: status,
                  child: IgnorePointer(
                    child: AnimatedBuilder(
                      animation: _scroll,
                      builder: (_, _) => ColoredBox(
                        color: c.canvas.withValues(
                          alpha:
                              ((_scroll.hasClients ? _scroll.offset : 0) / 24)
                                  .clamp(0, .94),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

bool _seeking(TidalConnectionPhase phase) =>
    phase == TidalConnectionPhase.connecting ||
    phase == TidalConnectionPhase.verifyingExit;

class _Beam extends ConsumerStatefulWidget {
  const _Beam();
  @override
  ConsumerState<_Beam> createState() => _BeamState();
}

class _BeamState extends ConsumerState<_Beam> {
  /// Runs while the second tap of a double tap would undo the first.
  Timer? _rest;

  @override
  void dispose() {
    _rest?.cancel();
    super.dispose();
  }

  void _press() {
    if (_rest?.isActive ?? false) return;
    _rest = Timer(const Duration(milliseconds: 400), () {});
    HapticFeedback.lightImpact();
    if (ref.read(tidalPhaseProvider) == TidalConnectionPhase.failed) {
      ref.read(setupActionProvider.notifier).setRunning(true, initialize: true);
    } else {
      ref.read(commonActionProvider.notifier).toggleRunning();
    }
  }

  void _stop() {
    if (ref.read(isStartProvider)) _press();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.appLocalizations;
    final c = context.tidal;
    final phase = ref.watch(tidalPhaseProvider);
    final running = ref.watch(isStartProvider);
    ref.listen(tidalPhaseProvider, (previous, next) {
      if (previous != null &&
          _seeking(previous) &&
          next == TidalConnectionPhase.protected) {
        HapticFeedback.lightImpact();
      }
    });
    final failed = phase == TidalConnectionPhase.failed;
    final seeking = _seeking(phase);
    final blocked = phase == TidalConnectionPhase.needsSync && !running;
    final power = !running || failed || seeking;
    return TidalBeam(
      light: switch (phase) {
        TidalConnectionPhase.protected => TidalLight.open,
        TidalConnectionPhase.connecting ||
        TidalConnectionPhase.verifyingExit => TidalLight.seeking,
        TidalConnectionPhase.failed => TidalLight.failed,
        TidalConnectionPhase.direct => TidalLight.direct,
        TidalConnectionPhase.suspended => TidalLight.paused,
        TidalConnectionPhase.exitUnconfirmed => TidalLight.uncertain,
        TidalConnectionPhase.needsSync ||
        TidalConnectionPhase.disconnected => TidalLight.idle,
      },
      region: ref.watch(
        tidalConfirmedExitProvider.select((info) => info?.countryCode),
      ),
      label: failed
          ? l.retry
          : !running
          ? l.tidalConnect
          : seeking
          ? l.tidalCancelConnect
          : l.tidalStop,
      on: running && !failed,
      onPressed: blocked ? null : _press,
      pace: () {
        final down = ref.read(trafficsProvider).list.lastOrNull?.down ?? 0;
        return .55 + math.min(down / (30 << 20), .8);
      },
      power: power,
      progress: switch (phase) {
        TidalConnectionPhase.connecting => .36,
        TidalConnectionPhase.verifyingExit => .76,
        TidalConnectionPhase.protected => 1,
        _ => 0,
      },
      caption: blocked || !power
          ? null
          : seeking
          ? _Pill(
              key: const ValueKey('cancel'),
              glyph: TidalGlyph.close,
              label: l.tidalCancelConnect,
            )
          : Text(
              failed ? l.tidalPowerRetry : l.tidalPowerConnect,
              key: ValueKey(failed),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TidalType.title.copyWith(color: c.ink),
            ),
      action: power
          ? null
          : TidalPressable(
              onPressed: _stop,
              radius: TidalRadius.pill,
              child: _Pill(glyph: TidalGlyph.power, label: l.tidalStop),
            ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({super.key, required this.glyph, required this.label});
  final TidalGlyph glyph;
  final String label;
  @override
  Widget build(BuildContext context) {
    final c = context.tidal;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: c.isDark ? Color.alphaBlend(c.fill, c.card) : c.card,
        shape: TidalRadius.shape(
          TidalRadius.pill,
          side: c.increased ? BorderSide(color: c.line) : BorderSide.none,
        ),
        shadows: c.isDark
            ? null
            : const [
                BoxShadow(
                  color: Color(0x2414171a),
                  blurRadius: 12,
                  offset: Offset(0, 3),
                ),
              ],
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: TidalSpace.target),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 8,
            children: [
              TidalIcon(glyph, size: 17, color: c.ink),
              Flexible(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TidalType.bodyStrong.copyWith(color: c.ink),
                ),
              ),
            ],
          ),
        ),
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

class _State extends ConsumerWidget {
  const _State();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.appLocalizations;
    final c = context.tidal;
    final phase = ref.watch(tidalPhaseProvider);
    return Column(
      children: [
        TidalPressable(
          onPressed: () => _showEvidence(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Semantics(
              header: true,
              liveRegion: true,
              child: Text(
                tidalStatusLabel(l, phase),
                textAlign: TextAlign.center,
                style: TidalType.state.copyWith(
                  color: switch (phase) {
                    TidalConnectionPhase.failed => c.failure,
                    TidalConnectionPhase.exitUnconfirmed ||
                    TidalConnectionPhase.suspended => c.warning,
                    _ => c.ink,
                  },
                ),
              ),
            ),
          ),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: TidalSpace.target),
          child: Center(heightFactor: 1, child: _Subtitle(phase: phase)),
        ),
      ],
    );
  }
}

Future<void> _showEvidence(BuildContext context) => TidalSheet.show<void>(
  context,
  title: context.appLocalizations.tidalStatus,
  closeLabel: context.appLocalizations.close,
  builder: (_) => const _Evidence(),
);

class _Clock extends ConsumerWidget {
  const _Clock();
  @override
  Widget build(BuildContext context, WidgetRef ref) => RepaintBoundary(
    child: Text(
      getTimeText(ref.watch(runTimeProvider)),
      style: TidalType.clock.copyWith(color: context.tidal.muted),
    ),
  );
}

/// The confirmed exit and how long it has held, or what the phase calls for.
/// Its flag comes from the probe, never from what the node calls itself.
class _Subtitle extends ConsumerWidget {
  const _Subtitle({required this.phase});
  final TidalConnectionPhase phase;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.appLocalizations;
    final c = context.tidal;
    final style = TidalType.body.copyWith(color: c.muted);
    final info = ref.watch(tidalConfirmedExitProvider);
    if (info != null) {
      return TidalPressable(
        onPressed: () => showTidalExit(context),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: TidalSpace.target),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 8,
              children: [
                TidalRegionBadge(code: info.countryCode, width: 30),
                Flexible(
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 10,
                    children: [
                      Text(
                        '${l.outboundExit} ${exitPlace(context, info)}',
                        textAlign: TextAlign.center,
                        style: style.copyWith(color: c.ink),
                      ),
                      const _Clock(),
                    ],
                  ),
                ),
                TidalIcon(TidalGlyph.right, size: 13, color: c.muted),
              ],
            ),
          ),
        ),
      );
    }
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
          selected: true,
          tone: c.warning,
          onPressed: () => ref.read(outboundIpProbeProvider.notifier).refresh(
            const [routedOutbound],
          ),
        );
      default:
        return Text(
          switch (phase) {
            TidalConnectionPhase.suspended => l.tidalPauseHint,
            TidalConnectionPhase.direct => l.tidalDirectHint,
            TidalConnectionPhase.connecting => l.startVpn,
            TidalConnectionPhase.verifyingExit => l.tidalExitHint,
            TidalConnectionPhase.failed => l.tidalFailedHint,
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
      children: [
        for (final (i, line) in lines.entries.indexed) ...[
          if (i > 0) const TidalHairline(),
          TidalFact(line.key, line.value),
        ],
        const SizedBox(height: 12),
        TidalBanner(
          message: _modeHint(l, mode),
          color: mode == Mode.direct ? c.warning : c.accent,
        ),
      ],
    );
  }
}

final _mainGroupProvider = Provider.autoDispose<Group?>(
  (ref) => ref.watch(tidalModeProvider) == Mode.direct
      ? null
      : ref.watch(tidalGroupsProvider).firstOrNull,
);

/// The node traffic is sent to and the mode it is sent in.
class _Route extends ConsumerWidget {
  const _Route({required this.onNode, required this.onMode});
  final VoidCallback onNode, onMode;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.tidal;
    final l = context.appLocalizations;
    final mode = ref.watch(tidalModeProvider);
    final group = ref.watch(_mainGroupProvider);
    final name = group == null
        ? ''
        : ref.watch(selectedProxyNameProvider(group.name)) ?? group.now ?? '';
    final (title, detail) = switch (mode) {
      Mode.direct => (l.tidalLocal, l.tidalNoNode),
      _ => (
        group == null
            ? ref.watch(coreStatusProvider) == CoreStatus.connected
                  ? l.proxyGroupEmpty
                  : l.proxyGroupsAfterStart
            : name.isEmpty
            ? group.name
            : name,
        mode == Mode.global ? l.actionGlobalMode : l.actionRuleMode,
      ),
    };
    return TidalPressable(
      onPressed: group == null ? onMode : onNode,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 10,
            children: [
              Flexible(
                child: Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 10,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TidalType.strong.copyWith(
                        color: group == null && mode != Mode.direct
                            ? c.muted
                            : c.ink,
                      ),
                    ),
                    Text(
                      detail,
                      style: TidalType.body.copyWith(color: c.muted),
                    ),
                  ],
                ),
              ),
              TidalIcon(TidalGlyph.more, size: 16, color: c.muted),
            ],
          ),
        ),
      ),
    );
  }
}

/// What the line carries now. The rates open their history, the delay is
/// measured again.
class _Figures extends ConsumerWidget {
  const _Figures();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.appLocalizations;
    final running = ref.watch(isStartProvider);
    ref.watch(trafficsProvider.select((s) => s.revision));
    final latest = ref.read(trafficsProvider).list.lastOrNull;
    void history() => TidalSheet.show<void>(
      context,
      title: l.networkSpeed,
      closeLabel: l.close,
      builder: (_) => const _Speed(),
    );
    Widget rate(String label, num? bytes) {
      final value = (bytes ?? 0).traffic;
      return _Figure(
        label: label,
        value: running ? value.value : null,
        unit: '${value.unit}/s',
        onPressed: history,
      );
    }

    final figures = [
      rate(l.download, latest?.down),
      rate(l.upload, latest?.up),
      const _Delay(),
    ];
    return RepaintBoundary(
      child: _stacked(context)
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: figures,
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [for (final item in figures) Expanded(child: item)],
            ),
    );
  }
}

bool _stacked(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(10) > 14;

class _Delay extends ConsumerWidget {
  const _Delay();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.appLocalizations;
    final group = ref.watch(_mainGroupProvider);
    if (group == null) return _Figure(label: l.delay);
    final name =
        ref.watch(selectedProxyNameProvider(group.name)) ?? group.now ?? '';
    final delay = ref.watch(
      delayProvider(proxyName: name, testUrl: group.testUrl),
    );
    final busy =
        ref.watch(
          delayTestPhaseProvider(proxyName: name, testUrl: group.testUrl),
        ) !=
        null;
    final proxy = group.all.firstWhereOrNull((p) => p.name == name);
    final failed = delay != null && delay < 0;
    return _Figure(
      label: l.delay,
      value: delay == null || delay == 0
          ? null
          : failed
          ? delayFailureText(delay, l)
          : '$delay',
      unit: failed ? '' : 'ms',
      failed: failed,
      busy: busy,
      hint: l.delayTest,
      onPressed: proxy == null || busy || isBuiltin(name)
          ? null
          : () => ref
                .read(proxiesActionProvider.notifier)
                .proxyDelayTest(proxy, group.testUrl),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({
    required this.label,
    this.value,
    this.unit = '',
    this.hint,
    this.failed = false,
    this.busy = false,
    this.onPressed,
  });
  final String label, unit;
  final String? value, hint;
  final bool failed, busy;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) {
    final c = context.tidal;
    final stacked = _stacked(context);
    final title = Text(label, style: TidalType.label.copyWith(color: c.muted));
    final figure = busy
        ? const Padding(
            padding: EdgeInsets.symmetric(vertical: 5),
            child: TidalSpinner(),
          )
        : FittedBox(
            fit: BoxFit.scaleDown,
            child: Text.rich(
              TextSpan(
                text: value ?? '—',
                children: [
                  if (value != null && unit.isNotEmpty)
                    TextSpan(
                      text: ' $unit',
                      style: TidalType.label.copyWith(color: c.muted),
                    ),
                ],
              ),
              style: TidalType.rate.copyWith(color: failed ? c.failure : c.ink),
            ),
          );
    return Semantics(
      hint: onPressed == null ? null : hint,
      child: TidalPressable(
        onPressed: onPressed,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: stacked
                ? Row(
                    spacing: 12,
                    children: [
                      title,
                      Expanded(
                        child: Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: figure,
                        ),
                      ),
                    ],
                  )
                : Column(children: [title, figure]),
          ),
        ),
      ),
    );
  }
}

class _Speed extends ConsumerWidget {
  const _Speed();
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

    return TidalSpeedGraph(
      wide: true,
      download: rate(l.download, (v) => v.down),
      upload: rate(l.upload, (v) => v.up),
    );
  }
}

class _Modes extends ConsumerWidget {
  const _Modes();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.tidal;
    final l = context.appLocalizations;
    final current = ref.watch(tidalModeProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (mode, label, glyph) in [
          (Mode.rule, l.rule, TidalGlyph.rule),
          (Mode.global, l.global, TidalGlyph.globe),
          (Mode.direct, l.direct, TidalGlyph.direct),
        ])
          TidalPressable(
            selected: mode == current,
            onPressed: () {
              HapticFeedback.selectionClick();
              Navigator.pop(context, mode);
            },
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 64),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 9),
                child: Row(
                  spacing: 14,
                  children: [
                    TidalIcon(
                      glyph,
                      size: 21,
                      color: mode == current ? c.accent : c.muted,
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 1,
                        children: [
                          Text(
                            label,
                            style: TidalType.strong.copyWith(color: c.ink),
                          ),
                          Text(
                            _modeHint(l, mode),
                            style: TidalType.caption.copyWith(color: c.muted),
                          ),
                        ],
                      ),
                    ),
                    if (mode == current)
                      TidalIcon(TidalGlyph.check, size: 18, color: c.accent),
                  ],
                ),
              ),
            ),
          ),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 6),
          child: TidalHairline(),
        ),
        TidalPressable(
          onPressed: () => _showEvidence(context),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
              child: Row(
                spacing: 14,
                children: [
                  TidalIcon(TidalGlyph.info, size: 21, color: c.muted),
                  Expanded(
                    child: Text(
                      l.tidalStatus,
                      style: TidalType.body.copyWith(color: c.ink),
                    ),
                  ),
                  TidalIcon(TidalGlyph.right, size: 14, color: c.muted),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ModeSwitch extends ConsumerWidget {
  const _ModeSwitch({required this.onChanged});
  final ValueChanged<Mode> onChanged;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.tidal;
    final l = context.appLocalizations;
    final mode = ref.watch(tidalModeProvider);
    final direct = mode == Mode.direct;
    return Column(
      spacing: 8,
      children: [
        TidalSegmented(
          options: {
            Mode.rule: (l.rule, TidalGlyph.rule),
            Mode.global: (l.global, TidalGlyph.globe),
            Mode.direct: (l.direct, TidalGlyph.direct),
          },
          value: mode,
          onChanged: onChanged,
          tone: direct ? c.warning : c.accent,
        ),
        Text(
          _modeHint(l, mode),
          textAlign: TextAlign.center,
          style: TidalType.caption.copyWith(
            color: direct ? c.warning : c.muted,
          ),
        ),
      ],
    );
  }
}
