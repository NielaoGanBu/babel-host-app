import 'dart:math' as math;

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/core/core.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/views/dashboard/layout.dart';
import 'package:fl_clash/views/dashboard/style.dart';
import 'package:fl_clash/views/dashboard/widgets/card.dart';
import 'package:fl_clash/views/dashboard/widgets/core_status_button.dart';
import 'package:fl_clash/views/dashboard/widgets/widgets.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const _singleColumnWidth = 560.0;
const _twoColumnWidth = 840.0;
const _maxTwoColumnWidth = 960.0;
const _startSize = 148.0;

/// Babel Host's home: one start button that says what state the tunnel is in,
/// then the exit, the node in use, the speed and the mode. Every card is the
/// phone's, so a desktop window shows the same cards in two columns: the
/// controls on one side, what they led to on the other.
class BabelHomeView extends ConsumerWidget {
  const BabelHomeView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scale = math.max(1.0, MediaQuery.textScalerOf(context).scale(1));
    final gap = cardSpacingOf(context, ref.watch(viewModeProvider));
    final notice = ref.watch(
      babelAccountProvider.select((state) => state.profile?.notice ?? ''),
    );
    return Scaffold(
      backgroundColor: DashboardColors.of(context).page,
      title: context.appLocalizations.dashboard,
      actions: [
        const UpdateStatusButton(),
        if (coreLib == null) const CoreStatusButton(),
      ],
      body: DashboardDensityScope(
        density: DashboardDensity.mobile,
        scale: scale,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final wide = width / scale >= _twoColumnWidth;
            final side = math.max(
              16.0,
              (width - (wide ? _maxTwoColumnWidth : _singleColumnWidth)) / 2,
            );
            const exit = RepaintBoundary(
              child: CurrentOutboundCard(showStart: false),
            );
            const nodes = RepaintBoundary(child: _NodesCard());
            const speed = RepaintBoundary(child: _SpeedCard());
            const mode = OutboundModeCard();
            return SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                side,
                context.contentTopPadding,
                side,
                16 + context.bottomInset,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  UpdateStatusSlot(gap: gap),
                  if (notice.isNotEmpty) ...[
                    _NoticeBanner(notice: notice),
                    SizedBox(height: gap),
                  ],
                  if (wide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: gap,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            spacing: gap,
                            children: const [_StartHero(), mode],
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            spacing: gap,
                            children: const [exit, nodes, speed],
                          ),
                        ),
                      ],
                    )
                  else
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: gap,
                      children: const [_StartHero(), exit, nodes, speed, mode],
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _NoticeBanner extends StatelessWidget {
  const _NoticeBanner({required this.notice});

  final String notice;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Semantics(
      container: true,
      label: '公告',
      child: DashboardBlock(
        radius: DashboardCorner.block,
        color: Color.alphaBlend(
          colorScheme.primary.withValues(alpha: 0.12),
          DashboardColors.of(context).card,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 10,
          children: [
            GlyphIcon(AppGlyphs.info, size: 18, color: colorScheme.primary),
            Expanded(
              child: Text(
                notice,
                style: AppTextStyle.subheadline
                    .of(context)
                    .copyWith(color: colorScheme.onSurface),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The start button with the tunnel's state under it in words.
class _StartHero extends ConsumerWidget {
  const _StartHero();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasProfile = ref.watch(
      profilesProvider.select((state) => state.isNotEmpty),
    );
    final isStart = ref.watch(isStartProvider);
    final suspended = isStart && ref.watch(suspendProvider);
    final colorScheme = context.colorScheme;
    final title = suspended
        ? '已挂起'
        : isStart
        ? '已保护'
        : '未连接';
    final subtitleStyle = AppTextStyle.subheadline
        .of(context)
        .copyWith(color: colorScheme.onSurfaceVariant);
    final Widget subtitle = !hasProfile
        ? _SyncHint(style: subtitleStyle)
        : suspended
        ? Text('系统暂停了 VPN，恢复后会自动重连', style: subtitleStyle)
        : isStart
        ? _RunTimeLine(style: subtitleStyle)
        : Text('点按按钮开始连接', style: subtitleStyle);
    final duration = context.motionDuration(commonDuration);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: Column(
        children: [
          RepaintBoundary(
            child: StartToggle(
              size: _startSize,
              enabled: hasProfile,
              running: isStart,
              suspended: suspended,
            ),
          ),
          const SizedBox(height: 22),
          AnimatedSwitcher(
            duration: duration,
            child: Text(
              title,
              key: ValueKey(title),
              style: AppTextStyle.title1.of(context, emphasized: true),
            ),
          ),
          const SizedBox(height: 4),
          DefaultTextStyle.merge(
            textAlign: TextAlign.center,
            child: AnimatedSwitcher(duration: duration, child: subtitle),
          ),
        ],
      ),
    );
  }
}

class _RunTimeLine extends ConsumerWidget {
  const _RunTimeLine({required this.style});

  final TextStyle style;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final runTime = getTimeText(ref.watch(runTimeProvider));
    return Text('已连接 $runTime', style: style.toTabular);
  }
}

/// Shown while there is no subscription to start with.
class _SyncHint extends ConsumerWidget {
  const _SyncHint({required this.style});

  final TextStyle style;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(babelAccountProvider);
    final error = account.syncError;
    return Text(
      account.syncing ? '正在同步订阅…' : error ?? '订阅还没同步，到「我的」里点立即同步',
      style: error != null && !account.syncing
          ? style.copyWith(color: context.colorScheme.error)
          : style,
    );
  }
}

/// The node each pickable group uses; a tap opens that group's picker.
class _NodesCard extends ConsumerWidget {
  const _NodesCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groups = ref.watch(visibleGroupsStateProvider).value;
    final selectors = [
      for (final group in groups)
        if (group.type == GroupType.Selector) group,
    ];
    final shown = selectors.isEmpty ? groups : selectors;
    final appLocalizations = context.appLocalizations;
    return DashboardCard(
      semanticLabel: '当前节点',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const DashboardCardHeader(glyph: AppGlyphs.layers, title: '当前节点'),
          const SizedBox(height: 12),
          if (shown.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                ref.watch(coreStatusProvider) == CoreStatus.connected
                    ? appLocalizations.nullTip(appLocalizations.proxyGroup)
                    : appLocalizations.proxyGroupsAfterStart,
                style: DashboardText.label(context),
              ),
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [for (final group in shown) _GroupRow(group: group)],
            ),
        ],
      ),
    );
  }
}

class _GroupRow extends ConsumerWidget {
  const _GroupRow({required this.group});

  final Group group;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(selectedProxyNameProvider(group.name)) ?? '';
    final colorScheme = context.colorScheme;
    return DashboardBlock(
      radius: DashboardCorner.block,
      padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 12, 10),
      onTap: () => showProxiesSheet(context, groupName: group.name),
      semanticLabel: '${group.name} $selected',
      child: Row(
        spacing: 10,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                EmojiText(
                  group.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DashboardText.label(context),
                ),
                EmojiText(
                  selected.isEmpty ? '—' : selected,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DashboardText.rowTitle(context),
                ),
              ],
            ),
          ),
          _GroupDelay(group: group),
          GlyphIcon(
            AppGlyphs.chevronForward,
            size: 18,
            color: colorScheme.onSurfaceVariant,
          ),
        ],
      ),
    );
  }
}

class _GroupDelay extends ConsumerWidget {
  const _GroupDelay({required this.group});

  final Group group;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final delay = ref.watch(
      delayProvider(proxyName: group.name, testUrl: group.testUrl),
    );
    if (delay == null || delay == 0) {
      return const SizedBox.shrink();
    }
    return Text(
      delay < 0 ? context.appLocalizations.timeout : '$delay ms',
      maxLines: 1,
      style: AppTextStyle.footnote
          .of(context, emphasized: true)
          .toTabular
          .copyWith(color: context.colorScheme.delayColor(delay)),
    );
  }
}

/// Both directions on one line; the totals and charts stay off the home page.
class _SpeedCard extends ConsumerWidget {
  const _SpeedCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final latest = ref.watch(
      trafficsProvider.select((state) => state.list.safeLast(const Traffic())),
    );
    return DashboardCard(
      semanticLabel: context.appLocalizations.networkSpeed,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Row(
        children: [
          for (final direction in TrafficDirection.values)
            Expanded(
              child: _SpeedFigure(
                direction: direction,
                show: direction.of(latest).traffic,
              ),
            ),
        ],
      ),
    );
  }
}

class _SpeedFigure extends StatelessWidget {
  const _SpeedFigure({required this.direction, required this.show});

  final TrafficDirection direction;
  final TrafficShow show;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: direction.labelOf(context),
      child: Row(
        spacing: 8,
        children: [
          GlyphIcon(
            direction.glyph,
            size: 18,
            color: direction.glyphColorOf(context),
          ),
          Flexible(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: show.value,
                    style: DashboardText.figure(context, AppTextStyle.title3),
                  ),
                  TextSpan(
                    text: ' ${show.unit}/s',
                    style: DashboardText.unit(context, AppTextStyle.footnote),
                  ),
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
