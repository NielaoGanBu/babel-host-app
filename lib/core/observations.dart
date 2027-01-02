part of 'interface.dart';

ProxiesData proxiesOf(ProxiesReset snapshot) {
  final groups = snapshot.groups;
  return ProxiesData(
    all: groups.order,
    proxies: {
      for (final node in groups.nodes)
        node.name: {
          'name': node.name,
          'type': node.type,
          'provider-name': ?node.provider,
        },
      for (final group in groups.groups)
        group.name: {
          'name': group.name,
          // Keep Smart native information beside the compatibility type. The
          // existing GroupType value still drives the established display and
          // computed-selection behavior.
          'isSmart': group.type.toLowerCase() == 'smart',
          'type': group.type.toLowerCase() == 'smart'
              ? GroupType.URLTest.name
              : GroupType.parse(group.type).name,
          'now': group.now,
          'fixed': group.fixed,
          'all': group.all,
          'hidden': group.hidden,
          'testUrl': group.testUrl.isEmpty ? null : group.testUrl,
          'icon': group.icon,
        },
    },
  );
}

void _send(CoreEventType type, dynamic data) =>
    coreEventManager.sendEvent(CoreEvent(type: type, data: data));

class _Observations {
  _Observations(this.api);
  final CoreApi api;
  final open = <int, TrackerInfo>{};
  final _sessions = <StreamSubscription<Object?>>[];
  StreamSubscription<List<LogEntry>>? _logs;
  final _samples = <bool, TrafficSample>{};
  final _traffic = <bool, StreamSubscription<TrafficSample>>{};
  StreamSubscription<RouteStampDto>? _route;
  Completer<RouteSnapshot>? _firstRoute;
  RouteSnapshot? _stamp;
  bool _watchRoute = false;

  void connect() {
    final logging = _logs != null;
    unawaited(close());
    if (logging) startLog();
    if (_watchRoute) _subscribeRoute();
    _sessions.addAll([
      api.watchEvents(delays: true).listen(_events, onError: _failure),
      api
          .watchConnections(maxBatchMs: 250)
          .listen(_connections, onError: _failure),
      api.watchDns().listen((batch) {
        for (final entry in batch.entries) {
          _send(CoreEventType.dns, dnsQueryOf(entry).toJson());
        }
      }, onError: _failure),
    ]);
  }

  void _failure(Object error) {
    commonPrint.log(
      'Concord watch: $error',
      logLevel: coreFailureLogLevel(error),
    );
  }

  Future<void> close() {
    final pending = [
      for (final watch in _sessions) watch.cancel(),
      for (final watch in _traffic.values) watch.cancel(),
      if (_route != null) _route!.cancel(),
      stopLog(),
    ];
    _sessions.clear();
    _samples.clear();
    _traffic.clear();
    _clearRoute();
    open.clear();
    return Future.wait(pending);
  }

  void startLog() {
    _logs ??= api.watchLogs().listen((entries) {
      for (final entry in entries) {
        _send(CoreEventType.log, logOf(entry).toJson());
      }
    }, onError: _failure);
  }

  Future<void> stopLog() async {
    final pending = _logs?.cancel();
    _logs = null;
    await pending;
  }

  Future<TrafficSample> traffic(bool onlyProxy) async {
    _traffic.putIfAbsent(
      onlyProxy,
      () => api
          .watchTraffic(onlyProxy: onlyProxy)
          .listen((sample) => _samples[onlyProxy] = sample, onError: _failure),
    );
    return _samples[onlyProxy] ??
        const TrafficSample(up: 0, down: 0, totalUp: 0, totalDown: 0);
  }

  void _clearRoute() {
    final pending = _firstRoute;
    if (pending != null && !pending.isCompleted) {
      pending.complete(const RouteSnapshot());
    }
    _firstRoute = null;
    _route = null;
    _stamp = null;
  }

  void _subscribeRoute() {
    if (_route != null) return;
    final first = _firstRoute = Completer<RouteSnapshot>();
    _route = api.watchRoute().listen(
      (stamp) {
        _stamp = routeSnapshotOf(stamp);
        if (!first.isCompleted) first.complete(_stamp);
        _send(CoreEventType.routeChanged, _stamp!.toJson());
      },
      onError: (Object error) {
        if (!first.isCompleted) first.complete(const RouteSnapshot());
        _failure(error);
      },
      onDone: () {
        if (!first.isCompleted) first.complete(const RouteSnapshot());
      },
    );
  }

  Future<RouteSnapshot> watchRoute(bool watch) async {
    _watchRoute = watch;
    if (!watch) {
      final previous = _route;
      _clearRoute();
      await previous?.cancel();
      return const RouteSnapshot();
    }
    _subscribeRoute();
    return _stamp ?? await _firstRoute!.future;
  }

  void _events(List<CoreEventDto> events) {
    for (final event in events) {
      switch (event) {
        case ResourceUpdateEvent(
          :final kind,
          :final name,
          :final phase,
          :final error,
        ):
          if (kind == ResourceKind.geo) {
            _send(CoreEventType.geoUpdate, <String, dynamic>{
              'type': name,
              'updating': phase == ResourcePhase.updating,
              'skipped': phase == ResourcePhase.unchanged,
              if (error.isNotEmpty) 'error': error,
            });
          } else if (phase == ResourcePhase.updated) {
            _send(CoreEventType.loaded, name);
          }
        case DelayEvent(:final result):
          _send(CoreEventType.delay, delayOf(result).toJson());
        case DialerLoopEvent(:final name):
          _send(CoreEventType.dialerLoop, name);
        default:
          break;
      }
    }
  }

  void _connections(ConnectionUpdate update) {
    final counters = <Map<String, dynamic>>[];
    void put(ConnectionInfo info) {
      final tracker = trackerOf(info);
      if (!open.containsKey(info.id)) {
        _send(CoreEventType.request, tracker);
      }
      open[info.id] = tracker;
    }

    switch (update) {
      case ConnectionsReset(:final snapshot):
        final ids = snapshot.connections.map((item) => item.id).toSet();
        open.removeWhere((id, _) => !ids.contains(id));
        snapshot.connections.forEach(put);
      case ConnectionsChanged(:final delta):
        delta.opened.forEach(put);
        for (final counter in delta.counters) {
          final current = open[counter.id];
          if (current == null) continue;
          open[counter.id] = current.copyWith(
            upload: counter.upload,
            download: counter.download,
          );
          counters.add({
            'id': current.id,
            'upload': counter.upload,
            'download': counter.download,
          });
        }
        for (final id in delta.closed) {
          open.remove(id);
        }
    }
    if (counters.isNotEmpty) _send(CoreEventType.requestTraffic, counters);
  }
}
