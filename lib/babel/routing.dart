const neteaseMailMasterPackage = 'com.netease.mail';

typedef BabelAndroidRouting = ({
  Map<String, dynamic> outbounds,
  String? initialExit,
});

const _redditDomains = [
  'reddit.com',
  'redd.it',
  'redditmedia.com',
  'redditstatic.com',
  'redditspace.com',
  'reddit.app.link',
  'reddit.map.fastly.net',
];

const _mailHosts = ['imap.163.com', 'pop.163.com', 'smtp.163.com'];

void applyBabelAndroidRouting(
  Map<dynamic, dynamic> config,
  BabelAndroidRouting routing,
) {
  final (:outbounds, :initialExit) = routing;
  final names = <String>{
    for (final key in ['proxies', 'proxy-groups'])
      if (outbounds[key] case final List entries)
        for (final entry in entries)
          if (entry case {'name': final String name}) name,
    if (config['proxy-providers'] case final Map providers)
      ...providers.keys.whereType<String>(),
  };
  var reddit = 'Reddit';
  for (var n = 2; names.contains(reddit); n++) {
    reddit = 'Reddit ($n)';
  }

  config['proxy-groups'] = [
    if (config['proxy-groups'] case final List groups) ...groups,
    {
      'name': reddit,
      'type': 'select',
      'include-all': true,
      'default-selected': ?initialExit,
      'exclude-type':
          'Direct|Compatible|Pass|PassRule|Rematch|Dns|Reject|RejectDrop',
      'empty-fallback': 'REJECT',
    },
  ];
  config['rules'] = [
    for (final match in [
      'PROCESS-NAME,com.reddit.frontpage',
      for (final domain in _redditDomains) 'DOMAIN-SUFFIX,$domain',
    ]) ...[
      '$match,$reddit',
      // Keep UDP from falling through when the selected exit only carries TCP.
      '$match,REJECT',
    ],
    'PROCESS-NAME,$neteaseMailMasterPackage,DIRECT',
    ...config['rules'] as List,
  ];

  final dns = config['dns'] as Map;
  final policy = dns['nameserver-policy'];
  dns['nameserver-policy'] = {
    for (final domain in _redditDomains)
      '+.$domain': ['https://1.1.1.1/dns-query#$reddit'],
    if (policy is Map) ...policy,
  };
  if (dns['enhanced-mode'] != 'fake-ip') return;
  final filters = List<String>.from(dns['fake-ip-filter'] ?? const []);
  dns['fake-ip-filter'] = switch (dns['fake-ip-filter-mode']) {
    'rule' => [
      for (final domain in _redditDomains) 'DOMAIN-SUFFIX,$domain,fake-ip',
      for (final host in _mailHosts) 'DOMAIN,$host,real-ip',
      ...filters,
    ],
    'whitelist' => {
      ...filters.where((item) => !_mailHosts.contains(item)),
      for (final domain in _redditDomains) '+.$domain',
    }.toList(),
    _ => {...filters, ..._mailHosts}.toList(),
  };
}
