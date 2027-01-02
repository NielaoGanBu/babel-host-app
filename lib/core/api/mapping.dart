import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart' as models;
import 'package:fl_clash/models/models.dart'
    show
        CoreMemoryStats,
        ConnectionFailure,
        Delay,
        DnsQuery,
        ExternalProvider,
        Log,
        Metadata,
        SubscriptionInfo,
        TrackerInfo,
        Traffic;

import 'core_api.dart';
import 'dto.dart';

Traffic trafficOf(int up, int down) => Traffic(up: up, down: down);

Delay delayOf(DelayResult result) =>
    Delay(name: result.name, url: result.url, value: result.value);

CoreMemoryStats memoryOf(CoreStats stats) => CoreMemoryStats(
  rss: stats.rss,
  heapInuse: stats.nativeHeapInUseBytes ?? 0,
  heapIdle: stats.sharedIdleBytes ?? 0,
  runtimeOther: stats.goBytes ?? 0,
);

Log logOf(LogEntry entry) => Log(
  logLevel: LogLevel.values.firstWhere(
    (level) => level.name == entry.level,
    orElse: () => LogLevel.info,
  ),
  payload: entry.text,
  dateTime: DateTime.fromMillisecondsSinceEpoch(entry.time).showFull,
);

DnsQuery dnsQueryOf(DnsEntry entry) => DnsQuery(
  domain: entry.domain,
  type: entry.type,
  initiator: DnsQueryInitiator.values
      .where((value) => value.name == entry.initiator)
      .firstOrNull,
  upstream: entry.upstream,
  cached: entry.cached,
  answers: entry.answers,
  rcode: entry.rcode,
  error: entry.error,
  delay: entry.delay,
  time: DateTime.fromMillisecondsSinceEpoch(entry.time),
);

String _dnsModeName(DnsMode mode) => switch (mode) {
  DnsMode.fakeIp => 'fake-ip',
  DnsMode.redirHost => 'redir-host',
  _ => mode.name,
};

DnsMode? _dnsModeOf(String? name) =>
    DnsMode.values.where((mode) => _dnsModeName(mode) == name).firstOrNull;

TrackerInfo trackerOf(ConnectionInfo info) => TrackerInfo(
  id: info.id.toString(),
  upload: info.upload,
  download: info.download,
  start: DateTime.fromMillisecondsSinceEpoch(info.start),
  metadata: Metadata(
    uid: info.uid ?? 0,
    network: info.network,
    sourceIP: info.sourceIp,
    sourcePort: '${info.sourcePort}',
    destinationIP: info.destinationIp ?? '',
    destinationPort: '${info.destinationPort}',
    host: info.host ?? '',
    dnsMode: _dnsModeOf(info.dnsMode),
    process: info.process ?? '',
    processPath: info.processPath ?? '',
    remoteDestination: info.remoteDestination ?? '',
    sourceGeoIP: info.sourceGeoIp ?? const [],
    destinationGeoIP: info.destinationGeoIp ?? const [],
    destinationIPASN: info.destinationAsn ?? '',
    sourceIPASN: info.sourceAsn ?? '',
    specialRules: info.specialRules ?? '',
    specialProxy: info.specialProxy ?? '',
    mitm: info.mitm,
    mitmRefused: info.mitmRefused,
  ),
  chains: info.chains,
  providerChains: info.providerChains,
  rule: info.rule,
  rulePayload: info.rulePayload,
  failure: switch (info.failure) {
    final failure? => ConnectionFailure(
      kind: failure.kind,
      message: failure.message,
    ),
    null => null,
  },
);

ExternalProvider providerOf(ProviderInfo info) => ExternalProvider(
  name: info.name,
  type: info.type == ProviderKindDto.rule ? 'Rule' : 'Proxy',
  path: info.path,
  count: info.count,
  subscriptionInfo: switch (info.subscriptionInfo) {
    final subscription? => SubscriptionInfo(
      upload: subscription.upload,
      download: subscription.download,
      total: subscription.total,
      expire: subscription.expire,
    ),
    null => null,
  },
  vehicleType: info.vehicleType,
  updateAt: DateTime.fromMillisecondsSinceEpoch(info.updatedAt ?? 0),
);

models.RouteSnapshot routeSnapshotOf(RouteStampDto stamp) =>
    models.RouteSnapshot(coreEpoch: stamp.epoch, routeVersion: stamp.version);

models.OutboundIpResult outboundIpResultOf(OutboundIp result) =>
    models.OutboundIpResult(
      url: result.url,
      body: result.body,
      delay: result.delay,
      chains: result.chains,
      error: result.error,
      coreEpoch: result.stamp.epoch,
      routeVersion: result.stamp.version,
    );

models.ServiceCheckItem serviceCheckItemOf(ServiceItem item) =>
    models.ServiceCheckItem(
      name: item.name,
      status: item.status,
      region: item.region,
      delay: item.delay,
      chains: item.chains,
      checkedAt: item.checkedAt,
      coreEpoch: item.stamp.epoch,
      routeVersion: item.stamp.version,
    );

CoreOptionsArg coreOptionsArgOf(models.CoreOptions options) => CoreOptionsArg(
  testUrl: options.testUrl,
  skipCertVerify: options.skipCertVerify,
  delayTestTimeout: options.delayTestTimeout,
  mitmCapture: options.mitmCapture,
);
