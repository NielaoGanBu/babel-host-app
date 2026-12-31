import 'package:fl_clash/core/api/core_api.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:test/test.dart';

import '../helpers/concord_config.dart';

void main() {
  final tunKeys = const Tun().toJson().keys.toSet();

  test('every Tun key is a key of the core TUN section', () {
    expect(concordKeys('tun'), containsAll(tunKeys));
  });

  test('a saved zero MTU or empty congestion control reads as the default', () {
    final tun = Tun.fromJson({'mtu': 0, 'congestion-controller': ''});

    expect(tun.mtu, defaultTunMtu);
    expect(tun.congestionController, defaultCongestionController);
  });

  test('a saved MTU outside what a TUN interface accepts is clamped', () {
    expect(Tun.fromJson({'mtu': 70000}).mtu, maxTunMtu);
    expect(Tun.fromJson({'mtu': 576}).mtu, minTunMtu);
    expect(Tun.fromJson({'mtu': 1500}).mtu, 1500);
  });

  test('the desktop TUN takes only its switch, device and stack, routed', () {
    const tun = Tun(
      enable: true,
      stack: TunStack.gvisor,
      mtu: 1400,
      routeAddress: ['1.0.0.0/8'],
    );

    expect(tun.coreJson, {
      'enable': true,
      'device': tun.device,
      'stack': 'gvisor',
      'auto-route': true,
    });
  });

  test('live TUN patches use the Concord schema', () {
    const tun = TunPatchArg(enable: true, device: 'tun0', autoRoute: true);
    expect(tun.toJson(), {'enable': true, 'device': 'tun0', 'autoRoute': true});
  });
}
