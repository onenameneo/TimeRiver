import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:prism_ui/navigation_dock.dart' as prism;
import 'package:time_river/main.dart';
import 'package:time_river/river_model.dart';

const _prefix = String.fromEnvironment('SHOT_PREFIX', defaultValue: 'device');
const _full = bool.fromEnvironment('SHOT_FULL', defaultValue: true);
const _english = String.fromEnvironment('SHOT_LANG') == 'en';
const _timeFlow = _english ? 'Time flow' : '时间流';
const _review = _english ? 'Review' : '复盘';
const _settings = _english ? 'Settings' : '设置';
const _week = _english ? 'Week' : '周';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('capture README screenshots', (tester) async {
    final folder = Directory.systemTemp.createTempSync('time-river-shots-');
    addTearDown(() => folder.deleteSync(recursive: true));
    final store = (await tester.runAsync(
      () => RiverStore.open(File('${folder.path}/river-v1.json')),
    ))!;
    addTearDown(store.dispose);
    await tester.runAsync(() async {
      await store.setLanguage(
        _english ? RiverLanguage.english : RiverLanguage.simplifiedChinese,
      );
      await _seed(store, DateTime.now());
    });

    await tester.pumpWidget(TimeRiverApp(store: store));
    await _settle(tester);
    await binding.takeScreenshot('$_prefix-home');
    if (!_full) return;

    final dock = find.byType(prism.NavigationDock);
    Finder tab(String label) =>
        find.descendant(of: dock, matching: find.text(label));

    await tester.tap(tab(_review));
    await _settle(tester);
    await binding.takeScreenshot('$_prefix-review-day');
    await tester.tap(find.text(_week));
    await _settle(tester);
    await binding.takeScreenshot('$_prefix-review-week');

    await tester.tap(tab(_settings));
    await _settle(tester);
    await binding.takeScreenshot('$_prefix-settings');

    await tester.runAsync(() => store.setAppearance(RiverAppearance.dark));
    await tester.tap(tab(_timeFlow));
    await _settle(tester);
    await binding.takeScreenshot('$_prefix-home-dark');
  });
}

// Fixed pumps instead of pumpAndSettle: the river scene keeps animating.
Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(const Duration(milliseconds: 700));
}

Future<void> _seed(RiverStore store, DateTime now) async {
  final categories = {for (final c in store.categories) c.title: c};
  final subcategories = {for (final s in store.subcategories) s.title: s};

  Future<void> add(
    String categoryTitle,
    String? subcategoryTitle,
    DateTime start,
    DateTime end,
  ) async {
    final category = categories[categoryTitle]!;
    final subcategory = subcategories[subcategoryTitle];
    await store.saveEntry(
      categoryId: category.id,
      subcategoryId: subcategory?.categoryId == category.id
          ? subcategory!.id
          : null,
      start: start,
      end: end,
    );
  }

  for (var back = 6; back >= 1; back--) {
    final day = DateTime(now.year, now.month, now.day - back);
    DateTime at(int hour, int minute) =>
        DateTime(day.year, day.month, day.day, hour, minute);
    await add('工作', '深度工作', at(9, 0), at(10, 35));
    await add('学习', '阅读', at(11, 0), at(11, 50));
    await add('饮食', '用餐', at(12, 10), at(12, 50));
    await add('工作', '会议', at(14, 0), at(15, 10));
    await add('工作', '沟通', at(15, 30), at(16, 30));
    await add('运动', '散步', at(17, 0), at(17, 45));
    await add('娱乐', '影音', at(19, 0), at(20, 0));
    await add('休息', '放松', at(21, 0), at(21, 40));
  }

  // Walk back from now so today's river has content at any hour.
  final today = DateTime(now.year, now.month, now.day);
  var end = now.subtract(const Duration(minutes: 5));
  const blocks = [
    ('工作', '会议', 70),
    ('工作', '深度工作', 95),
    ('学习', '阅读', 50),
    ('饮食', '用餐', 40),
    ('休息', '放松', 25),
    ('运动', '散步', 45),
    ('娱乐', '影音', 60),
  ];
  for (final (category, subcategory, minutes) in blocks) {
    final start = end.subtract(Duration(minutes: minutes + 5));
    if (start.isBefore(today)) break;
    await add(category, subcategory, start, end);
    end = start.subtract(const Duration(minutes: 5));
  }

  await store.saveNote(
    TimePeriod.day.key(now),
    _english
        ? 'Finished the two most important things this afternoon and kept a little time for a walk.'
        : '下午完成了这周最重要的两件事，晚上留一点时间散步。',
  );
  await store.saveNote(
    TimePeriod.week.key(now),
    _english
        ? 'Work blocks felt solid this week; reading time could be steadier.'
        : '这一周的工作块比较完整，阅读时间还可以再稳定一些。',
  );
}
