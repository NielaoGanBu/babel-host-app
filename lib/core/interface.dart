import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/common/recipe.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:flutter/foundation.dart';

import 'api/core_api.dart';
import 'api/dto.dart';
import 'api/errors.dart';
import 'api/mapping.dart';
import 'api/model_api.dart';
import 'backend.dart';
import 'desktop/model.dart';
import 'event.dart';
import 'lib.dart';

part 'observations.dart';
part 'profile.dart';

class CoreHandlerInterface {
  final CoreBackend _backend;
  CoreApi get _api => _backend.api;
  late final _Observations _observations = _Observations(_api);
  late final StreamSubscription<String> _crashes;
  Future<CoreLifecycleResult>? _closing;

  CoreHandlerInterface(this._backend) {
    _crashes = _backend.crashes.listen(
      (message) => _send(CoreEventType.crash, message),
    );
  }

  Future<CoreLifecycleResult> start() => _backend.start();
  Future<CoreLifecycleResult> restart() => _backend.restart();

  Future<CoreLifecycleResult> close() => _closing ??= _close();

  Future<CoreLifecycleResult> _close() async {
    final closing = _backend.close();
    await _observations.close();
    await _crashes.cancel();
    return closing;
  }

  Future<void> init(InitParams params) async {
    await _api.init(home: params.homeDir, sdkInt: params.version);
    if (_closing == null) _observations.connect();
  }

  Future<bool> get isInit async {
    final ready = (await _api.engineStatus()).state != EngineState.created;
    if (ready && _closing == null) _observations.connect();
    return ready;
  }

  Future<void> forceGc() => _api.releaseMemory();
  Future<CoreMemoryStats> getMemoryStats() => _api.getMemoryStats();
  Future<void> crash() => _api.debugCrash();

  Future<void> setupConfig(SetupParams params) => _apply(_backend, params);
  Future<void> updateConfig(UpdateParams params) async {
    await _api.patchConfig(
      _patch(params),
      generation: _backend.session?.connectionGeneration,
    );
  }

  Future<String?> validateConfig(String path) async {
    try {
      final recipe = Recipe(
        source: File(path).absolute.path,
        inbounds: false,
        system: false,
      );
      final checks = await _checkProfile(_api, recipe);
      // Check the restricted recipe, so the subscription cannot supply its own compose script.
      final validation = File('$path.$uniqueId.validate');
      try {
        await validation.writeAsString(
          jsonEncode({
            'compose': recipe
                .withPatch(checks.guards, hostEffects: true)
                .toJson(),
          }),
        );
        final issues = await _api.validateConfig(validation.path);
        return issues.isEmpty ? null : issues.join(', ');
      } finally {
        await validation.safeDelete();
      }
    } on CoreMethodException catch (error) {
      if (error.code == 'config_rejected') return error.message;
      if (error.kind != 'rejected') rethrow;
      return error.rejection;
    }
  }

  Future<String> decryptConfig(String path, String ageSecretKey) async =>
      (await _api.decryptConfig(path, ageSecretKey)).text!;
  Future<Map<String, dynamic>> readConfig(String path) async {
    final profile = await _api.previewProfile(
      Recipe(source: path),
      document: true,
    );
    return compute(_decodeDocument, profile.document!);
  }

  Future<ProfileBase> getProfileBase(String path) async {
    final summary = await _api.inspectProfile(path);
    final config = Map<String, dynamic>.from(summary['config'] as Map);
    for (final key in [
      'rule',
      'rules',
      'sub-rules',
      'proxies',
      'proxy-groups',
    ]) {
      config.remove(key);
    }
    return ProfileBase(
      config: config,
      digest: summary['digest'] as String,
      matchRules: List<String>.from(summary['matchRules'] as List),
      proxies: summary['proxies'] as int,
      proxyGroups: summary['proxyGroups'] as int,
      rules: summary['rules'] as int,
    );
  }

  Future<Map<String, dynamic>> getProfileOutbounds(String path) async {
    final profile = await _api.previewProfile(Recipe(source: path));
    Map<String, dynamic> entry(OutboundRef item) => {
      'name': item.name,
      'type': item.type,
    };
    return {
      'proxies': profile.proxies.map(entry).toList(),
      'proxy-groups': profile.proxyGroups.map(entry).toList(),
    };
  }

  Future<String> buildProfile(SetupBase base) async {
    final (_, profile) = await compute(_compose, (base, false));
    return (await _api.previewProfile(profile, document: true)).document!;
  }

  Future<void> clearEffect(int profileId) => _api.clearEffect(profileId);

  Future<ProxiesData> getProxies() async {
    final snapshot = await _api.watchProxies().first as ProxiesReset;
    return compute(proxiesOf, snapshot);
  }

  Future<ChangeProxyResult> changeProxy(ChangeProxyParams params) async {
    final result = await _api.selectProxy(params.groupName, params.proxyName);
    return ChangeProxyResult(changed: result.changed);
  }

  Future<Map<String, dynamic>?> getProxyDefinition(String name) =>
      _api.proxyDefinition(name);
  Future<Delay> testDelay(TestDelayParams params) async => delayOf(
    await _api.testDelay(
      params.proxyName,
      url: params.testUrl,
      timeout: params.timeout,
    ),
  );
  Future<Map<int, String>> validateProxies(
    List<Map<String, dynamic>> proxies,
  ) => _api.validateProxies(proxies);
  Future<List<Map<String, dynamic>>> convertProxies(String path) =>
      _api.convertSubscription(path);
  Future<List<String>> encodeShareLinks(List<Map<String, dynamic>> proxies) =>
      _api.encodeLinks(proxies);
  Future<List<List<Map<String, dynamic>>>> decodeShareLinks(
    List<String> lines,
  ) => _api.decodeLinks(lines);
  Future<Map<int, String>> validateFilters(List<String> filters) =>
      _api.validateFilters(filters);

  Future<List<ExternalProvider>> getExternalProviders() =>
      _api.getExternalProviders();
  Future<ExternalProvider?> getExternalProvider(String name) =>
      _api.getExternalProvider(name);
  Future<void> updateExternalProvider(String name) => _api.updateProvider(name);
  Future<void> sideLoadExternalProvider({
    required String providerName,
    required String data,
  }) => _api.sideLoadProvider(providerName, data);
  Future<String> dumpRuleSet(String path) => _api.dumpRules(path);
  Future<RuleSetInfo> compileRuleSet(String name, {String url = ''}) =>
      _api.inspectRules(name, url: url.isEmpty ? null : url);
  Future<void> updateGeoData(String type) => _api.updateGeo(type);

  Future<Traffic> getTraffic(bool onlyProxy) async {
    final sample = await _observations.traffic(onlyProxy);
    return trafficOf(sample.up, sample.down);
  }

  Future<Traffic> getTotalTraffic(bool onlyProxy) async {
    final sample = await _observations.traffic(onlyProxy);
    return trafficOf(sample.totalUp, sample.totalDown);
  }

  Future<void> resetTraffic() => _api.resetTraffic();
  Future<List<TrackerInfo>> getConnections() async =>
      _observations.open.values.toList();
  Future<int> getConnectionCount() async => _observations.open.length;
  Future<void> closeConnection(String id) =>
      _api.closeConnections(ids: [int.parse(id)]);
  Future<void> closeConnections() => _api.closeConnections();
  Future<void> resetConnections() => _api.resetNetwork();
  Future<void> clearDnsCache() => _api.clearDnsCache();
  Future<void> reportNetworkChange() =>
      _api.updateNetwork(interfaceChanged: true);
  Future<void> startLog() async => _observations.startLog();
  Future<void> stopLog() => _observations.stopLog();

  Future<void> startListener() => _listen(true);
  Future<void> stopListener() => _listen(false);

  Future<void> _listen(bool start) async {
    if (_backend case CoreLib(:final androidService)) {
      final accepted = await (start
          ? androidService.start()
          : androidService.stop());
      if (!accepted) {
        throw const CoreMethodException(
          code: 'service_refused',
          message: 'Android service refused transition',
        );
      }
      return;
    }
    await (start ? _api.startEngine() : _api.stopEngine());
  }

  Future<RouteSnapshot> watchRoute(bool watch) =>
      _observations.watchRoute(watch);

  // Concord stamps probes and has no route.check. A changed stamp needs a fresh exit probe.
  Future<RouteCheck> checkRoutes(CheckRoutesParams params) async {
    final stamp = await _api.watchRoute().first;
    return RouteCheck(
      coreEpoch: stamp.epoch,
      routeVersion: stamp.version,
      held: List.filled(params.routes.length, false),
    );
  }

  Future<OutboundIpResult> outboundIp(OutboundIpParams params) =>
      _api.probeOutboundIp(params, guard: coreGuardFor(params.timeout));
  Future<List<ServiceCheckItem>> serviceCheck(ServiceCheckParams params) =>
      _api.probeServices(params, guard: coreGuardFor(params.timeout));

  Future<MitmCertificate?> getMitmCertificate() => _api.getMitmCertificate();
  Future<MitmCertificate> generateMitmCertificate() =>
      _api.createMitmCertificate();
  Future<Map<MitmList, Map<int, String>>> validateMitm(MitmRules rules) =>
      _api.checkMitmRules(rules);
  Future<String> issueMitmCertificate(String host) =>
      _api.issueMitmCertificate(host);
  Future<MitmExchangeList> getMitmExchanges(String connectionId) =>
      _api.getMitmExchanges(int.parse(connectionId));
  Future<MitmExchange?> getMitmExchange(int id) => _api.getMitmExchange(id);
  Future<MitmBody?> getMitmBody(int id, {required bool response}) =>
      _api.getMitmBody(id, response: response);
  Future<MitmScriptOutput> runMitmScript(String name) =>
      _api.runMitmModule(name);
}
