import 'dart:async';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/ui.dart';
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
            title: '应用',
            items: [
              ListItem(
                leading: const GlyphIcon(AppGlyphs.cloudDownload),
                title: const Text('检查更新'),
                subtitle: Text('当前版本 ${_version()}'),
                onTap: () => _checkUpdate(context, ref),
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
