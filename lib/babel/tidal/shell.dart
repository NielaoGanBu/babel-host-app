import 'package:fl_clash/common/context.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/pages/home.dart' show HomeBackScopeContainer;
import 'package:fl_clash/providers/providers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/inherited.dart' show PageActivityScope;
import 'package:prism_ui/keyboard_inset_hold.dart';

import '../account_view.dart';
import '../home_view.dart';
import 'screens/nodes_view.dart';
import 'ui/icons.dart';
import 'ui/overlays.dart';
import 'ui/primitives.dart';
import 'ui/tokens.dart';
import 'ui/typography.dart';

class TidalShell extends ConsumerStatefulWidget {
  const TidalShell({super.key});
  @override
  ConsumerState<TidalShell> createState() => _TidalShellState();
}

class _TidalShellState extends ConsumerState<TidalShell> {
  String? _group;
  @override
  Widget build(BuildContext context) {
    final c = context.tidal;
    if (!ref.watch(viewSizeProvider.select((size) => !size.isEmpty))) {
      return ColoredBox(color: c.canvas);
    }
    final l = context.appLocalizations;
    final tabs = {
      PageLabel.dashboard: (l.connection, TidalGlyph.power),
      PageLabel.proxies: (l.tidalNodes, TidalGlyph.globe),
      PageLabel.profiles: (l.tidalMe, TidalGlyph.user),
    };
    final current = ref.watch(currentPageLabelProvider);
    final page = tabs.containsKey(current) ? current : PageLabel.dashboard;
    final wide = MediaQuery.sizeOf(context).width >= TidalSpace.desktop;
    void select(PageLabel label) {
      if (label != PageLabel.proxies) _group = null;
      ref.read(currentPageLabelProvider.notifier).toPage(label);
    }

    void openGroup(String name) {
      if (wide) {
        TidalSheet.show<void>(
          context,
          title: l.tidalNodes,
          closeLabel: l.close,
          scrollable: false,
          builder: (_) => TidalNodesView(initialGroupName: name, panel: true),
        );
        return;
      }
      ref.read(proxiesActionProvider.notifier).updateCurrentGroupName(name);
      _group = name;
      select(PageLabel.proxies);
    }

    final view = switch (page) {
      PageLabel.proxies => TidalNodesView(initialGroupName: _group),
      PageLabel.profiles => const BabelAccountView(),
      _ => BabelHomeView(onOpenGroup: openGroup),
    };
    final active = ref.watch(appVisibleProvider);
    return HomeBackScopeContainer(
      child: ColoredBox(
        color: c.canvas,
        child: SafeArea(
          child: Column(
            children: [
              if (wide || page == PageLabel.dashboard)
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: wide ? 28 : 20,
                    vertical: wide ? 14 : 10,
                  ),
                  child: Row(
                    spacing: 9,
                    children: [
                      TidalIcon(TidalGlyph.tower, size: 27, color: c.blue),
                      Expanded(
                        child: Text(
                          'Babel Host',
                          style: TidalType.title.copyWith(color: c.ink),
                        ),
                      ),
                      if (wide) ...[
                        SizedBox(
                          width: 342,
                          child: TidalSegmented(
                            options: tabs,
                            value: page,
                            onChanged: select,
                          ),
                        ),
                        const Spacer(),
                      ],
                    ],
                  ),
                ),
              Expanded(
                child: PageActivityScope(
                  isActive: active,
                  child: TickerMode(
                    enabled: active,
                    child: KeyboardInsetHold(
                      child: TweenAnimationBuilder<double>(
                        key: ValueKey(page),
                        tween: Tween(begin: 0, end: 1),
                        duration: TidalMotion.of(context, TidalMotion.panel),
                        curve: Curves.easeOutCubic,
                        builder: (_, t, child) => Transform.translate(
                          offset: Offset(0, 6 * (1 - t)),
                          child: Opacity(opacity: t, child: child),
                        ),
                        child: RepaintBoundary(
                          key: GlobalObjectKey(page),
                          child: view,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (!wide)
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: c.drawer,
                    border: Border(top: BorderSide(color: c.line)),
                  ),
                  child: Row(
                    children: [
                      for (final entry in tabs.entries)
                        Expanded(
                          child: TidalPressable(
                            onPressed: () => select(entry.key),
                            selected: page == entry.key,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 9),
                              child: Column(
                                spacing: 4,
                                children: [
                                  TidalIcon(
                                    entry.value.$2,
                                    color: page == entry.key ? c.blue : c.muted,
                                    size: 23,
                                  ),
                                  Text(
                                    entry.value.$1,
                                    style: TidalType.label.copyWith(
                                      color: page == entry.key
                                          ? c.blue
                                          : c.muted,
                                    ),
                                  ),
                                ],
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
