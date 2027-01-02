import 'dart:async';
import 'dart:math' as math;

import 'package:fl_clash/common/context.dart';
import 'package:fl_clash/common/datetime.dart';
import 'package:fl_clash/common/num.dart';
import 'package:fl_clash/common/search.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/inherited.dart' show PageActivityScope;
import 'package:prism_ui/prism_list.dart';
import 'package:prism_ui/route_motion_hold.dart' show whenNothingAnimates;

import '../desk.dart';
import '../ui/fields.dart';
import '../ui/glass_dock.dart';
import '../ui/icons.dart';
import '../ui/overlays.dart';
import '../ui/primitives.dart';
import '../ui/tokens.dart';
import '../ui/typography.dart';

enum _Path {
  all,
  proxy,
  direct,
  blocked;

  static _Path of(TrackerInfo info) => switch (info.chains.firstOrNull) {
    'REJECT' || 'REJECT-DROP' => blocked,
    'DIRECT' || 'PASS' => direct,
    _ => proxy,
  };
  String label(AppLocalizations l) => switch (this) {
    all => l.tidalAll,
    proxy => l.tidalProxied,
    direct => l.direct,
    blocked => l.tidalBlocked,
  };
  Color color(TidalColors c) => switch (this) {
    all || proxy => c.accent,
    direct => c.mint,
    blocked => c.failure,
  };
}

typedef _FilterInput = ({
  List<TrackerInfo> items,
  String query,
  _Path path,
  String? protocol,
});
List<int> _filter(_FilterInput input) {
  final query = SearchQuery(input.query);
  final matches = <int>[];
  for (var i = 0; i < input.items.length; i++) {
    final item = input.items[i];
    if (input.path != _Path.all && _Path.of(item) != input.path) continue;
    if (input.protocol != null &&
        item.metadata.network.toUpperCase() != input.protocol) {
      continue;
    }
    if (query.isEmpty || query.matches(item.searchFields)) matches.add(i);
  }
  return matches;
}

class TidalRecordsView extends ConsumerStatefulWidget {
  const TidalRecordsView({super.key, this.connectionsReader});
  final Future<List<TrackerInfo>> Function()? connectionsReader;
  @override
  ConsumerState<TidalRecordsView> createState() => _TidalRecordsViewState();
}

class _TidalRecordsViewState extends ConsumerState<TidalRecordsView>
    with AutomaticKeepAliveClientMixin {
  final _search = TextEditingController();
  final _focus = FocusNode();
  Timer? _poll, _throttle;
  bool _live = true, _failed = false, _loading = true, _closing = false;
  bool? _active;
  int _readId = 0, _filterId = 0;
  var _path = _Path.all;
  String? _protocol;
  String _query = '';
  List<TrackerInfo> _source = const [], _shown = const [];
  List<int>? _matches;

  @override
  void initState() {
    super.initState();
    _search.addListener(_searchChanged);
    ref.listenManual(requestsProvider.select((s) => s.revision), (_, _) {
      if (_live) return;
      if (_active == false) return;
      _throttle ??= Timer(const Duration(milliseconds: 350), () {
        _throttle = null;
        if (!_live) _recent();
      });
    });
  }

  @override
  bool get wantKeepAlive => true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final active = PageActivityScope.isActiveOf(context);
    if (active == _active) return;
    _active = active;
    if (active) unawaited(_wake());
  }

  /// Reads again on arrival, once the swipe that brought the page has settled.
  Future<void> _wake() async {
    await whenNothingAnimates(besides: _loading ? 1 : 0);
    if (!mounted || _active != true) return;
    if (_live) {
      await _read();
    } else {
      _recent();
    }
  }

  @override
  void dispose() {
    _poll?.cancel();
    _throttle?.cancel();
    _search.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _searchChanged() {
    if (_search.text.trim() == _query) return;
    _query = _search.text.trim();
    _apply();
  }

  void _recent() {
    _source = ref.read(requestsProvider).list;
    _apply();
  }

  void _switch(bool live) {
    if (live == _live) return;
    _poll?.cancel();
    _throttle?.cancel();
    _throttle = null;
    _readId++;
    _filterId++;
    setState(() {
      _live = live;
      _failed = false;
      _loading = true;
      _source = _shown = const [];
      _matches = null;
    });
    if (live) {
      _read();
    } else {
      _recent();
    }
  }

  Future<void> _read() async {
    _poll?.cancel();
    final id = ++_readId;
    try {
      final reader = widget.connectionsReader;
      final data = reader != null
          ? await reader()
          : ref.read(coreStatusProvider) == CoreStatus.connected
          ? await ref.read(coreHandlerProvider).getConnections()
          : <TrackerInfo>[];
      if (!mounted || id != _readId) return;
      _source = data;
      _failed = false;
      await _apply();
    } catch (_) {
      if (mounted && id == _readId) {
        setState(() {
          _failed = true;
          _loading = false;
        });
      }
    } finally {
      if (mounted && _live && id == _readId) {
        _schedule();
      }
    }
  }

  void _schedule() {
    _poll = Timer(const Duration(seconds: 2), () {
      if (_active == true &&
          ModalRoute.isCurrentOf(context) != false &&
          ref.read(appVisibleProvider)) {
        _read();
      } else {
        _schedule();
      }
    });
  }

  Future<void> _apply() async {
    final id = ++_filterId;
    final input = (
      items: _source,
      query: _query,
      path: _path,
      protocol: _protocol,
    );
    List<int>? result;
    if (_query.isNotEmpty || _path != _Path.all || _protocol != null) {
      result = input.items.length > 1500
          ? await compute(_filter, input)
          : _filter(input);
    }
    if (!mounted || id != _filterId) return;
    setState(() {
      _shown = input.items;
      _matches = result;
      _loading = false;
    });
  }

  Future<void> _close([TrackerInfo? item]) async {
    if (_closing || !_live) return;
    final l = context.appLocalizations;
    if (item == null) {
      final confirm = await TidalDialog.confirm(
        context,
        title: l.tidalCloseAll,
        message: l.tidalCloseHint,
        confirmLabel: l.tidalCloseAll,
        cancelLabel: l.cancel,
      );
      if (!mounted || !confirm || !_live) return;
    }
    setState(() => _closing = true);
    try {
      final core = ref.read(coreHandlerProvider);
      if (item == null) {
        await core.closeConnections();
      } else {
        await core.closeConnection(item.id);
      }
      if (mounted && _live) await _read();
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _closing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final c = context.tidal;
    final l = context.appLocalizations;
    final length = _matches?.length ?? _shown.length;
    final desk = TidalDesk.of(context);
    final inset = desk ? TidalDesk.inset(context) : 0.0;
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final roomy =
        desk && MediaQuery.sizeOf(context).width - 2 * inset >= 700 * scale;
    final source = TidalSegmented(
      options: {
        true: (l.tidalLive, TidalGlyph.speed),
        false: (l.tidalRecent, TidalGlyph.history),
      },
      value: _live,
      onChanged: _switch,
    );
    final search = TidalTextField(
      controller: _search,
      focusNode: _focus,
      hint: l.tidalSearchRecords,
      glyph: TidalGlyph.search,
      clearLabel: l.clearSearch,
    );
    final filters = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        spacing: 5,
        children: [
          for (final path in _Path.values)
            TidalChip(
              label: path.label(l),
              selected: path == _path,
              tone: path.color(c),
              onPressed: () {
                setState(() => _path = path);
                _apply();
              },
            ),
          for (final protocol in const ['TCP', 'UDP'])
            TidalChip(
              label: protocol,
              selected: _protocol == protocol,
              onPressed: () {
                setState(
                  () => _protocol = _protocol == protocol ? null : protocol,
                );
                _apply();
              },
            ),
        ],
      ),
    );
    return Padding(
      padding: desk
          ? const EdgeInsets.only(top: 6)
          : EdgeInsets.symmetric(
              horizontal: MediaQuery.sizeOf(context).width >= TidalSpace.desktop
                  ? 28
                  : 16,
            ).copyWith(top: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: inset),
            child: Row(
              children: [
                if (roomy) ...[
                  Text(
                    l.tidalLog,
                    style: TidalType.page.copyWith(color: c.ink),
                  ),
                  const SizedBox(width: 24),
                  SizedBox(width: 232 * math.max(1, scale), child: source),
                  const Spacer(),
                ] else
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        l.tidalLog,
                        style: TidalType.page.copyWith(color: c.ink),
                      ),
                    ),
                  ),
                if (_live) ...[
                  if (_source.isNotEmpty)
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 150),
                      child: TidalChip(
                        label: l.tidalCloseAll,
                        tone: c.failure,
                        selected: true,
                        onPressed: _close,
                      ),
                    ),
                  TidalIconButton(
                    glyph: TidalGlyph.refresh,
                    tooltip: l.retry,
                    onPressed: _read,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: PrismListView(
              key: ValueKey(_live),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.fromLTRB(
                inset,
                0,
                inset,
                TidalGlassDock.clearance(context),
              ),
              estimatedItemExtent: 86,
              itemCount: length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 9,
                    children: [
                      if (roomy)
                        LayoutBuilder(
                          builder: (_, constraints) => Row(
                            spacing: 12,
                            children: [
                              Expanded(child: search),
                              ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxWidth: constraints.maxWidth * .6,
                                ),
                                child: filters,
                              ),
                            ],
                          ),
                        )
                      else ...[
                        source,
                        search,
                        filters,
                      ],
                      if (_failed)
                        TidalBanner(
                          message: l.tidalError,
                          color: c.failure,
                          action: TidalChip(label: l.retry, onPressed: _read),
                        )
                      else if (_loading)
                        const Center(child: TidalSpinner())
                      else if (length == 0)
                        Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            _matches == null ? l.noData : l.noSearchResults,
                            textAlign: TextAlign.center,
                            style: TidalType.body.copyWith(color: c.muted),
                          ),
                        ),
                    ],
                  );
                }
                final n = _live ? index - 1 : length - index;
                final item = _shown[_matches?[n] ?? n];
                return _RecordRow(
                  item: item,
                  columns: roomy,
                  onClose: _live && !_closing ? () => _close(item) : null,
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _RecordRow extends StatelessWidget {
  const _RecordRow({
    required this.item,
    required this.columns,
    required this.onClose,
  });
  final TrackerInfo item;
  final bool columns;
  final VoidCallback? onClose;
  String get _traffic =>
      '↑ ${item.upload.traffic.show}   ↓ ${item.download.traffic.show}';
  void _detail(BuildContext context) {
    final l = context.appLocalizations;
    final c = context.tidal;
    final m = item.metadata;
    final target = [
      m.host,
      m.destinationIP,
      m.remoteDestination,
    ].where((s) => s.isNotEmpty).toSet().join(' · ');
    final values = [
      (l.destination, target),
      (
        l.protocol,
        [
          m.network.toUpperCase(),
          m.destinationPort,
        ].where((v) => v.isNotEmpty).join(' · '),
      ),
      (
        l.process,
        [
          item.progressText,
          m.processPath,
        ].where((s) => s.isNotEmpty).join('\n'),
      ),
      (l.rule, item.ruleText),
      (l.proxyChains, item.chains.reversed.join(' → ')),
      (l.outboundExit, item.chains.firstOrNull ?? ''),
      (l.traffic, _traffic),
      (l.time, item.start.showFull),
    ];
    TidalSheet.show<void>(
      context,
      title: l.details(l.connection),
      closeLabel: l.close,
      builder: (_) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, (label, value)) in values.indexed) ...[
            if (i > 0)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 11),
                child: TidalHairline(),
              ),
            Text(label, style: TidalType.label.copyWith(color: c.muted)),
            const SizedBox(height: 2),
            Text(
              value.isEmpty ? '—' : value,
              style: TidalType.body.copyWith(color: c.ink),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.tidal;
    final l = context.appLocalizations;
    final path = _Path.of(item);
    final badge = TidalBadge(path.label(l), color: path.color(c));
    final scale = MediaQuery.textScalerOf(context);
    Widget cell(double width, String text) => SizedBox(
      width: scale.scale(width),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.end,
        style: TidalType.label.copyWith(
          color: c.muted,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 7),
      child: TidalPressable(
        onPressed: () => _detail(context),
        child: DecoratedBox(
          decoration: ShapeDecoration(
            shape: TidalRadius.shape(TidalRadius.control),
            color: c.card,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
            child: Row(
              spacing: 6,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 4,
                    children: [
                      Text(
                        item.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TidalType.bodyStrong.copyWith(color: c.ink),
                      ),
                      Text(
                        [
                          item.progressText,
                          item.ruleText,
                          ...item.chains.reversed,
                        ].where((s) => s.isNotEmpty).join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TidalType.caption.copyWith(color: c.muted),
                      ),
                      if (!columns)
                        Wrap(
                          spacing: 10,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            badge,
                            Text(
                              '${item.start.showTime.trim()}  ${item.metadata.network.toUpperCase()}',
                              style: TidalType.label.copyWith(color: c.muted),
                            ),
                            Text(
                              _traffic,
                              style: TidalType.label.copyWith(color: c.muted),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
                if (columns) ...[
                  badge,
                  cell(38, item.metadata.network.toUpperCase()),
                  cell(66, item.start.showTime.trim()),
                  cell(76, '↑ ${item.upload.traffic.show}'),
                  cell(76, '↓ ${item.download.traffic.show}'),
                ],
                if (onClose != null)
                  TidalIconButton(
                    glyph: TidalGlyph.close,
                    tooltip: l.closeConnection,
                    onPressed: onClose,
                    color: c.failure,
                  )
                else
                  TidalIcon(TidalGlyph.right, color: c.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
