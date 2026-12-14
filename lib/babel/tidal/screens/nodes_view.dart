import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/inherited.dart' show sheetScrollController;
import 'package:prism_ui/prism_list.dart';

import '../state.dart';
import '../ui/fields.dart';
import '../ui/icons.dart';
import '../ui/overlays.dart';
import '../ui/primitives.dart';
import '../ui/tokens.dart';
import '../ui/typography.dart';
import 'regions.dart';

String _typeLabel(AppLocalizations l, GroupType type) => switch (type) {
  GroupType.Selector => l.tidalManual,
  GroupType.URLTest => l.tidalAuto,
  GroupType.Fallback => l.tidalFallback,
  GroupType.LoadBalance => l.tidalBalance,
  GroupType.Relay => l.tidalRelay,
};

class TidalNodesView extends ConsumerStatefulWidget {
  const TidalNodesView({super.key, this.initialGroupName, this.panel = false});
  final String? initialGroupName;
  final bool panel;

  @override
  ConsumerState<TidalNodesView> createState() => _TidalNodesViewState();
}

class _TidalNodesViewState extends ConsumerState<TidalNodesView> {
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _search.text = ref.read(queryProvider(QueryTag.proxies));
    _search.addListener(_searchChanged);
  }

  final _focus = FocusNode();
  late String? _target = widget.initialGroupName;
  String? _region;
  VoidCallback? _dismiss;

  @override
  void dispose() {
    _dismiss?.call();
    _search.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _searchChanged() {
    final query = _search.text.trim();
    final provider = queryProvider(QueryTag.proxies);
    if (ref.read(provider) == query) return;
    _region = null;
    ref.read(provider.notifier).value = query;
  }

  void _show(String name, {bool reset = false}) {
    if (reset) _search.clear();
    _focus.unfocus();
    setState(() {
      _target = name;
      _region = null;
    });
    ref.read(proxiesActionProvider.notifier).updateCurrentGroupName(name);
  }

  Future<void> _overview(String? current) async {
    final l = context.appLocalizations;
    final name = await TidalSheet.show<String>(
      context,
      title: l.tidalAllGroups,
      closeLabel: l.close,
      scrollable: false,
      builder: (context) => Consumer(
        builder: (context, ref, _) => _GroupStrip(
          groups: ref.watch(visibleGroupsStateProvider).value,
          current: current,
          vertical: true,
          onSelect: (name) => Navigator.pop(context, name),
        ),
      ),
    );
    if (mounted &&
        name != null &&
        ref.read(visibleGroupsStateProvider).value.getGroup(name) != null) {
      _show(name, reset: true);
    }
  }

  void _select(Group group, String name, {bool toggle = true}) {
    final computed = group.type.isComputedSelected;
    if (!computed && group.type != GroupType.Selector) {
      final l = context.appLocalizations;
      _dismiss?.call();
      _dismiss = TidalToast.show(
        context,
        message: l.notSelectedTip,
        action: l.close,
        onAction: () {},
      );
      return;
    }
    final clear =
        computed && toggle && ref.read(proxyNameProvider(group.name)) == name;
    ref
        .read(proxiesActionProvider.notifier)
        .changeProxyDebounce(group.name, clear ? '' : name);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.tidal;
    final l = context.appLocalizations;
    final direct = ref.watch(tidalModeProvider) == Mode.direct;
    final visible = ref.watch(visibleGroupsStateProvider).value;
    final groups = ref.watch(tidalNodeGroupsProvider);
    if (direct || visible.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(22),
          child: Column(
            spacing: 18,
            children: [
              TidalIcon(
                direct ? TidalGlyph.direct : TidalGlyph.globe,
                color: c.muted,
                size: 38,
              ),
              Text(
                direct ? l.tidalDirectEmpty : l.proxyGroupEmpty,
                textAlign: TextAlign.center,
                style: TidalType.body.copyWith(color: c.muted),
              ),
              if (direct)
                TidalChip(
                  label: l.tidalSmart,
                  selected: true,
                  glyph: TidalGlyph.rule,
                  onPressed: () => ref
                      .read(setupActionProvider.notifier)
                      .changeMode(Mode.rule),
                ),
            ],
          ),
        ),
      );
    }
    final profileName = ref.watch(
      currentProfileProvider.select((p) => p?.currentGroupName),
    );
    final group =
        groups.getGroup(_target ?? profileName ?? '') ?? groups.firstOrNull;
    final wide =
        !widget.panel && MediaQuery.sizeOf(context).width >= TidalSpace.desktop;
    final strip = _GroupStrip(
      groups: groups,
      current: group?.name,
      vertical: wide,
      onSelect: _show,
    );
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Row(
          children: [
            Expanded(
              child: TidalTextField(
                controller: _search,
                focusNode: _focus,
                hint: l.search,
                glyph: TidalGlyph.search,
                clearLabel: l.clearSearch,
              ),
            ),
            if (visible.length > 1)
              TidalIconButton(
                glyph: TidalGlyph.filter,
                tooltip: l.tidalAllGroups,
                color: c.blue,
                onPressed: () => _overview(group?.name),
              ),
          ],
        ),
        if (!wide && group != null)
          SizedBox(
            height: MediaQuery.textScalerOf(context).scale(44) + 22,
            child: strip,
          ),
        Expanded(
          child: group == null
              ? Center(
                  child: Text(
                    l.noSearchResults,
                    style: TidalType.body.copyWith(color: c.muted),
                  ),
                )
              : _Choices(
                  key: ValueKey(group.name),
                  group: group,
                  region: _region,
                  onRegion: (region) => setState(() => _region = region),
                  onSelect: (name) => _select(group, name),
                  onFastest: (name) => _select(group, name, toggle: false),
                  onOpen: (name) => _show(name, reset: true),
                ),
        ),
      ],
    );
    return Padding(
      padding: widget.panel
          ? EdgeInsets.zero
          : const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: wide
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 20,
              children: [
                SizedBox(
                  width: 256,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 14,
                    children: [
                      Text(
                        l.tidalAllGroups,
                        style: TidalType.title.copyWith(color: c.ink),
                      ),
                      Expanded(child: strip),
                    ],
                  ),
                ),
                Expanded(child: content),
              ],
            )
          : content,
    );
  }
}

class _GroupStrip extends StatefulWidget {
  const _GroupStrip({
    required this.groups,
    required this.current,
    required this.vertical,
    required this.onSelect,
  });
  final List<Group> groups;
  final String? current;
  final bool vertical;
  final ValueChanged<String> onSelect;
  @override
  State<_GroupStrip> createState() => _GroupStripState();
}

class _GroupStripState extends State<_GroupStrip> {
  late final _scroll = sheetScrollController(context);
  (int, double, bool)? _last;
  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final extent = widget.vertical
        ? MediaQuery.textScalerOf(context).scale(44) + 28
        : 178.0;
    final index = widget.groups.indexWhere((g) => g.name == widget.current);
    final location = (index, extent, widget.vertical);
    if (index >= 0 && _last != location) {
      _last = location;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_scroll.hasClients || location != _last) return;
        final position = _scroll.position;
        final start = extent * index;
        if (start < position.pixels ||
            start + extent > position.pixels + position.viewportDimension) {
          _scroll.jumpTo(
            (start - (position.viewportDimension - extent) / 2).clamp(
              0.0,
              position.maxScrollExtent,
            ),
          );
        }
      });
    }
    return PrismListView(
      controller: _scroll,
      scrollDirection: widget.vertical ? Axis.vertical : Axis.horizontal,
      itemExtent: extent,
      itemCount: widget.groups.length,
      itemBuilder: (context, i) {
        final group = widget.groups[i];
        final c = context.tidal;
        final active = group.name == widget.current;
        return Padding(
          padding: const EdgeInsets.all(3),
          child: TidalPressable(
            selected: active,
            onPressed: () => widget.onSelect(group.name),
            child: DecoratedBox(
              decoration: ShapeDecoration(
                shape: TidalRadius.shape(TidalRadius.control),
                color: active ? c.active : c.fill,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 3,
                  children: [
                    Text(
                      group.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TidalType.body.copyWith(
                        color: active ? c.blue : c.ink,
                      ),
                    ),
                    Row(
                      spacing: 6,
                      children: [
                        Flexible(
                          child: Text(
                            _typeLabel(context.appLocalizations, group.type),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TidalType.label.copyWith(color: c.violet),
                          ),
                        ),
                        Expanded(
                          child: Consumer(
                            builder: (context, ref, _) {
                              final now = ref.watch(
                                selectedProxyNameProvider(group.name),
                              );
                              return Text(
                                now == null || now.isEmpty
                                    ? '× ${group.all.length}'
                                    : now,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TidalType.label.copyWith(color: c.muted),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Choices extends ConsumerWidget {
  const _Choices({
    super.key,
    required this.group,
    required this.region,
    required this.onRegion,
    required this.onOpen,
    required this.onSelect,
    required this.onFastest,
  });
  final Group group;
  final String? region;
  final ValueChanged<String?> onRegion;
  final ValueChanged<String> onOpen, onSelect, onFastest;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.appLocalizations;
    final c = context.tidal;
    final full =
        ref.watch(
          currentGroupsStateProvider.select(
            (s) => s.value.getGroup(group.name),
          ),
        ) ??
        group;
    final regions = regionsFor(full);
    final filter = regions.contains(region) ? region : null;
    final choices = filter == null
        ? group.all
        : group.all.where((p) => nodeRegion(p) == filter).toList();
    final pinned =
        group.type.isComputedSelected &&
        ref.watch(
          proxyNameProvider(group.name).select((v) => v?.isNotEmpty ?? false),
        );
    return PrismListView(
      key: ValueKey((
        group.name,
        filter,
        ref.watch(queryProvider(QueryTag.proxies)),
      )),
      padding: const EdgeInsets.only(bottom: 24),
      estimatedItemExtent: 74,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemCount: choices.length + 2,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (regions.isNotEmpty)
                SingleChildScrollView(
                  key: const ValueKey('regions'),
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    spacing: 5,
                    children: [
                      for (final code in <String?>[null, ...regions])
                        TidalChip(
                          label: code ?? l.tidalAll,
                          selected: filter == code,
                          onPressed: () => onRegion(code),
                        ),
                    ],
                  ),
                ),
              _Tools(group: group),
              if (pinned)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TidalChip(
                    glyph: TidalGlyph.pin,
                    label: l.tidalResetPin,
                    selected: true,
                    tone: c.violet,
                    onPressed: () => onSelect(''),
                  ),
                ),
            ],
          );
        }
        if (index == 1) {
          if (choices.isEmpty) {
            return Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                l.noSearchResults,
                style: TidalType.body.copyWith(color: c.muted),
              ),
            );
          }
          if (group.type != GroupType.Selector &&
              !group.type.isComputedSelected) {
            return const SizedBox.shrink();
          }
          return _Fastest(group: group, choices: choices, onSelect: onFastest);
        }
        final proxy = choices[index - 2];
        return _NodeRow(
          group: group,
          proxy: proxy,
          onOpen: () => onOpen(proxy.name),
          onSelect: () => onSelect(proxy.name),
        );
      },
    );
  }
}

class _Tools extends ConsumerWidget {
  const _Tools({required this.group});
  final Group group;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.appLocalizations;
    final c = context.tidal;
    final style = ref.watch(proxiesStyleSettingProvider);
    final testing = ref.watch(
      delayTestingGroupsProvider.select((s) => s.contains(group.name)),
    );
    final sorted = style.sortType == ProxiesSortType.delay;
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        TidalChip(
          label: sorted ? l.tidalLatency : l.tidalDefault,
          glyph: TidalGlyph.swap,
          selected: sorted,
          onPressed: () => ref
              .read(proxiesStyleSettingProvider.notifier)
              .update(
                (s) => s.copyWith(
                  sortType: sorted
                      ? ProxiesSortType.none
                      : ProxiesSortType.delay,
                ),
              ),
        ),
        TidalChip(
          label: l.tidalHide,
          glyph: style.hideTimeoutProxies
              ? TidalGlyph.check
              : TidalGlyph.filter,
          selected: style.hideTimeoutProxies,
          onPressed: () => ref
              .read(proxiesStyleSettingProvider.notifier)
              .update(
                (s) => s.copyWith(hideTimeoutProxies: !s.hideTimeoutProxies),
              ),
        ),
        TidalChip(
          label: testing ? l.cancel : l.tidalTest,
          glyph: testing ? TidalGlyph.close : TidalGlyph.speed,
          selected: true,
          tone: testing ? c.failure : c.blue,
          onPressed: () {
            final actions = ref.read(proxiesActionProvider.notifier);
            if (testing) {
              actions.cancelDelayTests();
            } else {
              actions.delayTestPageGroup(group.name);
            }
          },
        ),
      ],
    );
  }
}

class _Fastest extends ConsumerWidget {
  const _Fastest({
    required this.group,
    required this.choices,
    required this.onSelect,
  });
  final Group group;
  final List<Proxy> choices;
  final ValueChanged<String> onSelect;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final url = ref.watch(realTestUrlProvider(group.testUrl));
    final targets = <({String label, String name, String url})>[];
    for (final item in choices) {
      if (isBuiltin(item.name)) continue;
      final real = isNodeGroup(item)
          ? ref.watch(realSelectedProxyStateProvider(item.name))
          : null;
      final name = real?.proxyName ?? item.name;
      if (isBuiltin(name) || name.isEmpty) continue;
      targets.add((
        label: item.name,
        name: name,
        url: real?.testUrl.takeFirstValid([url]) ?? url,
      ));
    }
    final best = ref.watch(
      delayDataSourceProvider.select((delays) {
        (String, int)? fastest;
        for (final target in targets) {
          final delay = delays[target.url]?[target.name];
          if (delay != null &&
              delay > 0 &&
              (fastest == null || delay < fastest.$2)) {
            fastest = (target.label, delay);
          }
        }
        return fastest;
      }),
    );
    if (best == null) return const SizedBox.shrink();
    final c = context.tidal;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: TidalPressable(
        onPressed: () => onSelect(best.$1),
        child: DecoratedBox(
          decoration: ShapeDecoration(
            shape: TidalRadius.shape(TidalRadius.control),
            color: c.active,
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              spacing: 10,
              children: [
                TidalIcon(TidalGlyph.speed, color: c.blue),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.appLocalizations.tidalFastest,
                        style: TidalType.body.copyWith(color: c.blue),
                      ),
                      Text(
                        best.$1,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TidalType.caption.copyWith(color: c.muted),
                      ),
                    ],
                  ),
                ),
                Text(
                  '${best.$2} ms',
                  style: TidalType.digits.copyWith(color: c.mint),
                ),
                TidalIcon(TidalGlyph.right, color: c.blue, size: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NodeRow extends ConsumerWidget {
  const _NodeRow({
    required this.group,
    required this.proxy,
    required this.onOpen,
    required this.onSelect,
  });
  final Group group;
  final Proxy proxy;
  final VoidCallback onOpen, onSelect;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.appLocalizations;
    final c = context.tidal;
    final name = proxy.name;
    final selected = ref.watch(
      selectedProxyNameProvider(group.name).select((v) => v == name),
    );
    final pinned =
        group.type.isComputedSelected &&
        ref.watch(proxyNameProvider(group.name).select((v) => v == name));
    final nested = isNodeGroup(proxy);
    final region = nodeRegion(proxy);
    final target = nested
        ? ref.watch(
            realSelectedProxyStateProvider(name).select((s) => s.proxyName),
          )
        : name;
    final exit = switch (target) {
      'DIRECT' => l.direct,
      'REJECT' || 'REJECT-DROP' => l.tidalReject,
      'PASS' => l.tidalPass,
      _ => null,
    };
    final jump =
        nested &&
        ref.watch(
          visibleGroupsStateProvider.select(
            (s) => s.value.getGroup(name) != null,
          ),
        );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: TidalPressable(
        selected: selected,
        onPressed: onSelect,
        child: DecoratedBox(
          decoration: ShapeDecoration(
            shape: TidalRadius.shape(TidalRadius.control),
            color: selected ? c.mint.withValues(alpha: .10) : c.base,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 9, 6, 9),
            child: Row(
              spacing: 7,
              children: [
                if (region != null)
                  TidalBadge(region)
                else
                  TidalIcon(
                    nested
                        ? TidalGlyph.rule
                        : exit == null
                        ? TidalGlyph.globe
                        : TidalGlyph.shield,
                    color: nested ? c.violet : c.muted,
                  ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 3,
                    children: [
                      Text(
                        name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TidalType.body.copyWith(color: c.ink),
                      ),
                      Text(
                        nested
                            ? '${l.tidalGroup} · ${exit ?? target}'
                            : exit ?? proxy.type,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TidalType.label.copyWith(
                          color: nested ? c.violet : c.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                if (pinned)
                  Semantics(
                    label: l.preferred,
                    child: TidalIcon(TidalGlyph.pin, color: c.violet, size: 17),
                  ),
                if (selected)
                  Semantics(
                    label: l.tidalCurrent,
                    child: TidalIcon(TidalGlyph.check, color: c.mint, size: 20),
                  ),
                if (exit == null) _Delay(proxy: proxy, url: group.testUrl),
                if (jump)
                  TidalIconButton(
                    glyph: TidalGlyph.right,
                    tooltip: '${l.tidalGroup} · $name',
                    onPressed: onOpen,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Delay extends ConsumerWidget {
  const _Delay({required this.proxy, required this.url});
  final Proxy proxy;
  final String? url;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final delay = ref.watch(delayProvider(proxyName: proxy.name, testUrl: url));
    final testing =
        ref.watch(
          delayTestPhaseProvider(proxyName: proxy.name, testUrl: url),
        ) !=
        null;
    final c = context.tidal;
    final l = context.appLocalizations;
    return TidalPressable(
      label: l.delayTest,
      onPressed: testing
          ? null
          : () => ref
                .read(proxiesActionProvider.notifier)
                .proxyDelayTest(proxy, url),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minWidth: 46,
          minHeight: 44,
          maxWidth: 96,
        ),
        child: Center(
          widthFactor: 1,
          child: testing
              ? const TidalSpinner(size: 16)
              : delay == null
              ? TidalIcon(TidalGlyph.speed, color: c.muted)
              : TidalBadge(
                  delay > 0 ? '$delay ms' : delayFailureText(delay, l),
                  color: delay <= 0
                      ? c.failure
                      : delay < 175
                      ? c.mint
                      : c.warning,
                ),
        ),
      ),
    );
  }
}
