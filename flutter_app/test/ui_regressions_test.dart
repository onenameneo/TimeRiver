import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/navigation_dock.dart' as prism;
import 'package:prism_ui/press_surface.dart' as prism;
import 'package:prism_ui/scaffold.dart' as prism;
import 'package:prism_ui/sidebar.dart' as prism;
import 'package:time_river/main.dart';
import 'package:time_river/record_forms.dart';
import 'package:time_river/river_model.dart';
import 'package:time_river/river_ui.dart';

Future<RiverStore> _launch(WidgetTester tester, Size size) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  final folder = Directory.systemTemp.createTempSync('river-ui-regression-');
  addTearDown(() => folder.deleteSync(recursive: true));
  final store = (await tester.runAsync(
    () => RiverStore.open(File('${folder.path}/data.json')),
  ))!;
  addTearDown(store.dispose);
  await tester.pumpWidget(TimeRiverApp(store: store));
  await tester.pumpAndSettle();
  return store;
}

void main() {
  setUp(() {
    TestWidgetsFlutterBinding.instance.platformDispatcher.localeTestValue =
        const Locale('zh');
  });

  testWidgets('manual record guards every dismissal once the draft changes', (
    tester,
  ) async {
    final store = await _launch(tester, const Size(375, 812));
    final manual = find.text('补记');
    final close = find.byTooltip('关闭');
    final alert = find.text('有未保存的更改');
    final category = find.text('工作');

    Future<void> open() async {
      await tester.tap(manual);
      await tester.pumpAndSettle();
      expect(find.text('必填'), findsOneWidget);
    }

    Future<void> pickCategory() async {
      await tester.tap(find.text('大类'));
      await tester.pump();
      expect(category.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(category);
      await tester.pumpAndSettle();
    }

    await open();
    await tester.tap(close);
    await tester.pumpAndSettle();
    expect(alert, findsNothing);
    expect(close, findsNothing);
    await open();
    await pickCategory();

    for (final dismiss in <Future<void> Function()>[
      () => tester.tap(close),
      () => tester.tapAt(const Offset(8, 30)),
      () => tester.drag(find.text('补记').last, const Offset(0, 350)),
      () async {
        await tester.binding.handlePopRoute();
      },
    ]) {
      await dismiss();
      await tester.pumpAndSettle();
      expect(alert, findsOneWidget);
      await tester.tap(find.text('继续编辑'));
      await tester.pumpAndSettle();
      expect(category.hitTestable(), findsOneWidget);
      expect(store.entries, isEmpty);
    }

    await tester.tap(close);
    await tester.pumpAndSettle();
    await tester.tap(find.text('放弃更改'));
    await tester.pumpAndSettle();
    expect(close, findsNothing);
    expect(store.entries, isEmpty);
    await open();
    await pickCategory();
    await tester.runAsync(() async {
      await tester.tap(close);
      await tester.pumpAndSettle();
      await tester.tap(find.text('保存'));
      for (var i = 0; i < 100 && store.entries.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
    expect(store.entries.single.title, '工作');
    for (var frame = 0; frame < 20 && close.evaluate().isNotEmpty; frame++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(alert, findsNothing);
    expect(close, findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a centered form also protects the draft on a barrier tap', (
    tester,
  ) async {
    await _launch(tester, const Size(1024, 768));
    final manual = find.text('补记');
    await tester.ensureVisible(manual);
    await tester.tap(manual);
    await tester.pumpAndSettle();
    await tester.tap(find.text('大类'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('工作'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(16, 16));
    await tester.pumpAndSettle();
    expect(find.text('有未保存的更改'), findsOneWidget);
    await tester.tap(find.text('继续编辑'));
    await tester.pumpAndSettle();
    expect(find.text('工作').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('categories and subcategories can be edited and deleted', (
    tester,
  ) async {
    final store = await _launch(tester, const Size(1024, 768));
    final navigator = tester.state<NavigatorState>(
      find.byType(Navigator).first,
    );
    navigator.push(
      MaterialPageRoute<void>(builder: (_) => CategoryManager(store: store)),
    );
    await tester.pumpAndSettle();

    final category = store.categories.first;
    final subcategory = store.subcategories.firstWhere(
      (item) => item.categoryId == category.id,
    );
    final editCategory = find.byTooltip('编辑分类').first;
    // The header's edit button edits the category without unfolding it.
    await tester.ensureVisible(editCategory);
    await tester.tap(editCategory);
    await tester.pumpAndSettle();
    expect(find.text('电脑'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), '职业');
    await tester.pump();
    await tester.runAsync(() async {
      await tester.tap(find.byTooltip('保存'));
      for (var i = 0; i < 100 && store.categories.first.title != '职业'; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
    await tester.pumpAndSettle();
    expect(store.categories.firstWhere((c) => c.id == category.id).title, '职业');

    expect(find.text('添加子类'), findsNothing);
    await tester.tap(find.text('职业').first);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(subcategory.title).first);
    await tester.tap(find.text(subcategory.title).first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '专注');
    await tester.pump();
    await tester.runAsync(() async {
      await tester.tap(find.byTooltip('保存'));
      for (
        var i = 0;
        i < 100 &&
            store.subcategories
                    .firstWhere((s) => s.id == subcategory.id)
                    .title !=
                '专注';
        i++
      ) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
    await tester.pumpAndSettle();
    expect(
      store.subcategories.firstWhere((s) => s.id == subcategory.id).title,
      '专注',
    );

    await tester.tap(find.text('专注'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('删除子类'));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.text('删除'));
      for (
        var i = 0;
        i < 100 && store.subcategories.any((s) => s.id == subcategory.id);
        i++
      ) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(store.subcategories.any((s) => s.id == subcategory.id), isFalse);
    expect(find.text('删除子类'), findsNothing);

    await tester.ensureVisible(editCategory);
    await tester.tap(editCategory);
    await tester.pumpAndSettle();
    await tester.tap(find.text('删除分类'));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.text('删除'));
      for (
        var i = 0;
        i < 100 && store.categories.any((c) => c.id == category.id);
        i++
      ) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(store.categories.any((c) => c.id == category.id), isFalse);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a historical date survives crossing the wide breakpoint', (
    tester,
  ) async {
    await _launch(tester, const Size(375, 812));
    await tester.tap(find.byTooltip('前一天'));
    await tester.pumpAndSettle();
    expect(find.text('当日记录'), findsOneWidget);

    tester.view.physicalSize = const Size(900, 700);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<prism.NavigationSidebar>(find.byType(prism.NavigationSidebar))
          .expanded,
      isTrue,
    );
    expect(find.text('当日记录'), findsOneWidget);

    tester.view.physicalSize = const Size(844, 390);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<prism.NavigationSidebar>(find.byType(prism.NavigationSidebar))
          .expanded,
      isFalse,
    );
    expect(find.text('当日记录'), findsOneWidget);

    tester.view.physicalSize = const Size(375, 812);
    await tester.pumpAndSettle();
    expect(find.text('当日记录'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'reduced motion expands and collapses summary content immediately',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MediaQuery(
              data: const MediaQueryData(disableAnimations: true),
              child: const RiverExpansion(label: '展开摘要', child: Text('摘要内容')),
            ),
          ),
        ),
      );
      final header = find.text('展开摘要');
      await tester.tap(header);
      await tester.pump();
      expect(find.text('摘要内容').hitTestable(), findsOneWidget);
      await tester.tap(header);
      await tester.pump();
      expect(find.text('摘要内容'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('category headers fit at 2x and expose one full-row action', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final store = await _launch(tester, const Size(640, 320));
    final navigator = tester.state<NavigatorState>(
      find.byType(Navigator).first,
    );
    navigator.push(
      MaterialPageRoute<void>(builder: (_) => CategoryManager(store: store)),
    );
    await tester.pumpAndSettle();

    final category = find.text(store.categories.first.title).first;
    final indicator = find.byIcon(Icons.play_arrow_rounded).first;
    final row = tester.getSemantics(category);
    expect(
      row,
      isSemantics(
        hasTapAction: true,
        hasExpandedState: true,
        isExpanded: false,
      ),
    );
    expect(row.rect.width, greaterThanOrEqualTo(48));
    expect(row.rect.height, greaterThanOrEqualTo(48));
    expect(
      row.getSemanticsData().label,
      contains(store.categories.first.title),
    );
    expect(
      find.ancestor(of: indicator, matching: find.byType(prism.PressSurface)),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    await tester.tap(indicator);
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(category),
      isSemantics(hasTapAction: true, hasExpandedState: true, isExpanded: true),
    );
    expect(find.text('添加子类'), findsOneWidget);
    await tester.tap(category);
    await tester.pumpAndSettle();
    expect(find.text('添加子类'), findsNothing);
    expect(tester.takeException(), isNull);
    semantics.dispose();
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'reflection note editor is not obscured by floating navigation when keyboard is open',
    (tester) async {
      addTearDown(tester.view.resetViewInsets);
      final store = await _launch(tester, const Size(375, 812));
      await tester.runAsync(() => store.start(store.categories.first.id));
      await tester.pumpAndSettle();

      await tester.tap(find.text('复盘'));
      await tester.pumpAndSettle();
      expect(find.byType(RiverElapsed).hitTestable(), findsOneWidget);

      final note = find.byKey(const ValueKey('reflection-note'));
      await tester.ensureVisible(note);
      await tester.pumpAndSettle();
      await tester.tap(note);
      await tester.pump();

      const keyboardHeight = 300.0;
      tester.view.viewInsets = const FakeViewPadding(bottom: keyboardHeight);
      await tester.pumpAndSettle();

      final dock = find.byType(prism.NavigationDock);
      expect(dock.hitTestable(), findsNothing);
      expect(find.byType(RiverElapsed).hitTestable(), findsNothing);

      await tester.enterText(note, '第一行\n第二行');
      await tester.pumpAndSettle();
      final noteRect = tester.getRect(note);
      expect(
        noteRect.bottom,
        lessThanOrEqualTo(812 - keyboardHeight),
        reason: 'Reflection note $noteRect extends under the keyboard',
      );
      expect(note.hitTestable(), findsOneWidget);

      // Closing the keyboard restores the navigation dock and timer strip cleanly.
      await tester.tap(find.text('完成'));
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(dock.hitTestable(), findsOneWidget);
      expect(find.byType(RiverElapsed).hitTestable(), findsOneWidget);
      await tester.tap(find.text('时间流'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'secondary RiverPage screens clear their floating app bar',
    (tester) async {
      addTearDown(tester.view.resetPadding);
      tester.view.padding = const FakeViewPadding(top: 44);
      final store = await _launch(tester, const Size(375, 812));
      await tester.runAsync(
        () => store.saveGoal(
          title: '布局检查目标',
          subtitle: '副标题',
          color: RiverColor.blue,
          dailyTargetMinutes: 60,
        ),
      );
      await tester.pumpAndSettle();

      void expectClearsAppBar(Finder contentFinder, String page) {
        final appBarRect = tester.getRect(find.byType(prism.AppBar).last);
        final contentRect = tester.getRect(contentFinder);
        expect(
          contentRect.top,
          greaterThanOrEqualTo(appBarRect.bottom),
          reason: '$page content $contentRect overlaps AppBar $appBarRect',
        );
      }

      final dock = find.byType(prism.NavigationDock);
      await tester.tap(find.descendant(of: dock, matching: find.text('设置')));
      await tester.pumpAndSettle();
      expectClearsAppBar(find.byType(RiverGroup).first, 'SettingsPage');

      await tester.tap(find.text('外观'));
      await tester.pumpAndSettle();
      expectClearsAppBar(find.byType(RiverCard).first, 'AppearancePage');
      await tester.tap(find.byTooltip('返回'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('目标管理'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('布局检查目标'));
      await tester.pumpAndSettle();
      expectClearsAppBar(find.byType(RiverCard).first, 'GoalDetailPage');
      await tester.tap(find.byTooltip('返回'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('返回'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('关于 Time River'));
      await tester.pumpAndSettle();
      expectClearsAppBar(find.byType(RiverCard).first, 'AboutPage');

      await tester.tap(find.text('开源许可'));
      await tester.pumpAndSettle();
      expectClearsAppBar(
        find.byType(RiverGroup).first,
        'OpenSourceLicensesPage',
      );

      await tester.tap(find.text('prism_ui'));
      await tester.pumpAndSettle();
      expectClearsAppBar(
        find.byType(RiverCard).first,
        'PackageLicenseDetailPage',
      );

      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
