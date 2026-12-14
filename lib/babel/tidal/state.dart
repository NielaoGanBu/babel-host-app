import 'package:fl_clash/common/service_probe.dart' show routedOutbound;
import 'package:fl_clash/common/system.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/outbound_ip.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/providers/routed_probe.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum TidalConnectionPhase {
  needsSync,
  disconnected,
  connecting,
  verifyingExit,
  protected,
  exitUnconfirmed,
  direct,
  suspended,
  failed,
}

TidalConnectionPhase tidalPhase({
  required bool hasProfile,
  required bool running,
  required CoreStatus core,
  required bool suspended,
  required Mode mode,
  required ProbeEntry<IpInfo> entry,
}) {
  if (!hasProfile) return TidalConnectionPhase.needsSync;
  if (!running) return TidalConnectionPhase.disconnected;
  if (suspended) return TidalConnectionPhase.suspended;
  if (mode == Mode.direct) return TidalConnectionPhase.direct;
  if (core == CoreStatus.disconnected) return TidalConnectionPhase.failed;
  if (core == CoreStatus.connecting) return TidalConnectionPhase.connecting;
  return switch (entry.phase) {
    ProbePhase.empty ||
    ProbePhase.probing => TidalConnectionPhase.verifyingExit,
    ProbePhase.failed => TidalConnectionPhase.exitUnconfirmed,
    ProbePhase.fresh =>
      entry.value == null
          ? TidalConnectionPhase.exitUnconfirmed
          : TidalConnectionPhase.protected,
  };
}

final tidalModeProvider = Provider.autoDispose<Mode>(
  (ref) => ref.watch(patchClashConfigProvider.select((s) => s.mode)),
);

final _exitWatchProvider = Provider.autoDispose<void>((ref) {
  final probe = ref.watch(outboundIpProbeProvider.notifier);
  probe.watch(routedOutbound);
  ref.onDispose(() => probe.unwatch(routedOutbound));
  ref.listen(tidalModeProvider, (_, mode) {
    if (mode != Mode.direct) probe.refresh(const [routedOutbound]);
  });
});

final tidalExitProvider = Provider.autoDispose<ProbeEntry<IpInfo>>((ref) {
  ref.watch(_exitWatchProvider);
  return ref.watch(
    outboundIpProbeProvider.select((state) => state.entryOf(routedOutbound)),
  );
});

final tidalPhaseProvider = Provider.autoDispose<TidalConnectionPhase>((ref) {
  var entry = ref.watch(tidalExitProvider);
  final stamp = entry.stamp;
  if (stamp != null &&
      entry.phase == ProbePhase.fresh &&
      (!stamp.proxied ||
          !ref.watch(
            routeTrackerProvider.select((route) => route.isFresh(stamp)),
          ))) {
    entry = const ProbeEntry(phase: ProbePhase.probing);
  }
  return tidalPhase(
    hasProfile: ref.watch(
      profilesProvider.select((profiles) => profiles.isNotEmpty),
    ),
    running: ref.watch(isStartProvider),
    core: ref.watch(coreStatusProvider),
    suspended: ref.watch(suspendProvider),
    mode: ref.watch(tidalModeProvider),
    entry: entry,
  );
});

final tidalGroupsProvider = Provider.autoDispose<List<Group>>((ref) {
  final groups = ref.watch(visibleGroupsStateProvider).value;
  return List.unmodifiable(
    groups.where((group) => group.type == GroupType.Selector),
  );
});

final tidalNodeGroupsProvider = Provider.autoDispose<List<Group>>((ref) {
  final query = ref.watch(queryProvider(QueryTag.proxies));
  return ref.watch(filterGroupsStateProvider(query)).value;
});

final tidalTunnelProvider = Provider.autoDispose<bool>((ref) {
  if (!ref.watch(isStartProvider) ||
      ref.watch(suspendProvider) ||
      ref.watch(coreStatusProvider) != CoreStatus.connected ||
      ref.watch(tidalModeProvider) == Mode.direct) {
    return false;
  }
  if (system.isAndroid) {
    final vpn = ref.watch(runningVpnOptionsProvider);
    return vpn != null && vpn.enable && !vpn.allowBypass;
  }
  final config = ref.watch(patchClashConfigProvider);
  return ref.watch(authorizedTunEnableProvider) ==
          TunAuthorizationState.authorized &&
      config.tun.enable &&
      config.tunOverride.strictRoute &&
      config.tunOverrideKeys.contains(TunOverrideKey.strictRoute);
});
