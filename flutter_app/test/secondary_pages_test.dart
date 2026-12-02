import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/list_row.dart' as prism;
import 'package:prism_ui/theme_data.dart' as prism;
import 'package:prism_ui/view_scope.dart' as prism;
import 'package:time_river/app_localizations.dart';
import 'package:time_river/goals.dart';
import 'package:time_river/insights.dart';
import 'package:time_river/river_model.dart';
import 'package:time_river/river_ui.dart';

String shortDate(DateTime date) => '${date.month}月${date.day}日';

void main() {
  setUp(() {
    TestWidgetsFlutterBinding.instance.platformDispatcher.localeTestValue =
        const Locale('zh');
  });

  late Directory directory;
  late RiverStore store;
  late DateTime now;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('river-secondary-');
    now = DateTime.now();
    store = await RiverStore.open(
      File('${directory.path}/river.json'),
      now: () => now,
    );
  });
  tearDown(() async {
    store.dispose();
    await directory.delete(recursive: true);
  });

  Widget host(
    Widget page, {
    bool reduceMotion = true,
    Brightness brightness = Brightness.light,
  }) {
    final theme = riverTheme(brightness);
    return MaterialApp(
      theme: theme,
      builder: (context, child) => prism.Theme(
        data: prism.ThemeData(brightness: brightness),
        child: MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(disableAnimations: reduceMotion),
          child: prism.ViewScope(
            size: MediaQuery.sizeOf(context),
            isMobile: true,
            child: child!,
          ),
        ),
      ),
      locale: const Locale('zh'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        ...GlobalMaterialLocalizations.delegates,
        AppLocalizations.delegate,
        RiverUiLocalizations.delegate,
      ],
      home: Scaffold(body: page),
    );
  }

  Future<void> back(WidgetTester tester) async {
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
  }

  Future<void> tapAndSave(WidgetTester tester, Finder button) async {
    await tester.runAsync(() async {
      await tester.tap(button);
      await store.saveNote('test-barrier', '');
    });
    await tester.pumpAndSettle();
  }

  testWidgets(
    'create, edit, complete and reopen a goal without losing records',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(375, 740));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      TimeEntry? edited;
      await tester.pumpWidget(
        host(GoalsPage(store: store, onEditEntry: (entry) => edited = entry)),
      );
      await tester.tap(find.text('添加第一个目标'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, '  第一件事  ');
      await tapAndSave(tester, find.byTooltip('保存'));
      final goal = store.goals.single;
      expect(goal.title, '第一件事');
      expect(goal.dailyTargetMinutes, 120);
      await tester.runAsync(
        () => store.saveEntry(
          categoryId: store.categories.first.id,
          goalId: goal.id,
          start: now.subtract(const Duration(minutes: 35)),
          end: now.subtract(const Duration(minutes: 5)),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('第一件事'));
      await tester.pumpAndSettle();
      expect(find.text('30 分钟'), findsWidgets);
      expect(find.textContaining('每日目标'), findsOneWidget);
      await tester.tap(find.text('编辑'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, '改名后');
      await tapAndSave(tester, find.byTooltip('保存'));
      expect(store.entries.single.goalId, goal.id);
      expect(find.text('改名后'), findsWidgets);

      await tapAndSave(tester, find.text('标记完成'));
      expect(store.goals.single.completedAt, isNotNull);
      expect(find.text('撤销完成'), findsOneWidget);
      await back(tester);
      await tester.pumpAndSettle();
      await tester.tap(find.text('已完成目标'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('改名后'));
      await tester.pumpAndSettle();
      await tapAndSave(tester, find.text('撤销完成'));
      expect(store.goals.single.completedAt, isNull);
      final tile = find.byType(prism.ListRow).last;
      await tester.scrollUntilVisible(tile, 160);
      await tester.tap(tile);
      expect(edited?.id, store.entries.single.id);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'period notes save independently and category and trend drill down',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(375, 740));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final day = civilDay(now);
      final category = store.categories.first;
      final child = store.subcategories.firstWhere(
        (item) => item.categoryId == category.id,
      );
      await tester.runAsync(() async {
        await store.saveGoal(
          title: '期内投入',
          subtitle: '',
          color: RiverColor.mint,
          dailyTargetMinutes: 90,
        );
        final goalId = store.goals.single.id;
        await store.saveEntry(
          categoryId: category.id,
          subcategoryId: child.id,
          goalId: goalId,
          start: day.subtract(const Duration(hours: 1)),
          end: day,
        );
        await store.toggleGoal(goalId);
      });
      final effectiveDay = TimePeriod.day.move(day, -1);
      TimeEntry? edited;
      await tester.pumpWidget(
        host(
          InsightsPage(store: store, onEditEntry: (entry) => edited = entry),
          brightness: Brightness.dark,
          reduceMotion: false,
        ),
      );
      await tester.tap(find.byTooltip('上一个周期'));
      await tester.pumpAndSettle();
      final note = find.byKey(const ValueKey('reflection-note'));
      await tester.ensureVisible(note);
      await tester.runAsync(() async {
        await tester.enterText(note, '当天复盘');
        await store.saveNote('test-barrier', '');
      });
      await tester.pumpAndSettle();
      expect(store.notes[TimePeriod.day.key(effectiveDay)], '当天复盘');
      await tester.ensureVisible(find.text('周'));
      await tester.tap(find.text('周'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(note);
      await tester.runAsync(() async {
        await tester.enterText(note, '每周复盘');
        await store.saveNote('test-barrier', '');
      });
      await tester.pumpAndSettle();
      expect(store.notes[TimePeriod.week.key(effectiveDay)], '每周复盘');
      final ring = find.byKey(const ValueKey('reflection-ring'));
      await tester.ensureVisible(ring);
      final top = tester.getRect(ring).topCenter;
      await tester.tapAt(top + const Offset(1.6, 8));
      await tester.pumpAndSettle();
      expect(find.text('记录明细'), findsOneWidget);
      await back(tester);
      await tester.pumpAndSettle();
      final legend = find.text(category.title);
      await tester.ensureVisible(legend);
      await tester.tap(legend);
      await tester.pumpAndSettle();
      await tester.tap(find.text(child.title));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(prism.ListRow));
      expect(edited?.id, store.entries.single.id);
      await back(tester);
      await tester.pumpAndSettle();
      await back(tester);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('更多统计'));
      await tester.tap(find.text('更多统计'));
      await tester.pumpAndSettle();
      final goalStats = find.text('期内投入 · 已完成');
      await tester.ensureVisible(goalStats);
      await tester.tap(goalStats);
      await tester.pumpAndSettle();
      expect(find.text('本期投入'), findsOneWidget);
      expect(find.text('累计投入 1 小时 0 分'), findsOneWidget);
      await back(tester);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('每日明细'));
      await tester.tap(find.text('每日明细'));
      await tester.pumpAndSettle();
      final date = find.text(shortDate(effectiveDay));
      await tester.ensureVisible(date);
      await tester.tap(date);
      await tester.pumpAndSettle();
      expect(find.text('已记录'), findsOneWidget);
      expect(find.text('1 小时 0 分'), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'goal form picks preset swatches visually and supports custom colors',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(375, 740));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        host(GoalsPage(store: store, onEditEntry: (_) {})),
      );
      await tester.tap(find.text('添加第一个目标'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField).first, '自定义目标');
      // Preset color swatches are directly tappable without opening a text list.
      await tester.tap(find.byKey(const ValueKey('goal-color-purple')));
      await tester.pumpAndSettle();
      expect(find.text('紫色'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('goal-custom-color')));
      await tester.pumpAndSettle();
      final hueSlider = find.byKey(const ValueKey('goal-hue-slider'));
      expect(hueSlider, findsOneWidget);
      expect(find.byKey(const ValueKey('goal-sat-slider')), findsOneWidget);
      expect(find.byKey(const ValueKey('goal-light-slider')), findsOneWidget);

      await tester.drag(hueSlider, const Offset(-90, 0));
      await tester.pumpAndSettle();
      final hexText = tester
          .widget<Text>(find.byKey(const ValueKey('goal-custom-hex')))
          .data!;
      final expectedRgb = int.parse(hexText.substring(1), radix: 16);

      await tapAndSave(tester, find.byTooltip('保存'));
      final saved = store.goals.single;
      expect(saved.customRgb, expectedRgb);
      final flag = tester.widget<Icon>(find.byIcon(Icons.flag_rounded).last);
      expect(flag.color, Color(0xff000000 | expectedRgb));

      // Reopen edit form, check custom color is preserved, then switch to preset.
      await tester.tap(find.text('自定义目标'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('编辑'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('goal-custom-color')));
      await tester.pumpAndSettle();
      expect(find.text(hexText), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('goal-color-blue')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('goal-hue-slider')), findsNothing);
      await tapAndSave(tester, find.byTooltip('保存'));
      expect(store.goals.single.customRgb, isNull);
      expect(store.goals.single.color, RiverColor.blue);
      expect(tester.takeException(), isNull);
    },
  );
}
