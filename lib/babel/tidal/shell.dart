import 'dart:math' as math;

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
import 'desk.dart';
import 'screens/nodes_view.dart';
import 'screens/records_view.dart';
import 'ui/glass_dock.dart';
import 'ui/icons.dart';
import 'ui/overlays.dart';
import 'ui/primitives.dart';
import 'ui/tokens.dart';
import 'ui/typography.dart';

class TidalShell extends ConsumerWidget {
  const TidalShell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.tidal;
    if (!ref.watch(viewSizeProvider.select((size) => !size.isEmpty))) {
      return ColoredBox(color: c.canvas);
    }
    final l = context.appLocalizations;
    final tabs = {
      PageLabel.dashboard: (l.tidalHome, TidalGlyph.home),
      PageLabel.proxies: (l.tidalNodes, TidalGlyph.globe),
      PageLabel.requests: (l.tidalLog, TidalGlyph.list),
      PageLabel.profiles: (l.tidalMe, TidalGlyph.user),
    };
    final wide = MediaQuery.sizeOf(context).width >= TidalSpace.desktop;
    final active = ref.watch(appVisibleProvider);
    final current = wide
        ? ref.watch(currentPageLabelProvider)
        : PageLabel.dashboard;
    final page = tabs.containsKey(current) ? current : PageLabel.dashboard;

    return HomeBackScopeContainer(
      child: ColoredBox(
        color: c.canvas,
        child: SafeArea(
          top: wide,
          bottom: wide,
          child: PageActivityScope(
            isActive: active,
            child: TickerMode(
              enabled: active,
              child: KeyboardInsetHold(
                child: wide
                    ? Column(
                        children: [
                          _BrandBar(
                            tabs: TidalSegmented(
                              options: tabs,
                              value: page,
                              onChanged: ref
                                  .read(currentPageLabelProvider.notifier)
                                  .toPage,
                            ),
                          ),
                          Expanded(
                            child: TweenAnimationBuilder<double>(
                              key: ValueKey(page),
                              tween: Tween(begin: 0, end: 1),
                              duration: TidalMotion.of(
                                context,
                                TidalMotion.panel,
                              ),
                              curve: TidalMotion.settle,
                              builder: (_, t, child) => Transform.translate(
                                offset: Offset(0, 6 * (1 - t)),
                                child: Opacity(opacity: t, child: child),
                              ),
                              child: RepaintBoundary(
                                key: GlobalObjectKey(page),
                                child: switch (page) {
                                  PageLabel.proxies => const TidalNodesView(),
                                  PageLabel.requests =>
                                    const TidalRecordsView(),
                                  PageLabel.profiles =>
                                    const BabelAccountView(),
                                  _ => BabelHomeView(
                                    onOpenGroup: (name) =>
                                        TidalSheet.show<void>(
                                          context,
                                          title: l.tidalNodes,
                                          closeLabel: l.close,
                                          scrollable: false,
                                          builder: (_) => TidalNodesView(
                                            initialGroupName: name,
                                            panel: true,
                                          ),
                                        ),
                                  ),
                                },
                              ),
                            ),
                          ),
                        ],
                      )
                    : _MobilePages(tabs: tabs),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BrandBar extends StatelessWidget {
  const _BrandBar({required this.tabs});
  final Widget tabs;

  @override
  Widget build(BuildContext context) {
    final c = context.tidal;
    if (TidalDesk.of(context)) {
      final inset = TidalDesk.inset(context);
      final scale = math.max(1.0, MediaQuery.textScalerOf(context).scale(1));
      final room = MediaQuery.sizeOf(context).width - 2 * inset;
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: inset, vertical: 14),
        child: Row(
          children: [
            Expanded(
              child: Row(
                spacing: 9,
                children: [
                  TidalIcon(TidalGlyph.tower, size: 24, color: c.ink),
                  Flexible(
                    child: Text(
                      'Babel Host',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TidalType.title.copyWith(color: c.ink),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              width: (room - 320 * scale).clamp(360.0, 440 * scale),
              child: tabs,
            ),
            const Spacer(),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
      child: Row(
        spacing: 9,
        children: [
          TidalIcon(TidalGlyph.tower, size: 24, color: c.ink),
          Expanded(
            child: Text(
              'Babel Host',
              style: TidalType.title.copyWith(color: c.ink),
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: tabs,
          ),
          const Spacer(),
        ],
      ),
    );
  }
}

class _MobilePages extends ConsumerStatefulWidget {
  const _MobilePages({required this.tabs});
  final Map<PageLabel, (String, TidalGlyph)> tabs;
  @override
  ConsumerState<_MobilePages> createState() => _MobilePagesState();
}

class _MobilePagesState extends ConsumerState<_MobilePages> {
  late final _labels = widget.tabs.keys.toList();
  late final _pages = PageController(
    initialPage: _index(ref.read(currentPageLabelProvider)),
    keepPage: false,
  );
  String? _group;

  int _index(PageLabel label) =>
      _labels.indexOf(label).clamp(0, _labels.length - 1);

  void _select(int index) {
    FocusManager.instance.primaryFocus?.unfocus();
    final duration = TidalMotion.of(context, TidalMotion.panel);
    // Sliding past a page would build it, and wake it, only to leave it.
    final far = ((_pages.page ?? index) - index).abs() > 1.5;
    if (far || duration == Duration.zero) {
      _pages.jumpToPage(index);
    } else {
      _pages.animateToPage(
        index,
        duration: duration,
        curve: TidalMotion.settle,
      );
    }
  }

  void _open(String name) {
    ref.read(proxiesActionProvider.notifier).updateCurrentGroupName(name);
    setState(() => _group = name);
    _select(_index(PageLabel.proxies));
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final canvas = context.tidal.canvas;
    ref.listen(currentPageLabelProvider, (_, label) {
      final index = _index(label);
      if (_pages.hasClients && _pages.page?.round() != index) _select(index);
    });
    return Stack(
      fit: StackFit.expand,
      children: [
        PageView(
          controller: _pages,
          onPageChanged: (i) {
            if (_labels[i] != PageLabel.proxies) {
              FocusManager.instance.primaryFocus?.unfocus();
              if (_group != null) setState(() => _group = null);
            }
            ref.read(currentPageLabelProvider.notifier).toPage(_labels[i]);
          },
          children: [
            _Page(
              label: PageLabel.dashboard,
              child: BabelHomeView(onOpenGroup: _open),
            ),
            _Page(
              label: PageLabel.proxies,
              child: SafeArea(
                bottom: false,
                child: TidalNodesView(initialGroupName: _group),
              ),
            ),
            const _Page(
              label: PageLabel.requests,
              child: SafeArea(bottom: false, child: TidalRecordsView()),
            ),
            const _Page(
              label: PageLabel.profiles,
              child: SafeArea(bottom: false, child: BabelAccountView()),
            ),
          ],
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: TidalGlassDock.clearance(context),
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    canvas.withValues(alpha: 0),
                    canvas.withValues(alpha: .9),
                  ],
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: 24,
          right: 24,
          bottom: TidalGlassDock.margin + MediaQuery.paddingOf(context).bottom,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: RepaintBoundary(
                child: AnimatedBuilder(
                  animation: _pages,
                  builder: (context, _) => TidalGlassDock(
                    items: widget.tabs.values.toList(),
                    page:
                        (_pages.hasClients &&
                                _pages.position.hasContentDimensions
                            ? _pages.page
                            : null) ??
                        _pages.initialPage.toDouble(),
                    onSelect: _select,
                    onDrag: (page) {
                      _pages.jumpTo(page * _pages.position.viewportDimension);
                      _pages.position.hold(() {});
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Page extends ConsumerWidget {
  const _Page({required this.label, required this.child});
  final PageLabel label;
  final Widget child;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active =
        PageActivityScope.isActiveOf(context) &&
        ref.watch(
          currentPageLabelProvider.select((current) => current == label),
        );
    return PageActivityScope(
      isActive: active,
      child: TickerMode(
        enabled: active,
        child: RepaintBoundary(key: GlobalObjectKey(label), child: child),
      ),
    );
  }
}
