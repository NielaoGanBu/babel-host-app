import 'package:collection/collection.dart' show IterableExtension;
import 'package:fl_clash/common/context.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/inherited.dart' show sheetScrollController;
import 'package:prism_ui/prism_list.dart';

import '../state.dart';
import '../ui/icons.dart';
import '../ui/overlays.dart';
import '../ui/primitives.dart';
import '../ui/tokens.dart';
import '../ui/typography.dart';
import 'nodes_view.dart';
import 'region_badge.dart';
import 'regions.dart';

/// Lets a node be chosen in any selector group, and hands the group back when
/// its full page is asked for instead.
Future<String?> pickTidalNode(BuildContext context) => TidalSheet.show<String>(
  context,
  title: context.appLocalizations.tidalPickNode,
  closeLabel: context.appLocalizations.close,
  scrollable: false,
  builder: (_) => const _NodePicker(),
);

class _NodePicker extends ConsumerStatefulWidget {
  const _NodePicker();
  @override
  ConsumerState<_NodePicker> createState() => _NodePickerState();
}

class _NodePickerState extends ConsumerState<_NodePicker> {
  late final ScrollController _scroll;
  final _list = ListController();
  String? _name;

  @override
  void initState() {
    super.initState();
    _scroll = sheetScrollController(context);
    _reveal();
  }

  @override
  void dispose() {
    _scroll.dispose();
    _list.dispose();
    super.dispose();
  }

  Group? _groupOf(List<Group> groups) =>
      groups.firstWhereOrNull((g) => g.name == _name) ?? groups.firstOrNull;

  void _reveal() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients || !_list.isAttached) return;
      final group = _groupOf(ref.read(tidalGroupsProvider));
      if (group == null) return;
      final chosen = ref.read(selectedProxyNameProvider(group.name));
      final index = group.all.indexWhere((p) => p.name == chosen);
      if (index > 3) {
        _list.jumpToItem(
          index: index,
          scrollController: _scroll,
          alignment: .4,
        );
      } else {
        _scroll.jumpTo(0);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = context.appLocalizations;
    final c = context.tidal;
    final groups = ref.watch(tidalGroupsProvider);
    final group = _groupOf(groups);
    if (group == null) {
      return Text(
        l.proxyGroupEmpty,
        style: TidalType.body.copyWith(color: c.muted),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          spacing: 8,
          children: [
            Expanded(
              child: groups.length == 1
                  ? Text(
                      group.name,
                      style: TidalType.caption.copyWith(color: c.muted),
                    )
                  : SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        spacing: 6,
                        children: [
                          for (final item in groups)
                            TidalChip(
                              label: item.name,
                              selected: item.name == group.name,
                              onPressed: () {
                                setState(() => _name = item.name);
                                _reveal();
                              },
                            ),
                        ],
                      ),
                    ),
            ),
            TidalTestButton(group: group),
          ],
        ),
        const SizedBox(height: 8),
        Flexible(
          child: PrismListView(
            controller: _scroll,
            listController: _list,
            shrinkWrap: group.all.length <= 12,
            padding: EdgeInsets.zero,
            estimatedItemExtent: 64,
            itemCount: group.all.length,
            itemBuilder: (_, i) => _Choice(group: group, proxy: group.all[i]),
          ),
        ),
        const SizedBox(height: 12),
        TidalButton(
          label: l.tidalAllGroups,
          quiet: true,
          onPressed: () => Navigator.pop(context, group.name),
        ),
      ],
    );
  }
}

class _Choice extends ConsumerWidget {
  const _Choice({required this.group, required this.proxy});
  final Group group;
  final Proxy proxy;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.tidal;
    final l = context.appLocalizations;
    final name = proxy.name;
    final chosen = ref.watch(
      selectedProxyNameProvider(group.name).select((v) => v == name),
    );
    final nested = isNodeGroup(proxy);
    final target = nested
        ? ref.watch(
            realSelectedProxyStateProvider(name).select((s) => s.proxyName),
          )
        : name;
    return TidalPressable(
      selected: chosen,
      onPressed: () {
        HapticFeedback.selectionClick();
        ref
            .read(proxiesActionProvider.notifier)
            .changeProxyDebounce(group.name, name);
        Navigator.pop(context);
      },
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 60),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          child: Row(
            spacing: 12,
            children: [
              TidalRegionBadge(code: regionOf(target)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 1,
                  children: [
                    Text(
                      name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TidalType.body.copyWith(color: c.ink),
                    ),
                    Text(
                      nested ? '${l.tidalGroup} · $target' : proxy.type,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TidalType.label.copyWith(color: c.muted),
                    ),
                  ],
                ),
              ),
              if (!isBuiltin(target))
                TidalDelayLabel(name: name, url: group.testUrl),
              SizedBox(
                width: 20,
                child: chosen
                    ? TidalIcon(TidalGlyph.check, size: 18, color: c.accent)
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
