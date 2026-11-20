import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the dashboard always shows the status card, speed and mode', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    expect(container.read(dashboardStateProvider).dashboardWidgets, const [
      DashboardWidget.currentOutbound,
      DashboardWidget.networkSpeed,
      DashboardWidget.outboundMode,
    ]);
  });
}
