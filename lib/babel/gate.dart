import 'package:fl_clash/providers/providers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'login_page.dart';
import 'models.dart';
import 'tidal/shell.dart';
import 'tidal/ui/beam.dart';
import 'tidal/ui/tokens.dart';

class BabelGate extends ConsumerWidget {
  const BabelGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(
      babelAccountProvider.select((state) => state.status),
    );
    final colors = ref.watch(currentBrightnessProvider) == Brightness.dark
        ? TidalColors.dark
        : TidalColors.light;
    return TidalTheme(
      colors: colors,
      child: ColoredBox(
        color: colors.canvas,
        child: TickerMode(
          enabled: ref.watch(appVisibleProvider),
          child: AnimatedSwitcher(
            duration: TidalMotion.of(context, TidalMotion.press),
            child: switch (status) {
              BabelAccountStatus.restoring => const Center(
                child: SizedBox(
                  height: 300,
                  child: TidalBeam(light: TidalLight.seeking),
                ),
              ),
              BabelAccountStatus.loggedOut => const BabelLoginPage(),
              BabelAccountStatus.loggedIn => const TidalShell(),
            },
          ),
        ),
      ),
    );
  }
}
