const _front = '✈️ 前置中转';
const _exit = '🌐 出口';
const _residential = '🏠 静态住宅IP';
const _ordinary = '🧭 普通流量';
const _smart = '⚡ Smart';

const _ordinaryRules = {
  'domain-suffix,browserleaks.com',
  'domain-suffix,browserleaks.org',
  'domain-suffix,browserleaks.net',
  'domain-suffix,ipleak.net',
  'domain-suffix,dnsleaktest.com',
  'domain-suffix,whatismyipaddress.com',
  'domain-suffix,ip.sb',
  'domain-keyword,stun',
  'domain-keyword,turn',
  'and,((network,udp),(dst-port,3478))',
  'and,((network,udp),(dst-port,5349))',
  'and,((network,udp),(dst-port,19302))',
  'network,udp',
  'match',
};

Map<String, Map> _namedEntries(Object? entries) => {
  if (entries is List)
    for (final entry in entries.whereType<Map>())
      if (entry['name'] case final String name) name: entry,
};

// Concord folds field names to lowercase and accepts underscores on proxies.
Map<String, dynamic> _fields(Map? entry) {
  final result = <String, dynamic>{};
  if (entry == null) return result;
  for (final MapEntry(:key, :value) in entry.entries) {
    if (key is String) result.putIfAbsent(key.toLowerCase(), () => value);
  }
  return result;
}

Iterable<String> _members(Map? group) => switch (group?['proxies']) {
  final List names => names.whereType<String>(),
  _ => const [],
};

String _availableName(String base, Set<String> names) {
  var name = base;
  for (var n = 2; names.contains(name); n++) {
    name = '$base ($n)';
  }
  return name;
}

final _match = RegExp(r'^\s*MATCH\s*,\s*(.*?)\s*$', caseSensitive: false);

List<String> _routedRules(List<String> rules, String source, String target) {
  final result = <String>[];
  var hasUdp = false;
  for (final (i, rule) in rules.indexed) {
    final comma = rule.lastIndexOf(',');
    if (comma < 0 || rule.substring(comma + 1).trim() != source) {
      result.add(rule);
      continue;
    }
    final prefix = rule.substring(0, comma);
    final condition = prefix.trim().toLowerCase();
    if (!_ordinaryRules.contains(condition)) {
      result.add(rule);
      continue;
    }
    // Concord skips a matched rule when its selected node cannot carry UDP.
    if (condition == 'match' && !hasUdp) {
      result.addAll(['NETWORK,udp,$target', 'NETWORK,udp,REJECT']);
    }
    if (condition == 'network,udp') hasUdp = true;
    result.add(rule.replaceFirst(source, target, comma));
    final reject = '$prefix,REJECT';
    if (condition != 'match' && rules.elementAtOrNull(i + 1) != reject) {
      result.add(reject);
    }
  }
  return result;
}

void applyBabelSmartRouting(Map<dynamic, dynamic> config) {
  final groups = config['proxy-groups'];
  if (groups is! List || config['rules'] is! List) return;
  final rules = (config['rules'] as List).cast<String>();
  final byName = _namedEntries(groups);
  if (!byName.containsKey(_exit)) return;
  final match = rules.reversed
      .map(_match.firstMatch)
      .nonNulls
      .firstOrNull
      ?.group(1);
  final selector = _fields(byName[_ordinary]);
  final smart = byName[_smart];
  final hasTemplate =
      match == _ordinary &&
      selector['type'] == 'select' &&
      _members(selector).contains(_smart) &&
      _members(selector).contains(_exit) &&
      _fields(smart)['type'] == 'smart';
  if (!hasTemplate && (!byName.containsKey(_front) || match != _exit)) {
    return;
  }

  final proxies = _namedEntries(config['proxies']);
  if (hasTemplate) {
    final restricted = _smartGroup(_smart, proxies, byName, smart);
    config['proxy-groups'] = [
      for (final group in groups) identical(group, smart) ? restricted : group,
    ];
    config['rules'] = _routedRules(rules, _ordinary, _ordinary);
    return;
  }
  final names = {
    ...proxies.keys,
    ...byName.keys,
    if (config['proxy-providers'] case final Map providers)
      ...providers.keys.whereType<String>(),
  };
  final target = _availableName(_ordinary, names);
  final name = _availableName(_smart, names);
  config['proxy-groups'] = [
    {
      'name': target,
      'type': 'select',
      'proxies': [name, _exit],
    },
    _smartGroup(name, proxies, byName, null),
    ...groups,
  ];
  config['rules'] = _routedRules(rules, _exit, target);
}

Map<String, dynamic> _smartGroup(
  String name,
  Map<String, Map> proxies,
  Map<String, Map> groups,
  Map? template,
) {
  final front = _fields(groups[_front]);
  final original = _fields(template);
  final excludedTypes = {
    'Direct',
    'Compatible',
    'Pass',
    'PassRule',
    'Rematch',
    'Dns',
    'Reject',
    'RejectDrop',
    for (final group in [front, original])
      if (group['exclude-type'] case final String value) ...value.split('|'),
  };
  final blocked = {
    for (final type in excludedTypes) type.toLowerCase().replaceAll('-', ''),
  };
  final excludedFilters = {
    for (final group in [front, original])
      if (group['exclude-filter'] case final String value when value.isNotEmpty)
        ...value.split('`'),
  };
  // Concord's filter only applies to expanded nodes. Keep it effective on
  // the explicit list using the same native regex engine and alternatives.
  if (original['filter'] case final String filter when filter.isNotEmpty) {
    final alternatives = filter.split('`').map((part) => '(?:$part)').join('|');
    excludedFilters.add('\\A(?![\\s\\S]*(?:$alternatives))');
  }
  final residential = _members(_fields(groups[_residential])).toSet();
  final allowed = original['proxies'] is List
      ? _members(original).toSet()
      : null;
  final candidates = <String>{};
  for (final member in _members(front)) {
    final proxy = _fields(proxies[member]);
    final type = proxy['type'];
    if (type is! String ||
        type.isEmpty ||
        blocked.contains(type.toLowerCase().replaceAll('-', '')) ||
        member.toUpperCase() == 'DIRECT' ||
        groups.containsKey(member) ||
        residential.contains(member) ||
        allowed != null && !allowed.contains(member) ||
        (proxy['dialer-proxy'] ?? '') != '' ||
        (proxy['dialer_proxy'] ?? '') != '') {
      continue;
    }
    candidates.add(member);
  }

  return {
      'name': name,
      'type': 'smart',
      'url': 'https://www.gstatic.com/generate_204',
      'interval': 300,
      'tolerance': 50,
      ...original,
      'proxies': candidates.isEmpty ? ['REJECT'] : candidates.toList(),
      'empty-fallback': 'REJECT',
      'exclude-type': excludedTypes.join('|'),
      if (excludedFilters.isNotEmpty)
        'exclude-filter': excludedFilters.join('`'),
    }
    ..remove('include-all')
    ..remove('include-all-proxies')
    ..remove('include-all-providers')
    ..remove('use')
    ..remove('use-position')
    ..remove('filter');
}
