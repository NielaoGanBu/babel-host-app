import 'dart:async';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/plugins/app.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:fl_clash/views/about.dart';
import 'package:fl_clash/views/connection/requests.dart';
import 'package:fl_clash/views/disclaimer.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'brand.dart';
import 'models.dart';

class BabelAccountView extends ConsumerWidget {
  const BabelAccountView({super.key});

  Future<void> _checkUpdate(BuildContext context, WidgetRef ref) async {
    if (ref.read(loadingProvider(LoadingTag.checkUpdate))) return;
    final commonAction = ref.read(commonActionProvider.notifier);
    final result = await globalState.loadingRun(
      () async => (release: await request.checkForUpdate()),
      title: '检查更新',
      tag: LoadingTag.checkUpdate,
    );
    if (result == null) return;
    unawaited(
      commonAction.checkUpdateResultHandle(data: result.release, isUser: true),
    );
  }

  static const _leakTestUrl = 'https://browserleaks.com/webrtc';

  /// Android's own kill switch: the app cannot turn it on, only open the page.
  Future<void> _showKillSwitchGuide() async {
    final open = await dialogs.showMessage(
      title: '断线保护',
      message: const TextSpan(
        text:
            '在系统的 VPN 设置里点 Babel Host 旁边的齿轮，打开：\n\n'
            '1. 始终开启的 VPN\n'
            '2. 屏蔽未使用 VPN 的连接\n\n'
            '这样 App 被系统关闭或断开时，手机不会绕过代理直接联网，'
            '真实 IP 也不会通过 WebRTC 暴露。',
      ),
      confirmText: '去设置',
    );
    if (open == true) await app?.openVpnSettings();
  }

  /// Set in bootstrap; tests that build the page without it get a blank.
  String _version() {
    try {
      return globalState.packageInfo.version;
    } on Error {
      return '';
    }
  }

  Future<void> _logout(WidgetRef ref) async {
    final confirmed = await dialogs.showMessage(
      title: '退出登录',
      message: const TextSpan(text: '退出后会断开代理并移除本机的订阅，确定退出吗？'),
      confirmText: '退出登录',
    );
    if (confirmed != true) return;
    await ref.read(babelAccountProvider.notifier).logout();
  }

  String _syncSubtitle(BabelAccountState account) {
    if (account.syncing) return '正在同步…';
    if (account.syncError != null) return account.syncError!;
    final lastSync = account.lastSync;
    if (lastSync == null) return '尚未同步';
    final time =
        '${lastSync.hour.toString().padLeft(2, '0')}:'
        '${lastSync.minute.toString().padLeft(2, '0')}';
    return '上次同步 $time · ${account.profile?.nodeCount ?? 0} 个节点';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(babelAccountProvider);
    final colorScheme = context.colorScheme;
    final notice = account.profile?.notice ?? '';
    final checkingUpdate = ref.watch(loadingProvider(LoadingTag.checkUpdate));
    return Scaffold(
      title: context.appLocalizations.account,
      isLoading: account.syncing || checkingUpdate,
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16).copyWith(
          top: context.contentTopPadding,
          bottom: 32 + context.bottomInset,
        ),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Row(
              children: [
                const BabelLogo(size: 56),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        account.username,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyle.title2.of(
                          context,
                          emphasized: true,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Babel Host 账号',
                        style: AppTextStyle.subheadline
                            .of(context)
                            .copyWith(color: colorScheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (notice.isNotEmpty)
            generateSection(
              title: '公告',
              items: [
                ListItem(
                  leading: const GlyphIcon(AppGlyphs.info),
                  title: Text(notice),
                ),
              ],
            ),
          generateSection(
            title: '订阅',
            items: [
              ListItem(
                leading: const GlyphIcon(AppGlyphs.cloudSync),
                title: const Text('立即同步'),
                subtitle: Text(
                  _syncSubtitle(account),
                  style: account.syncError != null
                      ? TextStyle(color: colorScheme.error)
                      : null,
                ),
                onTap: account.syncing
                    ? null
                    : () {
                        ref
                            .read(babelAccountProvider.notifier)
                            .sync(userInitiated: true);
                      },
              ),
            ],
          ),
          generateSection(
            title: '安全',
            items: [
              ListItem(
                leading: const GlyphIcon(AppGlyphs.verified),
                title: const Text('检测 WebRTC 泄露'),
                subtitle: const Text('连接后打开检测页，显示的 IP 应与首页出口 IP 一致'),
                trailing: const GlyphIcon(AppGlyphs.openExternal),
                onTap: () => dialogs.openUrl(_leakTestUrl),
              ),
              if (system.isAndroid)
                ListItem(
                  leading: const GlyphIcon(AppGlyphs.lock),
                  title: const Text('断线保护'),
                  subtitle: const Text('App 被关闭时也不让流量绕过代理'),
                  onTap: _showKillSwitchGuide,
                ),
            ],
          ),
          generateSection(
            title: '诊断',
            items: [
              ListItem.open(
                leading: const GlyphIcon(AppGlyphs.requests),
                title: const Text('连接记录'),
                subtitle: const Text('每个请求走了哪条规则、哪个节点'),
                widget: const RequestsView(),
              ),
            ],
          ),
          generateSection(
            title: '应用',
            items: [
              ListItem(
                leading: const GlyphIcon(AppGlyphs.cloudDownload),
                title: const Text('检查更新'),
                subtitle: Text('当前版本 ${_version()}'),
                onTap: () => _checkUpdate(context, ref),
              ),
              ListItem.open(
                leading: const GlyphIcon(AppGlyphs.gavel),
                title: Text(context.appLocalizations.disclaimer),
                widget: const DisclaimerView(),
              ),
              ListItem.open(
                leading: const GlyphIcon(AppGlyphs.info),
                title: Text(context.appLocalizations.about),
                widget: const AboutView(),
              ),
            ],
          ),
          generateSection(
            items: [
              ListItem(
                leading: GlyphIcon(
                  AppGlyphs.lockOpen,
                  color: colorScheme.error,
                ),
                title: Text('退出登录', style: TextStyle(color: colorScheme.error)),
                onTap: () => _logout(ref),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
