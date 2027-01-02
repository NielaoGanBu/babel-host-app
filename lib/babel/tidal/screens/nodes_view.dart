import 'dart:math' as math;

import 'package:collection/collection.dart' show lowerBound;
import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/builder.dart' show WidthBuilder;
import 'package:prism_ui/inherited.dart' show sheetScrollController;
import 'package:prism_ui/prism_list.dart';

import '../desk.dart';
import '../state.dart';
import '../ui/fields.dart';
import '../ui/glass_dock.dart';
import '../ui/icons.dart';
import '../ui/overlays.dart';
import '../ui/primitives.dart';
import '../ui/tokens.dart';
import '../ui/typography.dart';
import 'region_badge.dart';
import 'region_names.dart';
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

class _TidalNodesViewState extends ConsumerState<TidalNodesView>
    with AutomaticKeepAliveClientMixin {
  final _search = TextEditingController();
  final _focus = FocusNode();
  late final ScrollController _scroll;
  final _list = ListController();
  final _anchor = GlobalKey();
  final _expanded = <String, bool>{};
  final _searchExpanded = <String, bool>{};
  final _regions = <String, String>{};
  late String? _target = widget.initialGroupName;
  late String? _pending = widget.initialGroupName;
  bool _searching = false, _filters = false;
  VoidCallback? _dismiss;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _scroll = sheetScrollController(context);
    _search.text = ref.read(queryProvider(QueryTag.proxies));
    _searching = _search.text.isNotEmpty;
    _search.addListener(_searchChanged);
    final initial = _target;
    if (initial != null && _searching) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _target == initial) _show(initial);
      });
    }
  }

  @override
  void didUpdateWidget(TidalNodesView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final name = widget.initialGroupName;
    if (name != null && name != oldWidget.initialGroupName) {
      _target = _pending = name;
      _expanded[name] = true;
      _searching = false;
      _regions.remove(name);
      if (_search.text.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _target == name) _show(name);
        });
      }
    }
  }

  @override
  void dispose() {
    _dismiss?.call();
    _search.dispose();
    _focus.dispose();
    _scroll.dispose();
    _list.dispose();
    super.dispose();
  }

  void _searchChanged() {
    final query = _search.text.trim();
    final provider = queryProvider(QueryTag.proxies);
    if (ref.read(provider) == query) return;
    _regions.clear();
    _searchExpanded.clear();
    if (_scroll.hasClients) _scroll.jumpTo(0);
    ref.read(provider.notifier).value = query;
  }

  void _show(String name, {bool reset = true}) {
    if (reset) _search.clear();
    _focus.unfocus();
    setState(() {
      _target = _pending = name;
      if (reset) _searching = false;
      _expansion[name] = true;
      _regions.remove(name);
    });
    ref.read(proxiesActionProvider.notifier).updateCurrentGroupName(name);
  }

  void _reveal(int index, String name) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          _pending != name ||
          !_list.isAttached ||
          !_scroll.hasClients) {
        return;
      }
      _pending = null;
      void align() {
        if (!mounted || _target != name || !_scroll.hasClients) return;
        final header = _anchor.currentContext?.findRenderObject();
        if (header == null || !header.attached) return;
        _scroll.position.ensureVisible(
          header,
          duration: TidalMotion.of(context, TidalMotion.panel),
          curve: TidalMotion.settle,
        );
      }

      if (_anchor.currentContext != null) {
        align();
      } else {
        _list.jumpToItem(
          index: index,
          scrollController: _scroll,
          alignment: .22,
        );
        WidgetsBinding.instance.addPostFrameCallback((_) => align());
      }
    });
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
    HapticFeedback.selectionClick();
    final fixed = group.hasFixedSelection
        ? group.fixed
        : ref.read(proxyNameProvider(group.name));
    final clear = computed && toggle && fixed == name;
    ref
        .read(proxiesActionProvider.notifier)
        .changeProxyDebounce(group.name, clear ? '' : name);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final c = context.tidal;
    final l = context.appLocalizations;
    final mode = ref.watch(tidalModeProvider);
    final direct = mode == Mode.direct;
    final visible = ref.watch(visibleGroupsStateProvider).value;
    final groups = ref.watch(tidalNodeGroupsProvider);
    final bottom = widget.panel ? 24.0 : TidalGlassDock.clearance(context);
    if (direct || visible.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(22, 22, 22, bottom),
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
              if (mode != Mode.rule)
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
    final active =
        groups.getGroup(_target ?? profileName ?? '')?.name ??
        groups.firstOrNull?.name;
    final all = ref.watch(currentGroupsStateProvider).value;
    final style = ref.watch(proxiesStyleSettingProvider);
    final sorted = style.sortType == ProxiesSortType.delay;
    final desk = !widget.panel && TidalDesk.of(context);
    final inset = desk ? TidalDesk.inset(context) : 0.0;
    final side = EdgeInsets.symmetric(horizontal: inset);
    return Padding(
      padding: desk
          ? const EdgeInsets.only(top: 6)
          : widget.panel
          ? EdgeInsets.zero
          : EdgeInsets.symmetric(
              horizontal: MediaQuery.sizeOf(context).width >= TidalSpace.desktop
                  ? 28
                  : 16,
            ).copyWith(top: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: side,
            child: Row(
              children: [
                Expanded(
                  child: Flex(
                    direction: desk ? Axis.horizontal : Axis.vertical,
                    mainAxisSize: desk ? MainAxisSize.max : MainAxisSize.min,
                    crossAxisAlignment: desk
                        ? CrossAxisAlignment.baseline
                        : CrossAxisAlignment.start,
                    textBaseline: TextBaseline.alphabetic,
                    spacing: desk ? 12 : 0,
                    children: [
                      if (!widget.panel)
                        Semantics(
                          header: true,
                          child: Text(
                            l.tidalNodes,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TidalType.page.copyWith(color: c.ink),
                          ),
                        ),
                      Text(
                        l.tidalGroupCount(groups.length),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TidalType.caption.copyWith(color: c.muted),
                      ),
                    ],
                  ),
                ),
                TidalIconButton(
                  glyph: _searching ? TidalGlyph.close : TidalGlyph.search,
                  tooltip: _searching ? l.clearSearch : l.search,
                  onPressed: () {
                    setState(() => _searching = !_searching);
                    if (!_searching) {
                      _focus.unfocus();
                      _search.clear();
                    }
                  },
                ),
                TidalIconButton(
                  glyph: TidalGlyph.filter,
                  tooltip: '${l.sort} · ${l.filter}',
                  color: _filters || sorted || style.hideTimeoutProxies
                      ? c.accent
                      : c.muted,
                  onPressed: () => setState(() => _filters = !_filters),
                ),
                TidalTestButton(groups: groups),
              ],
            ),
          ),
          Padding(
            padding: side,
            child: AnimatedSize(
              duration: TidalMotion.of(context, TidalMotion.release),
              alignment: Alignment.topCenter,
              curve: TidalMotion.settle,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 6,
                children: [
                  const SizedBox(width: double.infinity),
                  if (_searching)
                    TidalTextField(
                      controller: _search,
                      focusNode: _focus,
                      autofocus: true,
                      hint: l.search,
                      glyph: TidalGlyph.search,
                      clearLabel: l.clearSearch,
                    ),
                  if (_filters)
                    Wrap(
                      spacing: 6,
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
                          selected: style.hideTimeoutProxies,
                          glyph: style.hideTimeoutProxies
                              ? TidalGlyph.check
                              : TidalGlyph.filter,
                          onPressed: () => ref
                              .read(proxiesStyleSettingProvider.notifier)
                              .update(
                                (s) => s.copyWith(
                                  hideTimeoutProxies: !s.hideTimeoutProxies,
                                ),
                              ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          if (groups.length > 3)
            Padding(
              padding: side,
              child: _Anchors(
                groups: groups,
                current: active,
                onSelect: (name) => _show(name, reset: false),
              ),
            ),
          Expanded(
            child: groups.isEmpty
                ? Center(
                    child: Text(
                      l.noSearchResults,
                      style: TidalType.body.copyWith(color: c.muted),
                    ),
                  )
                : WidthBuilder(
                    builder: (_, width) =>
                        _groupList(groups, all, active, width, bottom, side),
                  ),
          ),
        ],
      ),
    );
  }

  Map<String, bool> get _expansion =>
      _search.text.trim().isEmpty ? _expanded : _searchExpanded;

  Widget _groupList(
    List<Group> groups,
    List<Group> all,
    String? active,
    double width,
    double bottom,
    EdgeInsets side,
  ) {
    final narrow = MediaQuery.sizeOf(context).width < TidalSpace.desktop;
    final columns = narrow && MediaQuery.textScalerOf(context).scale(10) > 13.5
        ? 1
        : widget.panel || narrow
        ? 2
        : width - side.horizontal >= 980
        ? 4
        : width - side.horizontal >= 700
        ? 3
        : 2;
    final small =
        all.fold<int>(0, (n, g) => n + g.all.length) <= 36 ||
        (all.length <= 10 && all.every((g) => g.all.length <= 8));
    final searching = _search.text.trim().isNotEmpty;
    final sections = <_GroupSection>[];
    final ends = <int>[];
    var count = 0;
    for (final group in groups) {
      final name = group.name;
      final full = all.getGroup(name) ?? group;
      final open =
          full.all.length > 1 &&
          (_expansion[name] ?? (searching || small || name == active));
      final region = _regions[name];
      final choices =
          open && region != null && regionsFor(full).contains(region)
          ? group.all.where((p) => nodeRegion(p) == region).toList()
          : group.all;
      if (_pending == name) _reveal(count, name);
      sections.add((
        group: group,
        full: full,
        choices: choices,
        open: open,
        first: count,
      ));
      count += 1 + (open ? (choices.length + columns - 1) ~/ columns : 0);
      ends.add(count - 1);
    }
    return CustomScrollView(
      controller: _scroll,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        SliverPadding(
          padding: side,
          sliver: SliverPrismList(
            listController: _list,
            estimatedItemExtent: 100,
            itemCount: count,
            itemBuilder: (_, index) {
              final section = sections[lowerBound(ends, index)];
              if (section.first == index) return _header(section);
              final start = (index - section.first - 1) * columns;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  spacing: 8,
                  children: [
                    for (var i = start; i < start + columns; i++)
                      Expanded(
                        child: i >= section.choices.length
                            ? const SizedBox.shrink()
                            : _NodeTile(
                                group: section.group,
                                proxy: section.choices[i],
                                onOpen: _show,
                                onSelect: (name) =>
                                    _select(section.group, name),
                              ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
        SliverToBoxAdapter(child: SizedBox(height: bottom)),
      ],
    );
  }

  Widget _header(_GroupSection section) {
    final name = section.group.name;
    return _Header(
      key: name == _target ? _anchor : ValueKey(name),
      group: section.group,
      full: section.full,
      choices: section.choices,
      open: section.open,
      multiple: section.full.all.length > 1,
      region: _regions[name],
      onRegion: (code) => setState(() {
        if (code == null) {
          _regions.remove(name);
        } else {
          _regions[name] = code;
        }
      }),
      onToggle: () {
        if (section.open) {
          setState(() => _expansion[name] = false);
        } else {
          _show(name, reset: false);
        }
      },
      onSelect: (proxy) => _select(section.group, proxy, toggle: false),
      onOpen: _show,
    );
  }
}

typedef _GroupSection = ({
  Group group,
  Group full,
  List<Proxy> choices,
  bool open,
  int first,
});

class _Anchors extends StatefulWidget {
  const _Anchors({
    required this.groups,
    required this.current,
    required this.onSelect,
  });
  final List<Group> groups;
  final String? current;
  final ValueChanged<String> onSelect;
  @override
  State<_Anchors> createState() => _AnchorsState();
}

class _AnchorsState extends State<_Anchors> {
  late final _scroll = sheetScrollController(context);
  int? _last;
  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final extent = MediaQuery.textScalerOf(
      context,
    ).scale(112).clamp(112.0, 190.0);
    final index = widget.groups.indexWhere((g) => g.name == widget.current);
    if (_last != index && index >= 0) {
      _last = index;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_scroll.hasClients || index != _last) return;
        final p = _scroll.position;
        final offset = (extent * (index + .5) - p.viewportDimension / 2).clamp(
          0.0,
          p.maxScrollExtent,
        );
        if (offset != p.pixels) _scroll.jumpTo(offset);
      });
    }
    return SizedBox(
      height: math.max(
        TidalSpace.target,
        MediaQuery.textScalerOf(context).scale(18) + 20,
      ),
      child: PrismListView(
        scrollDirection: Axis.horizontal,
        controller: _scroll,
        itemExtent: extent,
        itemCount: widget.groups.length,
        itemBuilder: (context, i) {
          final name = widget.groups[i].name;
          final c = context.tidal;
          return Padding(
            padding: const EdgeInsets.only(right: 6, bottom: 4),
            child: TidalPressable(
              radius: TidalRadius.pill,
              key: ValueKey(('anchor', name)),
              onPressed: () => widget.onSelect(name),
              selected: i == index,
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  shape: TidalRadius.shape(TidalRadius.pill),
                  color: i == index ? c.active : c.fill,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Center(
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TidalType.label.copyWith(
                        color: i == index ? c.accent : c.muted,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class TidalTestButton extends ConsumerWidget {
  const TidalTestButton({super.key, this.group, this.groups});
  final Group? group;
  final List<Group>? groups;

  Future<void> _test(WidgetRef ref) async {
    final actions = ref.read(proxiesActionProvider.notifier);
    if (group != null) {
      await actions.delayTestPageGroup(group!.name);
      return;
    }
    final testing = ref.read(delayTestingGroupsProvider.notifier);
    final targets = groups!.where((g) => testing.start(g.name)).toList();
    try {
      await actions.delayTestGroups(targets);
    } finally {
      for (final g in targets) {
        testing.stop(g.name);
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.tidal;
    final l = context.appLocalizations;
    final busy = ref.watch(
      delayTestingGroupsProvider.select(
        (s) => group == null ? s.isNotEmpty : s.contains(group!.name),
      ),
    );
    final cancel =
        busy ||
        (group == null &&
            ref.watch(pendingDelayTestsProvider.select((s) => s.isNotEmpty)));
    return TidalIconButton(
      glyph: cancel ? TidalGlyph.close : TidalGlyph.speed,
      color: cancel ? c.failure : c.accent,
      tooltip: cancel
          ? l.cancel
          : group == null
          ? l.tidalTestAll
          : l.tidalTest,
      onPressed: cancel
          ? ref.read(proxiesActionProvider.notifier).cancelDelayTests
          : groups?.isEmpty == true
          ? null
          : () => _test(ref),
    );
  }
}

String? _exitLabel(AppLocalizations l, String name) => switch (name) {
  'DIRECT' => l.direct,
  'REJECT' || 'REJECT-DROP' => l.tidalReject,
  'PASS' => l.tidalPass,
  _ => null,
};

class _Header extends ConsumerWidget {
  const _Header({
    super.key,
    required this.group,
    required this.full,
    required this.choices,
    required this.open,
    required this.multiple,
    required this.region,
    required this.onRegion,
    required this.onToggle,
    required this.onSelect,
    required this.onOpen,
  });
  final Group group, full;
  final List<Proxy> choices;
  final bool open, multiple;
  final String? region;
  final ValueChanged<String?> onRegion;
  final VoidCallback onToggle;
  final ValueChanged<String> onSelect, onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.appLocalizations;
    final c = context.tidal;
    final name = group.name;
    final only = full.all.length == 1 ? full.all.single : null;
    final current =
        only?.name ?? ref.watch(selectedProxyNameProvider(name)) ?? '';
    final target = current.isEmpty
        ? ''
        : ref.watch(realSelectedProxyStateProvider(current)).proxyName;
    final label = _exitLabel(l, target) ?? target;
    final route = current.isEmpty
        ? '× ${group.all.length}'
        : target == current
        ? label
        : '$current → $label';
    final pinned =
        group.type.isComputedSelected &&
        (group.hasFixedSelection ||
            ref.watch(
              proxyNameProvider(name).select((v) => v?.isNotEmpty ?? false),
            ));
    final regions = open ? regionsFor(full) : const <String>[];
    final jump =
        only != null &&
        isNodeGroup(only) &&
        ref.watch(
          visibleGroupsStateProvider.select(
            (s) => s.value.getGroup(current) != null,
          ),
        );
    final title = WidthBuilder(
      builder: (_, width) => Row(
        spacing: 5,
        children: [
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: width < 100 ? 60 : width - 40,
                ),
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TidalType.strong.copyWith(color: c.ink),
                ),
              ),
            ),
          ),
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: (width * .44).clamp(24.0, 90.0),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: TidalBadge(_typeLabel(l, group.type), color: c.violet),
            ),
          ),
        ],
      ),
    );
    final summary = Text(
      only == null ? route : label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TidalType.caption.copyWith(color: c.muted),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DecoratedBox(
            decoration: ShapeDecoration(
              shape: TidalRadius.shape(
                TidalRadius.control,
                side: c.increased ? BorderSide(color: c.line) : BorderSide.none,
              ),
              color: open ? c.fill : c.card,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TidalPressable(
                        key: ValueKey(('group', name)),
                        onPressed: multiple
                            ? onToggle
                            : jump
                            ? () => onOpen(current)
                            : null,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 9, 4, 9),
                          child: Row(
                            spacing: 6,
                            children: [
                              Expanded(
                                child: multiple
                                    ? Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        spacing: 2,
                                        children: [title, summary],
                                      )
                                    : Row(
                                        spacing: 6,
                                        children: [
                                          Expanded(flex: 3, child: title),
                                          TidalIcon(
                                            TidalGlyph.right,
                                            size: 12,
                                            color: c.muted,
                                          ),
                                          Expanded(flex: 2, child: summary),
                                        ],
                                      ),
                              ),
                              if (target.isNotEmpty && !isBuiltin(target))
                                TidalDelayLabel(
                                  name: current,
                                  url: group.testUrl,
                                ),
                              if (multiple)
                                AnimatedRotation(
                                  turns: open ? .25 : 0,
                                  duration: TidalMotion.of(
                                    context,
                                    TidalMotion.release,
                                  ),
                                  curve: TidalMotion.settle,
                                  child: TidalIcon(
                                    TidalGlyph.right,
                                    size: 15,
                                    color: c.muted,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    TidalTestButton(group: group),
                  ],
                ),
                if (pinned ||
                    (open &&
                        (group.type == GroupType.Selector ||
                            group.type.isComputedSelected)))
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (pinned)
                        TidalChip(
                          glyph: TidalGlyph.pin,
                          label: l.tidalResetPin,
                          selected: true,
                          tone: c.violet,
                          onPressed: () => onSelect(''),
                        ),
                      if (open &&
                          (group.type == GroupType.Selector ||
                              group.type.isComputedSelected))
                        _Fastest(
                          group: group,
                          choices: choices,
                          onSelect: onSelect,
                        ),
                    ],
                  ),
              ],
            ),
          ),
          if (regions.isNotEmpty)
            SingleChildScrollView(
              key: const ValueKey('regions'),
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                spacing: 4,
                children: [
                  for (final code in <String?>[null, ...regions])
                    TidalChip(
                      label: code == null
                          ? l.tidalAll
                          : regionName(code, Localizations.localeOf(context)) ??
                                code,
                      leading: code == null
                          ? null
                          : ExcludeSemantics(
                              child: TidalRegionBadge(code: code, width: 26),
                            ),
                      selected:
                          code == (regions.contains(region) ? region : null),
                      onPressed: () => onRegion(code),
                    ),
                ],
              ),
            ),
          if (open && choices.isEmpty)
            Text(
              l.noSearchResults,
              style: TidalType.caption.copyWith(color: c.muted),
            ),
        ],
      ),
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
    if (best == null ||
        (group.type == GroupType.Selector &&
            ref.watch(selectedProxyNameProvider(group.name)) == best.$1)) {
      return const SizedBox.shrink();
    }
    final c = context.tidal;

    return TidalPressable(
      onPressed: () => onSelect(best.$1),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [
            TidalIcon(TidalGlyph.speed, size: 14, color: c.accent),
            Text(
              context.appLocalizations.tidalFastest,
              style: TidalType.label.copyWith(color: c.accent),
            ),
            Flexible(
              child: Text(
                best.$1,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TidalType.label.copyWith(color: c.muted),
              ),
            ),
            Text(
              '${best.$2} ms',
              style: TidalType.digits.copyWith(color: c.mint),
            ),
          ],
        ),
      ),
    );
  }
}

class _NodeTile extends ConsumerWidget {
  const _NodeTile({
    required this.group,
    required this.proxy,
    required this.onOpen,
    required this.onSelect,
  });
  final Group group;
  final Proxy proxy;
  final ValueChanged<String> onOpen, onSelect;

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
        (group.hasFixedSelection
            ? group.fixed == name
            : ref.watch(
                proxyNameProvider(group.name).select((v) => v == name),
              ));
    final nested = isNodeGroup(proxy);
    final region = nodeRegion(proxy);
    final target = nested
        ? ref.watch(
            realSelectedProxyStateProvider(name).select((s) => s.proxyName),
          )
        : name;
    final exit = _exitLabel(l, target);
    final jump =
        nested &&
        ref.watch(
          visibleGroupsStateProvider.select(
            (s) => s.value.getGroup(name) != null,
          ),
        );

    final place = region == null
        ? null
        : regionName(region, Localizations.localeOf(context));
    final badge = nested ? l.tidalGroup : exit;
    final tint = selected ? c.mint : c.violet;
    final compact = MediaQuery.sizeOf(context).width < 360;
    final scale = MediaQuery.textScalerOf(context);
    final marker = badge == null
        ? place == null
              ? null
              : ExcludeSemantics(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 2, right: 6),
                    child: TidalRegionBadge(code: region, width: 30),
                  ),
                )
        : ConstrainedBox(
            constraints: BoxConstraints(maxWidth: compact ? 41 : 52),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: TidalBadge(badge, color: nested ? c.violet : c.accent),
            ),
          );
    return TidalPressable(
      key: ValueKey((group.name, name)),
      selected: selected,
      onPressed: () => onSelect(name),
      child: DecoratedBox(
        decoration: ShapeDecoration(
          shape: TidalRadius.shape(
            TidalRadius.control,
            side: selected || pinned
                ? BorderSide(color: tint.withValues(alpha: .75), width: 1.5)
                : c.increased
                ? BorderSide(color: c.line)
                : BorderSide.none,
          ),
          color: selected
              ? Color.alphaBlend(c.mint.withValues(alpha: .10), c.card)
              : c.card,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 8, 0),
          child: Column(
            children: [
              SizedBox(
                height: scale.scale(46).clamp(36.0, double.infinity),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4,
                  children: [
                    Expanded(
                      child: Text(
                        name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TidalType.body.copyWith(color: c.ink),
                      ),
                    ),
                    if (jump)
                      RawTooltip(
                        semanticsTooltip: '${l.tidalGroup} · $name',
                        tooltipBuilder: (_, _) => TidalBadge(name),
                        child: TidalPressable(
                          onPressed: () => onOpen(name),
                          child: SizedBox(
                            height: 40,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                marker!,
                                Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: TidalIcon(
                                    TidalGlyph.right,
                                    size: 12,
                                    color: c.violet,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      )
                    else
                      ?marker,
                  ],
                ),
              ),
              SizedBox(
                height: scale
                    .scale(18)
                    .clamp(TidalSpace.target, double.infinity),
                child: Row(
                  spacing: 3,
                  children: [
                    if (selected)
                      Semantics(
                        label: l.tidalCurrent,
                        child: TidalIcon(
                          TidalGlyph.check,
                          color: c.mint,
                          size: 16,
                        ),
                      ),
                    if (pinned)
                      Semantics(
                        label: l.preferred,
                        child: TidalIcon(
                          TidalGlyph.pin,
                          color: c.violet,
                          size: 15,
                        ),
                      ),
                    Expanded(
                      child: Text(
                        nested
                            ? exit ?? target
                            : exit == null
                            ? [?place, proxy.type].join(' · ')
                            : '',
                        style: TidalType.label.copyWith(
                          color: nested ? c.violet : c.muted,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (exit == null)
                      TidalPressable(
                        label: l.delayTest,
                        onPressed: () {
                          if (ref.read(
                                delayTestPhaseProvider(
                                  proxyName: name,
                                  testUrl: group.testUrl,
                                ),
                              ) ==
                              null) {
                            ref
                                .read(proxiesActionProvider.notifier)
                                .proxyDelayTest(proxy, group.testUrl);
                          }
                        },
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minWidth: TidalSpace.target,
                            maxWidth: compact ? 56 : 124,
                          ),
                          child: Center(
                            widthFactor: 1,
                            child: TidalDelayLabel(
                              name: name,
                              url: group.testUrl,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class TidalDelayLabel extends ConsumerWidget {
  const TidalDelayLabel({super.key, required this.name, required this.url});
  final String name;
  final String? url;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final delay = ref.watch(delayProvider(proxyName: name, testUrl: url));
    final busy =
        ref.watch(delayTestPhaseProvider(proxyName: name, testUrl: url)) !=
        null;
    if (busy) return const RepaintBoundary(child: TidalSpinner(size: 15));
    final c = context.tidal;
    final bars = delay == null || delay <= 0
        ? 0
        : delay < 175
        ? 3
        : delay < 600
        ? 2
        : 1;
    final color = delay == null
        ? c.muted
        : delay <= 0
        ? c.failure
        : bars == 3
        ? c.mint
        : c.warning;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.textScalerOf(context).scale(10) > 13.5 ? 124 : 76,
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 5,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: 2,
              children: [
                for (var i = 0; i < 3; i++)
                  SizedBox(
                    width: 3,
                    height: 5.0 + 3 * i,
                    child: DecoratedBox(
                      decoration: ShapeDecoration(
                        shape: TidalRadius.shape(TidalRadius.pill),
                        color: i < bars ? color : color.withValues(alpha: .3),
                      ),
                    ),
                  ),
              ],
            ),
            Text(
              delay == null
                  ? '—'
                  : delay > 0
                  ? '$delay ms'
                  : delayFailureText(delay, context.appLocalizations),
              style: TidalType.digits.copyWith(color: color),
            ),
          ],
        ),
      ),
    );
  }
}
