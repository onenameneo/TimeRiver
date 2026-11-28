import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/sidebar.dart' as prism;
import 'package:time_river/main.dart';
import 'package:time_river/river_model.dart';

void main() {
  testWidgets(
    'starts a timer from the glass dock and keeps it outside totals',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(375, 812);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final folder = Directory.systemTemp.createTempSync('time-river-widget-');
      addTearDown(() => folder.deleteSync(recursive: true));
      final store = (await tester.runAsync(
        () => RiverStore.open(File('${folder.path}/data.json')),
      ))!;
      addTearDown(store.dispose);
      await tester.pumpWidget(TimeRiverApp(store: store));
      await tester.pump();
      expect(find.text('已记录'), findsOneWidget);
      expect(find.text('0 分钟'), findsOneWidget);

      await tester.tap(find.text('开始记录'));
      await tester.pumpAndSettle(const Duration(milliseconds: 20));
      expect(find.text('开始计时').hitTestable(), findsOneWidget);
      await tester.tap(find.text('工作').first);
      await tester.pump();
      await tester.runAsync(() async {
        await tester.tap(find.text('开始计时'));
        for (var i = 0; i < 100 && store.active == null; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(store.active?.title, '工作');
      expect(find.text('工作正在计时，停止后计入统计'), findsOneWidget);
      expect(find.text('0 分钟'), findsOneWidget);
      // The dock strip carries the running state on every tab.
      expect(find.text('结束'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('two tabs share settings; preferences keep the running timer', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(375, 812);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final folder = Directory.systemTemp.createTempSync('time-river-settings-');
    addTearDown(() => folder.deleteSync(recursive: true));
    final store = (await tester.runAsync(() async {
      final store = await RiverStore.open(File('${folder.path}/data.json'));
      await store.start(store.categories.first.id);
      return store;
    }))!;
    addTearDown(store.dispose);
    final timerId = store.active!.id;
    await tester.pumpWidget(TimeRiverApp(store: store));
    await tester.pump();
    expect(find.text('目标').hitTestable(), findsNothing);
    await tester.tap(find.byTooltip('设置').hitTestable());
    await tester.pumpAndSettle();
    expect(find.text('偏好'), findsOneWidget);
    expect(find.text('记录管理'), findsOneWidget);
    await tester.tap(find.text('外观'));
    await tester.pumpAndSettle();
    expect(find.text('主题模式'), findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(find.text('深色'));
      await store.saveNote('test-barrier', '');
    });
    await tester.pumpAndSettle();
    expect(store.appearance, RiverAppearance.dark);
    expect(
      Theme.of(tester.element(find.text('主题模式'))).brightness,
      Brightness.dark,
    );
    expect(store.active?.id, timerId);
    await tester.tap(find.byIcon(Icons.arrow_back_rounded).hitTestable());
    await tester.pumpAndSettle();
    expect(find.text('深色'), findsOneWidget);
    await tester.tap(find.text('语言'));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.text('简体中文'));
      await store.saveNote('test-barrier', '');
    });
    await tester.pumpAndSettle();
    expect(store.language, RiverLanguage.simplifiedChinese);
    await tester.tap(find.byIcon(Icons.arrow_back_rounded).hitTestable());
    await tester.pumpAndSettle();
    await tester.tap(find.text('分类管理'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('添加分类'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back_rounded).hitTestable());
    await tester.pumpAndSettle();
    await tester.tap(find.text('目标管理'));
    await tester.pumpAndSettle();
    expect(find.text('添加第一个目标'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back_rounded).hitTestable());
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.arrow_back_rounded).hitTestable());
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('复盘').hitTestable());
    await tester.pumpAndSettle();
    expect(find.text('时间分布'), findsOneWidget);
    await tester.tap(find.byTooltip('设置').hitTestable());
    await tester.pumpAndSettle();
    expect(find.text('简体中文'), findsOneWidget);
    expect(store.active?.id, timerId);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('wide sidebar and large-text settings keep the active tab', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1024, 768);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final folder = Directory.systemTemp.createTempSync('time-river-wide-');
    addTearDown(() => folder.deleteSync(recursive: true));
    final store = (await tester.runAsync(
      () => RiverStore.open(File('${folder.path}/data.json')),
    ))!;
    addTearDown(store.dispose);
    await tester.pumpWidget(TimeRiverApp(store: store));
    await tester.pump();
    expect(find.byType(prism.NavigationSidebar), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('复盘')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('设置').hitTestable());
    await tester.pumpAndSettle();

    tester.view.physicalSize = const Size(320, 640);
    final system = tester.platformDispatcher;
    system.textScaleFactorTestValue = 1.8;
    system.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
      disableAnimations: true,
      highContrast: true,
    );
    addTearDown(system.clearTextScaleFactorTestValue);
    addTearDown(system.clearAccessibilityFeaturesTestValue);
    await tester.pumpAndSettle();
    await tester.tap(find.text('外观'));
    await tester.pumpAndSettle();
    expect(find.text('主题模式'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back_rounded).hitTestable());
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.arrow_back_rounded).hitTestable());
    await tester.pumpAndSettle();
    expect(find.text('时间分布'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'pending system Stop is saved before the native journal is acknowledged',
    (tester) async {
      final folder = Directory.systemTemp.createTempSync('time-river-bridge-');
      addTearDown(() => folder.deleteSync(recursive: true));
      var now = DateTime.now().subtract(const Duration(minutes: 20));
      final store = (await tester.runAsync(() async {
        final store = await RiverStore.open(
          File('${folder.path}/data.json'),
          now: () => now,
        );
        await store.start(store.categories.first.id);
        return store;
      }))!;
      addTearDown(store.dispose);
      final id = store.active!.id;
      final end = now.add(const Duration(minutes: 10));
      now = now.add(const Duration(minutes: 20));
      const channel = MethodChannel('timeriver/timer');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      var acked = false;
      messenger.setMockMethodCallHandler(channel, (call) async {
        switch (call.method) {
          case 'pendingStop':
            return acked
                ? null
                : {'id': id, 'endedAt': end.millisecondsSinceEpoch};
          case 'ackStop':
            expect(call.arguments, id);
            expect(store.active, isNull);
            acked = true;
            return null;
          case 'sync':
            expect(call.arguments, isNull);
            return null;
        }
        throw MissingPluginException();
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      await tester.runAsync(() async {
        await tester.pumpWidget(TimeRiverApp(store: store));
        await tester.pump();
        for (var i = 0; i < 100 && !acked; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
      });
      await tester.pump();
      expect(acked, isTrue);
      expect(
        store.entries.single.endedAt!.millisecondsSinceEpoch,
        end.millisecondsSinceEpoch,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
