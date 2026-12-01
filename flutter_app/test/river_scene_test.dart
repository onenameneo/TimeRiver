import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:time_river/river_scene.dart';

void main() {
  testWidgets(
    'river milestones grow and a quiet scene renders deterministically',
    (tester) async {
      const boundary = ValueKey('river capture');
      Future<void> show(
        double progress, {
        bool active = false,
        bool quiet = false,
        bool dark = false,
      }) {
        return tester.pumpWidget(
          MaterialApp(
            theme: dark ? ThemeData.dark() : ThemeData.light(),
            themeAnimationDuration: Duration.zero,
            home: Center(
              child: RepaintBoundary(
                key: boundary,
                child: SizedBox(
                  width: 340,
                  height: 280,
                  child: RiverScene(
                    progress: progress,
                    collapse: 0,
                    active: active,
                    reducedMotion: quiet,
                  ),
                ),
              ),
            ),
          ),
        );
      }

      Future<Uint8List> pixels() async {
        final box = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(boundary),
        );
        return (await tester.runAsync(() async {
          final image = await box.toImage();
          try {
            return (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!
                .buffer
                .asUint8List();
          } finally {
            image.dispose();
          }
        }))!;
      }

      int waterPixels(Uint8List data) {
        var count = 0;
        for (var i = 0; i < data.length; i += 4) {
          final r = data[i], g = data[i + 1], b = data[i + 2];
          if (data[i + 3] == 255 && b > r + 15 && g > r + 20 && b > g - 12) {
            count++;
          }
        }
        return count;
      }

      var previous = -1;
      Uint8List? firstRiver;
      for (var stage = 0; stage <= 5; stage++) {
        await show(stage.toDouble(), quiet: true);
        final data = await pixels();
        final water = waterPixels(data);
        expect(water, greaterThan(previous), reason: 'milestone $stage');
        previous = water;
        if (stage == 3) firstRiver = data;
      }
      await show(3, dark: true);
      final night = await pixels();
      // Appearance changes without moving the silhouette.
      expect(night, isNot(orderedEquals(firstRiver!)));
      for (var i = 3; i < night.length; i += 4) {
        if (night[i] != firstRiver[i]) {
          fail('Silhouette changed at pixel ${i ~/ 4}');
        }
      }
      await show(3, active: true, quiet: true);
      expect(await pixels(), orderedEquals(firstRiver));
      expect(tester.binding.transientCallbackCount, 0);

      await show(0, active: true);
      await show(5, active: true);
      final start = waterPixels(await pixels());
      await tester.pump(const Duration(milliseconds: 130));
      expect(waterPixels(await pixels()), inExclusiveRange(start, previous));
      await show(5);
      expect(tester.binding.transientCallbackCount, 0);
    },
  );

  testWidgets('live motion is scheduled only while active and allowed', (
    tester,
  ) async {
    Future<void> show({required bool active, bool quiet = false}) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SizedBox(
            width: 340,
            height: 280,
            child: RiverScene(
              progress: 3,
              collapse: 0,
              active: active,
              reducedMotion: quiet,
            ),
          ),
        ),
      );
    }

    await show(active: true);
    expect(tester.binding.transientCallbackCount, 1);
    await show(active: false);
    expect(tester.binding.transientCallbackCount, 0);
    await show(active: true);
    expect(tester.binding.transientCallbackCount, 1);
    await show(active: true, quiet: true);
    expect(tester.binding.transientCallbackCount, 0);
  });
}
