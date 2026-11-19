import 'package:fl_clash/babel/account_view.dart';
import 'package:fl_clash/common/app_ports.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/ui/icons/app_glyphs.dart';
import 'package:fl_clash/views/views.dart';

/// Babel Host keeps four tabs: the dashboard, proxy selection, the request
/// log and the account. FlClash's tools, settings, logs, DNS and resources
/// pages are not reachable.
class Navigation implements NavigationPort {
  static Navigation? _instance;

  static const _everywhere = [
    NavigationItemMode.mobile,
    NavigationItemMode.desktop,
  ];

  @override
  List<NavigationItem> getItems({
    bool openLogs = false,
    bool hasProxies = false,
  }) {
    return [
      NavigationItem(
        glyph: AppGlyphs.dashboard,
        label: PageLabel.dashboard,
        builder: (_) => const DashboardView(),
      ),
      NavigationItem(
        glyph: AppGlyphs.proxies,
        label: PageLabel.proxies,
        builder: (_) => const ProxiesView(),
        modes: hasProxies ? _everywhere : [],
      ),
      NavigationItem(
        glyph: AppGlyphs.requests,
        label: PageLabel.requests,
        builder: (_) => const RequestsView(),
        modes: _everywhere,
      ),
      NavigationItem(
        glyph: AppGlyphs.account,
        label: PageLabel.profiles,
        builder: (_) => const BabelAccountView(),
      ),
    ];
  }

  Navigation._internal();

  factory Navigation() {
    _instance ??= Navigation._internal();
    return _instance!;
  }
}

final navigation = Navigation();
