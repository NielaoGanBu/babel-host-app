import 'package:fl_clash/pages/home.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'login_page.dart';
import 'models.dart';

class BabelGate extends ConsumerWidget {
  const BabelGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(
      babelAccountProvider.select((state) => state.status),
    );
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 240),
      child: switch (status) {
        BabelAccountStatus.restoring => ColoredBox(
          key: const ValueKey('restoring'),
          color: context.colorScheme.surface,
          child: const SizedBox.expand(),
        ),
        BabelAccountStatus.loggedOut => const BabelLoginPage(
          key: ValueKey('login'),
        ),
        BabelAccountStatus.loggedIn => const HomePage(key: ValueKey('home')),
      },
    );
  }
}
