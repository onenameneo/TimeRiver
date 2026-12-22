import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/liquid_glass.dart' as prism;
import 'package:prism_ui/navigation_dock.dart' as prism;
import 'package:prism_ui/press_surface.dart' as prism;
import 'package:prism_ui/sidebar.dart' as prism;
import 'package:time_river/about.dart';
import 'package:time_river/main.dart';
import 'package:time_river/river_model.dart';
import 'package:time_river/river_ui.dart';

void main() {
  setUp(() {
    TestWidgetsFlutterBinding.instance.platformDispatcher.localeTestValue =
        const Locale('zh');
  });

  testWidgets(
    'starts and stops in the same home card and keeps running time outside totals',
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
      final start = find.text('开始记录');
      for (final label in [start, find.text('补记')]) {
        final glass = find.ancestor(
          of: label,
          matching: find.byType(prism.LiquidGlass),
        );
        double paintedWidth() => prism.ElasticPress.paintBoundsOf(
          tester.renderObject<RenderBox>(glass),
        ).width;
        final restingWidth = paintedWidth();
        final touch = await tester.startGesture(tester.getCenter(label));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 160));
        expect(paintedWidth(), greaterThan(restingWidth));
        expect(tester.widget<prism.LiquidGlass>(glass).pressed, isTrue);
        await touch.cancel();
        await tester.pumpAndSettle();
        expect(paintedWidth(), closeTo(restingWidth, .01));
        expect(tester.widget<prism.LiquidGlass>(glass).pressed, isFalse);
      }
      expect(
        tester.widget<Text>(start).style?.color,
        Theme.of(tester.element(start)).colorScheme.onPrimary,
      );
      final dock = find.byType(prism.NavigationDock);
      final timerCard = find.ancestor(
        of: start,
        matching: find.byType(RiverCard),
      );
      expect(
        find.descendant(of: timerCard, matching: find.text('今日已记录')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: timerCard, matching: find.text('0 分钟')),
        findsOneWidget,
      );
      expect(tester.getRect(start).bottom, lessThan(tester.getRect(dock).top));
      expect(find.text('结束'), findsNothing);

      await tester.tap(start);
      await tester.pumpAndSettle(const Duration(milliseconds: 20));
      expect(find.byTooltip('开始计时'), findsOneWidget);
      await tester.tap(find.text('工作').first);
      await tester.pump();
      await tester.runAsync(() async {
        await tester.tap(find.byTooltip('开始计时'));
        for (var i = 0; i < 100 && store.active == null; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(store.active?.title, '工作');
      final stop = find.text('结束并保存');
      final runningCard = find.ancestor(
        of: stop,
        matching: find.byType(RiverCard),
      );
      expect(
        find.descendant(of: runningCard, matching: find.text('计时中 · 工作')),
        findsOneWidget,
      );
      expect(find.text('已记录 0 分钟 · 停止后计入统计'), findsOneWidget);
      expect(find.text('结束'), findsNothing);

      final previousDay = find.byTooltip('前一天');
      await tester.ensureVisible(previousDay);
      await tester.tap(previousDay);
      await tester.pump();
      expect(find.text('当日记录'), findsOneWidget);
      await tester.ensureVisible(stop);
      await tester.runAsync(() async {
        await tester.tap(stop);
        for (var i = 0; i < 100 && store.active != null; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
      });
      await tester.pump();
      expect(store.active, isNull);
      expect(store.entries.single.endedAt, isNotNull);
      expect(start.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'records an entry from the row form after picking a category in place',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(375, 812);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final folder = Directory.systemTemp.createTempSync('time-river-entry-');
      addTearDown(() => folder.deleteSync(recursive: true));
      final store = (await tester.runAsync(
        () => RiverStore.open(File('${folder.path}/data.json')),
      ))!;
      addTearDown(store.dispose);
      await tester.pumpWidget(TimeRiverApp(store: store));
      await tester.pump();

      await tester.tap(find.text('补记'));
      await tester.pumpAndSettle();
      expect(find.text('大类'), findsOneWidget);
      expect(find.text('必填'), findsOneWidget);
      expect(find.byTooltip('保存'), findsOneWidget);
      expect(find.text('休息'), findsNothing);

      await tester.tap(find.text('大类'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('休息').last);
      await tester.pumpAndSettle();
      expect(find.text('休息'), findsOneWidget);
      expect(find.text('必填'), findsNothing);

      await tester.runAsync(() async {
        await tester.tap(find.byTooltip('保存'));
        for (var i = 0; i < 100 && store.entries.isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
      });
      // The river scene keeps animating once a day has records to draw.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(store.entries.single.title, '休息');
      expect(find.byTooltip('保存'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('settings is a dock tab and preferences keep the running timer', (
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
    final dock = find.byType(prism.NavigationDock);
    Finder tab(String label) =>
        find.descendant(of: dock, matching: find.text(label));
    expect(tab('目标'), findsNothing);
    expect(find.byTooltip('设置'), findsNothing);
    await tester.tap(tab('设置'));
    await tester.pumpAndSettle();
    expect(tester.widget<prism.NavigationDock>(dock).selectedIndex, 2);
    expect(find.byIcon(Icons.arrow_back_rounded), findsNothing);
    expect(find.text('结束'), findsOneWidget);
    expect(find.text('偏好'), findsOneWidget);
    expect(find.text('记录管理'), findsOneWidget);
    await tester.tap(find.text('外观'));
    await tester.pumpAndSettle();
    expect(find.text('主题模式'), findsOneWidget);
    expect(find.byKey(const ValueKey('appearance-preview')), findsOneWidget);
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
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const ValueKey('theme-color-purple')));
      await store.saveNote('test-barrier', '');
    });
    await tester.pumpAndSettle();
    expect(store.themeColor, RiverColor.purple);
    expect(
      Theme.of(tester.element(find.text('主题色'))).colorScheme.primary,
      RiverColor.purple.tintOf(Brightness.dark),
    );
    await tester.drag(find.byType(ListView), const Offset(0, -400));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.text('极致'));
      await store.saveNote('test-barrier', '');
    });
    await tester.pumpAndSettle();
    expect(store.glass, RiverGlass.ultra);
    expect(
      tester
          .widget<prism.LiquidGlassScope>(find.byType(prism.LiquidGlassScope))
          .quality,
      prism.LiquidGlassQuality.ultra,
    );
    expect(store.active?.id, timerId);
    await tester.tap(find.byIcon(Icons.arrow_back_rounded).hitTestable());
    await tester.pumpAndSettle();
    expect(find.text('深色'), findsOneWidget);
    final language = find.text('语言');
    final languageRect = tester.getRect(language);
    final option = find.text('简体中文');
    await tester.tap(language, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(option, findsNothing);
    await tester.tap(find.text('跟随系统 ▾'));
    await tester.pumpAndSettle();
    expect(tester.getRect(language), languageRect);
    expect(
      find.ancestor(
        of: language,
        matching: find.byWidgetPredicate(
          (widget) => widget is Opacity && widget.opacity == 0,
        ),
      ),
      findsNothing,
    );
    await tester.runAsync(() async {
      await tester.tap(find.text('简体中文'));
      await tester.pumpAndSettle();
      await store.saveNote('test-barrier', '');
    });
    await tester.pumpAndSettle();
    expect(store.language, RiverLanguage.simplifiedChinese);
    expect(find.text('语言'), findsOneWidget);
    expect(find.text('简体中文 ▾'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_back_rounded), findsNothing);
    await tester.tap(find.text('分类管理'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('添加分类'), findsOneWidget);
    final category = find.text(store.categories.first.title).first;
    expect(find.text('添加子类'), findsNothing);
    await tester.tap(category);
    await tester.pumpAndSettle();
    expect(find.text('添加子类'), findsOneWidget);
    await tester.tap(find.text('添加子类'));
    await tester.pumpAndSettle();
    final field = find.byType(TextField);
    expect(field, findsOneWidget);
    expect(tester.testTextInput.isVisible, isFalse);
    final confirm = find.descendant(
      of: find.byTooltip('添加'),
      matching: find.byType(prism.PressSurface),
    );
    expect(tester.widget<prism.PressSurface>(confirm).onPressed, isNull);
    await tester.tap(field);
    await tester.enterText(field, '临时名称');
    await tester.pump();
    expect(tester.widget<prism.PressSurface>(confirm).onPressed, isNotNull);
    await tester.tap(find.byTooltip('关闭'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('放弃更改'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.arrow_back_rounded).hitTestable());
    await tester.pumpAndSettle();
    await tester.tap(find.text('目标管理'));
    await tester.pumpAndSettle();
    expect(find.text('添加第一个目标'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back_rounded).hitTestable());
    await tester.pumpAndSettle();
    await tester.tap(tab('复盘'));
    await tester.pumpAndSettle();
    expect(find.text('时间分布'), findsOneWidget);
    await tester.tap(find.text('周'));
    await tester.pumpAndSettle();
    await tester.tap(tab('设置'));
    await tester.pumpAndSettle();
    expect(find.text('简体中文 ▾'), findsOneWidget);
    await tester.tap(tab('复盘'));
    await tester.pumpAndSettle();
    expect(find.text('每日趋势'), findsOneWidget);
    expect(store.active?.id, timerId);
    await tester.runAsync(() async {
      await tester.tap(find.text('结束'));
      for (var i = 0; i < 100 && store.active != null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
    await tester.pumpAndSettle();
    expect(store.active, isNull);
    expect(find.text('结束'), findsNothing);
    expect(find.text('开始记录'), findsNothing);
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
    expect(find.text('开始记录').hitTestable(), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('设置')));
    await tester.pumpAndSettle();
    expect(find.text('偏好'), findsOneWidget);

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
    expect(find.text('偏好'), findsOneWidget);
    final dock = find.byType(prism.NavigationDock);
    expect(tester.widget<prism.NavigationDock>(dock).selectedIndex, 2);
    await tester.tap(find.descendant(of: dock, matching: find.text('时间流')));
    await tester.pumpAndSettle();
    expect(find.text('开始记录').hitTestable(), findsOneWidget);
    final manual = find.text('补记');
    await tester.ensureVisible(manual);
    await tester.pumpAndSettle();
    expect(manual.hitTestable(), findsOneWidget);
    await tester.tap(find.descendant(of: dock, matching: find.text('复盘')));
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

  testWidgets('english copy follows the language preference', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(375, 812);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final folder = Directory.systemTemp.createTempSync('time-river-english-');
    addTearDown(() => folder.deleteSync(recursive: true));
    final store = (await tester.runAsync(
      () => RiverStore.open(File('${folder.path}/data.json')),
    ))!;
    addTearDown(store.dispose);
    await tester.runAsync(() => store.setLanguage(RiverLanguage.english));
    await tester.pumpWidget(TimeRiverApp(store: store));
    await tester.pump();

    expect(find.text('Start recording'), findsOneWidget);
    final dock = find.byType(prism.NavigationDock);
    expect(
      find.descendant(of: dock, matching: find.text('Review')),
      findsOneWidget,
    );

    await tester.tap(find.descendant(of: dock, matching: find.text('Settings')));
    await tester.pumpAndSettle();
    expect(find.text('Preferences'), findsOneWidget);
    expect(find.text('English ▾'), findsOneWidget);

    await tester.tap(find.descendant(of: dock, matching: find.text('Time flow')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start recording'));
    await tester.pumpAndSettle();
    expect(find.text('Work'), findsWidgets);
  });

  test('appVersion matches pubspec.yaml', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final match = RegExp(
      r'^version:\s*([^\s+]+)',
      multiLine: true,
    ).firstMatch(pubspec);
    expect(match, isNotNull);
    expect(appVersion, match!.group(1));
  });

  testWidgets('settings opens about page and open-source licenses', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(375, 812);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final folder = Directory.systemTemp.createTempSync('time-river-about-');
    addTearDown(() => folder.deleteSync(recursive: true));
    final store = (await tester.runAsync(
      () => RiverStore.open(File('${folder.path}/data.json')),
    ))!;
    addTearDown(store.dispose);
    await tester.pumpWidget(TimeRiverApp(store: store));
    await tester.pump();

    final dock = find.byType(prism.NavigationDock);
    await tester.tap(find.descendant(of: dock, matching: find.text('设置')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('关于 Time River'));
    await tester.pumpAndSettle();
    expect(find.text('版本 $appVersion'), findsOneWidget);
    expect(find.textContaining('MIT'), findsWidgets);
    expect(find.textContaining('prism_ui'), findsOneWidget);

    await tester.tap(find.text('开源许可'));
    await tester.pumpAndSettle();
    expect(find.text('time_river'), findsOneWidget);
    expect(find.text('prism_ui'), findsOneWidget);

    await tester.tap(find.text('prism_ui'));
    await tester.pumpAndSettle();
    expect(find.textContaining('GPL-3.0'), findsWidgets);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'active goals are selectable immediately when starting or adding a record',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(375, 812);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final folder = Directory.systemTemp.createTempSync('time-river-goals-');
      addTearDown(() => folder.deleteSync(recursive: true));
      final store = (await tester.runAsync(() async {
        final store = await RiverStore.open(File('${folder.path}/data.json'));
        await store.saveGoal(
          title: '发布版本',
          subtitle: '',
          color: RiverColor.mint,
          dailyTargetMinutes: 60,
        );
        return store;
      }))!;
      addTearDown(store.dispose);
      final goalId = store.goals.single.id;
      await tester.pumpWidget(TimeRiverApp(store: store));
      await tester.pump();

      await tester.tap(find.text('开始记录'));
      await tester.pumpAndSettle();
      expect(find.text('关联目标'), findsOneWidget);
      expect(find.text('发布版本'), findsOneWidget);
      expect(find.text('细分活动'), findsNothing);

      // Selecting only a goal hints to pick a category and marks the draft dirty.
      await tester.tap(find.text('发布版本'));
      await tester.pump();
      expect(find.text('请选择大类'), findsOneWidget);
      await tester.tap(find.byTooltip('关闭'));
      await tester.pumpAndSettle();
      expect(find.text('有未保存的更改'), findsOneWidget);
      await tester.tap(find.text('放弃更改'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('开始记录'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('发布版本'));
      await tester.pump();
      // Tapping the selected goal again clears it back to no goal.
      await tester.tap(find.text('发布版本'));
      await tester.pump();
      expect(find.text('请选择大类'), findsNothing);
      await tester.tap(find.text('发布版本'));
      await tester.pump();
      await tester.tap(find.text('工作').first);
      await tester.pumpAndSettle();
      expect(find.text('细分活动'), findsOneWidget);
      await tester.runAsync(() async {
        await tester.tap(find.byTooltip('开始计时'));
        for (var i = 0; i < 100 && store.active == null; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(store.active?.goalId, goalId);
      final runningCard = find.ancestor(
        of: find.text('结束并保存'),
        matching: find.byType(RiverCard),
      );
      expect(
        find.descendant(of: runningCard, matching: find.text('发布版本')),
        findsOneWidget,
      );

      await tester.runAsync(() async {
        await tester.tap(find.text('结束并保存'));
        for (var i = 0; i < 100 && store.active != null; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      await tester.tap(find.text('补记'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('大类'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('学习').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('关联目标'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('发布版本').last);
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(find.byTooltip('保存'));
        for (var i = 0; i < 100 && store.entries.length < 2; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(store.entries.first.goalId, goalId);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'settings shows Android Live Updates status and opens system settings',
    variant: const TargetPlatformVariant(<TargetPlatform>{
      TargetPlatform.android,
    }),
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(375, 812);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final folder = Directory.systemTemp.createTempSync(
        'time-river-live-updates-',
      );
      addTearDown(() => folder.deleteSync(recursive: true));
      final store = (await tester.runAsync(
        () => RiverStore.open(File('${folder.path}/data.json')),
      ))!;
      addTearDown(store.dispose);

      const channel = MethodChannel('timeriver/timer');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      var enabled = false;
      var opened = false;
      messenger.setMockMethodCallHandler(channel, (call) async {
        switch (call.method) {
          case 'pendingStop':
          case 'sync':
            return null;
          case 'liveUpdatesStatus':
            return {'supported': true, 'enabled': enabled};
          case 'openLiveUpdatesSettings':
            opened = true;
            return true;
        }
        throw MissingPluginException();
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      await tester.pumpWidget(TimeRiverApp(store: store));
      await tester.pump();

      final dock = find.byType(prism.NavigationDock);
      await tester.tap(find.descendant(of: dock, matching: find.text('设置')));
      await tester.pumpAndSettle();

      expect(find.text('实时更新'), findsOneWidget);
      expect(find.text('未开启'), findsOneWidget);

      await tester.tap(find.text('实时更新'));
      await tester.pump();
      expect(opened, isTrue);

      enabled = true;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.text('已开启'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'edits a running timer without stopping, syncs live surface, and switches goals seamlessly',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final folder = Directory.systemTemp.createTempSync(
        'time-river-switch-flow-',
      );
      addTearDown(() => folder.deleteSync(recursive: true));
      final store = (await tester.runAsync(() async {
        final store = await RiverStore.open(File('${folder.path}/data.json'));
        await store.saveGoal(
          title: '目标 A',
          subtitle: '',
          color: RiverColor.mint,
          dailyTargetMinutes: 60,
        );
        await store.saveGoal(
          title: '目标 B',
          subtitle: '',
          color: RiverColor.blue,
          dailyTargetMinutes: 60,
        );
        return store;
      }))!;
      addTearDown(store.dispose);
      final goalA = store.goals.firstWhere((g) => g.title == '目标 A');
      final goalB = store.goals.firstWhere((g) => g.title == '目标 B');
      final work = store.categories.first;
      final meeting = store.subcategories.firstWhere(
        (s) => s.categoryId == work.id && s.title == '会议',
      );

      const channel = MethodChannel('timeriver/timer');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final syncedPayloads = <Map<Object?, Object?>>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'sync' && call.arguments is Map) {
          syncedPayloads.add(Map<Object?, Object?>.from(call.arguments as Map));
        }
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      await tester.runAsync(
        () => store.start(work.id, subcategoryId: meeting.id, goalId: goalA.id),
      );
      final firstId = store.active!.id;

      await tester.pumpWidget(TimeRiverApp(store: store));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // Home timer card and live activity payload include subcategory.
      expect(find.text('计时中 · 工作 · 会议'), findsOneWidget);
      expect(syncedPayloads.last['title'], '工作 · 会议');
      expect(syncedPayloads.last['goal'], '目标 A');

      // Tapping the running readout opens running-edit mode (no End field, does not stop).
      await tester.tap(find.text('计时中 · 工作 · 会议'));
      await tester.pumpAndSettle();
      expect(find.text('编辑进行中'), findsOneWidget);
      expect(find.text('结束'), findsNothing);
      await tester.tap(find.text('子类'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('深度工作').last);
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(find.byTooltip('保存'));
        for (
          var i = 0;
          i < 100 && store.active?.subcategoryId == meeting.id;
          i++
        ) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(store.active?.id, firstId);
      expect(store.active?.endedAt, isNull);
      expect(find.text('计时中 · 工作 · 深度工作'), findsOneWidget);
      expect(syncedPayloads.last['title'], '工作 · 深度工作');

      // Quick-switch the goal inline from the running card pill without opening the full edit form.
      final runningCard = find.ancestor(
        of: find.text('结束并保存'),
        matching: find.byType(RiverCard),
      );
      await tester.tap(
        find.descendant(of: runningCard, matching: find.text('目标 A')),
      );
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(find.text('目标 B').last);
        await tester.pumpAndSettle();
        for (var i = 0; i < 100 && store.active?.goalId != goalB.id; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
      });
      await tester.pumpAndSettle();
      expect(store.active?.id, firstId);
      expect(store.active?.goalId, goalB.id);

      // On another tab, tapping the strip body returns to Time flow without stopping.
      final dock = find.byType(prism.NavigationDock);
      await tester.tap(find.descendant(of: dock, matching: find.text('复盘')));
      await tester.pumpAndSettle();
      expect(store.active?.id, firstId);
      await tester.tap(find.text('工作 · 深度工作'));
      await tester.pumpAndSettle();
      expect(tester.widget<prism.NavigationDock>(dock).selectedIndex, 0);
      expect(store.active?.id, firstId);

      // Tap Switch on home card and switch seamlessly back to Goal A.
      await tester.tap(find.text('切换'));
      await tester.pumpAndSettle();
      expect(find.text('切换活动'), findsOneWidget);
      await tester.tap(find.text('目标 A').last);
      await tester.pump();
      await tester.runAsync(() async {
        await tester.tap(find.byTooltip('结束当前并开始'));
        for (var i = 0; i < 100 && store.active?.id == firstId; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 520));

      final finished = store.entries.firstWhere((e) => e.id == firstId);
      final next = store.active!;
      expect(finished.endedAt, isNotNull);
      expect(next.startedAt, finished.endedAt);
      expect(next.goalId, goalA.id);
      expect(next.categoryId, work.id);
      expect(syncedPayloads.last['goal'], '目标 A');

      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'timer start form creates a goal inline and prefills last category for a linked goal',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final folder = Directory.systemTemp.createTempSync(
        'time-river-inline-goal-',
      );
      addTearDown(() => folder.deleteSync(recursive: true));
      final store = (await tester.runAsync(() async {
        final store = await RiverStore.open(File('${folder.path}/data.json'));
        final goalId = await store.saveGoal(
          title: '写周报',
          subtitle: '',
          color: RiverColor.blue,
          dailyTargetMinutes: 60,
        );
        final work = store.categories.first;
        final deep = store.subcategories.firstWhere(
          (s) => s.categoryId == work.id && s.title == '深度工作',
        );
        await store.saveEntry(
          categoryId: work.id,
          subcategoryId: deep.id,
          goalId: goalId,
          start: DateTime(2026, 11, 20, 9, 0),
          end: DateTime(2026, 11, 20, 10, 0),
        );
        return store;
      }))!;
      addTearDown(store.dispose);

      await tester.pumpWidget(TimeRiverApp(store: store));
      await tester.pump();

      // Selecting a goal with history automatically prefills its last category and subcategory.
      await tester.tap(find.text('开始记录'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('写周报'));
      await tester.pumpAndSettle();
      expect(find.text('细分活动'), findsOneWidget);
      expect(find.text('请选择大类'), findsNothing);

      // Creating a goal inline selects the new goal without losing the form.
      await tester.tap(find.text('新建目标'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, '上线新版本');
      await tester.runAsync(() async {
        await tester.tap(find.byTooltip('保存'));
        for (var i = 0; i < 100 && store.goals.length < 2; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
      });
      await tester.pumpAndSettle();
      expect(find.text('上线新版本'), findsOneWidget);

      await tester.runAsync(() async {
        await tester.tap(find.byTooltip('开始计时'));
        for (var i = 0; i < 100 && store.active == null; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
      });
      await tester.pump();
      expect(store.active?.goalId, store.goals.firstWhere((g) => g.title == '上线新版本').id);

      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
