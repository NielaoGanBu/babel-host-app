import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fl_clash/babel/tidal/ui/beam.dart';
import 'package:fl_clash/babel/tidal/ui/landmark.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final _stage = GlobalKey();

Future<void> _show(
  WidgetTester tester,
  TidalLight light,
  String? region, {
  bool still = false,
}) => tester.pumpWidget(
  Directionality(
    textDirection: TextDirection.ltr,
    child: MediaQuery(
      data: MediaQueryData(
        platformBrightness: Brightness.dark,
        disableAnimations: still,
      ),
      child: Center(
        child: RepaintBoundary(
          key: _stage,
          child: SizedBox(
            width: 400,
            height: 390,
            child: TidalBeam(light: light, region: region),
          ),
        ),
      ),
    ),
  ),
);

Future<void> _roll(WidgetTester tester, int milliseconds) async {
  for (var at = 0; at < milliseconds; at += 16) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

Future<Uint8List> _pixels(WidgetTester tester) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_stage),
  );
  return (await tester.runAsync(() async {
    final image = await boundary.toImage();
    final data = await image.toByteData();
    image.dispose();
    return data!.buffer.asUint8List();
  }))!;
}

/// How bright the ground line beside a landmark is, where the settled sheet
/// itself leaves the stage dark.
int _ground(Uint8List pixels) {
  var best = 0;
  for (var y = 288; y < 300; y++) {
    final at = (y * 400 + 112) * 4;
    if (pixels[at + 1] > best) best = pixels[at + 1];
  }
  return best;
}

void main() {
  test('eight regions have a landmark and no other code borrows one', () {
    expect(TidalLandmark.regions, {
      ...['JP', 'HK', 'SG', 'US', 'GB', 'DE', 'TW', 'KR'],
    });
    expect(TidalLandmark.of('jp'), 'JP');
    for (final code in [null, '', 'ZZ', 'FR', 'AQ']) {
      expect(TidalLandmark.of(code), isNull);
    }
  });

  testWidgets('every landmark draws edges and glass of its own', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final seen = <int>{};
      for (final region in TidalLandmark.regions) {
        final image = TidalLandmark.image(region, 220);
        expect((image.width, image.height), (220, 200));
        final data = await image.toByteData(
          format: ui.ImageByteFormat.rawStraightRgba,
        );
        image.dispose();
        final bytes = data!.buffer.asUint8List();
        var edges = 0, glass = 0;
        for (var i = 0; i < bytes.length; i += 4) {
          if (bytes[i] > 120) edges++;
          if (bytes[i + 1] > 60) glass++;
        }
        expect(edges, greaterThan(600), reason: region);
        expect(glass, greaterThan(1500), reason: region);
        seen.add(Object.hashAll(bytes));
      }
      expect(seen, hasLength(TidalLandmark.regions.length));
    });
  });

  testWidgets('a landmark leaves with its exit and never outlives it', (
    tester,
  ) async {
    await tester.runAsync(
      () => ui.FragmentProgram.fromAsset('assets/shaders/refraction.frag'),
    );
    await _show(tester, TidalLight.open, null, still: true);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
    final bare = await _pixels(tester);

    await _show(tester, TidalLight.open, 'ZZ', still: true);
    expect(await _pixels(tester), bare);
    await _show(tester, TidalLight.seeking, 'JP', still: true);
    final seeking = await _pixels(tester);
    await _show(tester, TidalLight.seeking, null, still: true);
    expect(await _pixels(tester), seeking);

    await _show(tester, TidalLight.open, 'JP', still: true);
    final tokyo = await _pixels(tester);
    expect(_ground(tokyo), greaterThan(_ground(bare) + 20));
    await _show(tester, TidalLight.open, 'SG', still: true);
    expect(await _pixels(tester), isNot(tokyo));
    await _show(tester, TidalLight.open, null, still: true);
    expect(await _pixels(tester), bare);
  });

  testWidgets('one landmark sinks before the next rises', (tester) async {
    await _show(tester, TidalLight.open, 'JP');
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
    final before = _ground(await _pixels(tester));
    await _show(tester, TidalLight.seeking, null);
    await _roll(tester, 420);
    expect(_ground(await _pixels(tester)), lessThan(before - 20));
    await _show(tester, TidalLight.open, 'SG');
    await _roll(tester, 3000);
    expect(tester.hasRunningAnimations, isFalse);
    expect(_ground(await _pixels(tester)), greaterThan(before - 12));
  });
}
