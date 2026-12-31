part of 'interface.dart';

Map<String, dynamic> _decodeDocument(String yaml) =>
    Map<String, dynamic>.from(loadPlainYaml(yaml) as Map);

HostSettings _host(String address, String secret) => HostSettings(
  externalController: secret.isEmpty || safeModeBuild ? '' : address,
  secret: secret,
  externalControllerCors: const ControllerCorsArg(
    allowOrigins: [],
    allowPrivateNetwork: false,
  ),
  hostCredential: '',
);

ConfigPatch _patch(UpdateParams params) => ConfigPatch(
  tun: TunPatchArg(
    enable: params.tun.enable && !safeModeBuild,
    device: params.tun.device,
    autoRoute: true,
  ),
  mixedPort: params.mixedPort,
  allowLan: params.allowLan,
  findProcessMode: params.findProcessMode.name,
  mode: params.mode.name,
  logLevel: params.logLevel,
  ipv6: params.ipv6,
  tcpConcurrent: params.tcpConcurrent,
  host: _host(params.externalController.value, params.secret),
  unifiedDelay: params.unifiedDelay,
  authentication: params.authentication,
  geoAutoUpdate: params.geoAutoUpdate,
  geoUpdateInterval: params.geoUpdateInterval,
  geoxUrl: params.geoXUrl,
  options: coreOptionsArgOf(params.options),
);

(HostSettings, Recipe) _compose((SetupBase, bool) input) {
  final (base, trusted) = input;
  final overlay = _decodeDocument(base.overlay);
  final host = _host(
    overlay['external-controller'] as String? ?? '',
    overlay['secret'] as String? ?? '',
  );
  final patch = <PatchEntry>[];
  // Replacing these from the untrusted input would undo Concord's source restrictions.
  const restricted = {
    'listeners',
    'tunnels',
    'tuic-server',
    'ss-config',
    'vmess-config',
    'iptables',
    'tls',
    'mesh',
    'external-controller',
    'external-controller-cors',
    'secret',
    'proxies',
    'sub-rules',
  };
  for (final MapEntry(:key, :value) in overlay.entries) {
    if (restricted.contains(key) || value == null) continue;
    switch (key) {
      case 'proxy-groups':
        if ((value as List).isNotEmpty) {
          patch.add(PatchEntry.append([key], value.cast<Object?>()));
        }
      case 'rules':
        if ((value as List).isNotEmpty) {
          patch.add(PatchEntry.prepend([key], value.cast<Object?>()));
        }
      case 'ntp':
        final ntp = Map<String, dynamic>.from(value as Map)
          ..remove('write-to-system');
        patch.add(PatchEntry.merge([key], ntp));
      default:
        patch.add(PatchEntry.replace([key], value));
    }
  }
  return (
    host,
    Recipe(
      source: base.path,
      inbounds: trusted,
      system: trusted,
      hostEffects: !safeModeBuild,
      patch: patch,
    ),
  );
}

const _unsafeWarnings = {
  'proxy_quarantined',
  'group_members_dropped',
  'group_refused',
  'group_default_ignored',
  'provider_emptied',
};

typedef _ProfileChecks = ({
  List<Map<String, dynamic>> proxies,
  List<PatchEntry> guards,
  String? global,
  String? error,
});

Object? _field(Map<dynamic, dynamic> map, String key) {
  for (final entry in map.entries) {
    if (entry.key.toString().toLowerCase() == key) return entry.value;
  }
  return null;
}

_ProfileChecks _inspectDocument(String text) {
  final config = _decodeDocument(text);
  final proxies = [
    for (final proxy in config['proxies'] as List? ?? const [])
      Map<String, dynamic>.from(proxy as Map),
  ];
  String? error;
  if (config['proxy-providers'] case final Map providers) {
    for (final MapEntry(:key, :value) in providers.entries) {
      if (value is! Map) continue;
      final overrides = _field(value, 'override');
      if (overrides is Map && _field(overrides, 'override-expr') != null) {
        error =
            'proxy-providers.$key.override.override-expr (provider_emptied)';
      }
    }
  }
  final guards = <PatchEntry>[];
  final dns = config['dns'];
  if (dns is Map && dns['enable'] == true) {
    final servers = dns['nameserver'];
    if (servers == null || servers is List && servers.isEmpty) {
      guards.add(
        PatchEntry.replace(['dns', 'nameserver'], defaultDns.nameserver),
      );
    }
  }
  final groups = config['proxy-groups'] as List? ?? const [];
  final names = <String>{};
  String? primary;
  String? visible;
  for (final (index, group) in groups.indexed) {
    if (group is! Map || group['name'] is! String) continue;
    final name = group['name'] as String;
    names.add(name);
    if (group['hidden'] != true) {
      visible ??= name;
      if (group['type'] == 'select' && group['include-all'] != true) {
        primary ??= name;
      }
    }
    // A provider refresh can empty a group long after a successful apply.
    if (group['empty-fallback'] == null ||
        group['empty-fallback'] == '' ||
        group['empty-fallback'] == 'COMPATIBLE') {
      guards.add(
        PatchEntry.replace([
          'proxy-groups',
          '$index',
          'empty-fallback',
        ], 'REJECT'),
      );
    }
  }
  final target = lastMatchTarget(
    List<String>.from(config['rules'] ?? const []),
  );
  final nodes = {for (final proxy in proxies) proxy['name']};
  final global = names.contains('GLOBAL')
      ? null
      : names.contains(target) || nodes.contains(target)
      ? target
      : primary ?? nodes.whereType<String>().firstOrNull ?? visible;
  return (proxies: proxies, guards: guards, global: global, error: error);
}

Future<_ProfileChecks> _checkProfile(CoreApi api, Recipe recipe) async {
  final preview = await api.previewProfile(recipe, document: true);
  final checks = await compute(_inspectDocument, preview.document!);
  final errors = <String>[...preview.report.unresolved, ?checks.error];
  if (errors.isEmpty && checks.proxies.isNotEmpty) {
    final invalid = await api.validateProxies(checks.proxies);
    for (final MapEntry(:key, :value) in invalid.entries) {
      errors.add('proxies[$key] $value');
    }
  }
  if (errors.isNotEmpty) {
    throw CoreMethodException(
      code: 'config_rejected',
      message: errors.join(', '),
    );
  }
  return checks;
}

Future<void> _apply(CoreBackend backend, SetupParams params) async {
  final session = backend.session;
  if (backend.bindsSessions && session == null) {
    throw const CoreMethodException(
      code: 'core_unavailable',
      message: 'Core session unavailable',
    );
  }
  var host = _host('', '');
  final selection = Map.of(params.selectedMap);
  Future<ConfigApplyResult> send(ApplyProfile profile) =>
      backend.api.applyConfig(
        profile: profile,
        selection: selection,
        options: coreOptionsArgOf(params.options),
        host: host,
        tailscaleInbound: const {},
        generation: session?.connectionGeneration,
      );
  if (params.reject) {
    await send(const FallbackProfile('Profile build failed'));
    return;
  }
  var applying = false;
  try {
    final trusted = params.trustedSource && !safeModeBuild;
    final Recipe recipe;
    if (params.base case final base?) {
      (host, recipe) = await compute(_compose, (base, trusted));
    } else {
      final path = await appPath.configFilePath;
      final text = await File(path).readAsString();
      if (text.trim().isEmpty) {
        throw const CoreMethodException(
          code: 'config_rejected',
          message: 'No usable profile',
        );
      }
      final config = await compute(_decodeDocument, text);
      host = _host(
        config['external-controller'] as String? ?? '',
        config['secret'] as String? ?? '',
      );
      recipe = Recipe(
        source: path,
        inbounds: trusted,
        system: trusted,
        hostEffects: !safeModeBuild,
      );
    }
    final checks = await _checkProfile(backend.api, recipe);
    if (checks.global case final exit?) {
      if (selection['GLOBAL']?.isNotEmpty != true) selection['GLOBAL'] = exit;
    }
    final guarded = recipe.withPatch([
      ...recipe.patch,
      ...checks.guards,
    ], hostEffects: recipe.hostEffects);
    applying = true;
    final result = await send(ComposeProfile(guarded));
    for (final warning in result.warnings) {
      commonPrint.log(
        'Concord ${warning.path}: ${warning.message}',
        logLevel: LogLevel.warning,
      );
    }
    final issues = [
      ...?result.compose?.unresolved,
      for (final item in result.warnings)
        if (_unsafeWarnings.contains(item.code)) item.message,
    ];
    if (issues.isNotEmpty) {
      applying = false;
      throw CoreMethodException(
        code: 'config_rejected',
        message: issues.join(', '),
      );
    }
  } catch (error) {
    if (error is CoreMethodException && error.isCoreUnavailable) rethrow;
    if (!applying) {
      host = _host('', '');
      await send(FallbackProfile(error.toString()));
    }
    if (error is CoreMethodException && error.kind == 'rejected') {
      throw CoreMethodException(
        code: 'config_rejected',
        message: error.rejection,
        details: error.details,
      );
    }
    rethrow;
  }
}
