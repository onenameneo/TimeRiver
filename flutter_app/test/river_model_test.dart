import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:time_river/river_model.dart';

void main() {
  late Directory folder;
  late File file;
  late DateTime now;
  late RiverStore store;

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('time-river-model-');
    file = File('${folder.path}/river.json');
    now = DateTime(2026, 11, 23, 0, 30);
    store = await RiverStore.open(file, now: () => now);
  });
  tearDown(() async {
    store.dispose();
    await folder.delete(recursive: true);
  });

  test(
    'cross-midnight boundaries, percent denominators, and overlap checks',
    () async {
      final work = store.categories.first;
      final start = DateTime(2026, 11, 22, 23, 30);
      await store.saveEntry(categoryId: work.id, start: start, end: now);
      expect(TimePeriod.day.span(start).total(store.entries), 1800);
      expect(TimePeriod.day.span(now).total(store.entries), 1800);
      expect(TimePeriod.week.key(start), 'week:2026-11-16');
      expect(TimePeriod.week.key(now), 'week:2026-11-23');
      expect(TimePeriod.day.denominator(now), 86400);
      expect(TimePeriod.month.denominator(DateTime(2024, 2)), 29 * 86400);
      expect(
        store.saveEntry(categoryId: work.id, start: start, end: now),
        throwsA(isA<RiverInputError>()),
      );
      expect(store.entries, hasLength(1));
    },
  );

  test('one active timer survives restart and stale stop is ignored', () async {
    final work = store.categories.first;
    await store.start(work.id);
    final id = store.active!.id;
    now = now.add(const Duration(minutes: 25));
    final today = TimePeriod.day.span(now);
    expect(today.total(store.entries), 0);
    expect(today.seconds(store.active!, runningAt: now), 1500);
    await expectLater(store.start(work.id), throwsA(isA<RiverInputError>()));
    await store.stop('stale');
    expect(store.active?.id, id);

    final reopened = await RiverStore.open(file, now: () => now);
    addTearDown(reopened.dispose);
    expect(reopened.active?.id, id);
    await reopened.stop(id, at: now.subtract(const Duration(minutes: 5)));
    expect(reopened.active, isNull);
    expect(today.total(reopened.entries), 1200);
    await reopened.stop(id);
    expect(today.total(reopened.entries), 1200);
  });

  test(
    'serialized writes preserve note keys, categories, goals and settings',
    () async {
      await Future.wait([
        store.saveNote('day:2026-11-23', '第一版'),
        store.addCategory('写作', 'book', RiverColor.teal),
        store.saveNote('day:2026-11-23', '最后一次编辑'),
        store.saveGoal(
          title: '故事',
          subtitle: '',
          color: RiverColor.purple,
          dailyTargetMinutes: 120,
        ),
        store.setAppearance(RiverAppearance.dark),
      ]);
      final goal = store.goals.single;
      await store.addSubcategory(store.categories.last.id, '小说');
      await store.toggleGoal(goal.id);
      final restored = await RiverStore.open(file);
      addTearDown(restored.dispose);
      expect(restored.notes['day:2026-11-23'], '最后一次编辑');
      expect(restored.categories.last.title, '写作');
      expect(restored.subcategories.last.title, '小说');
      expect(restored.goals.single.completedAt, now);
      expect(restored.appearance, RiverAppearance.dark);
    },
  );

  test(
    'old snapshots default to system language and keep their records',
    () async {
      await store.start(store.categories.first.id);
      final id = store.active!.id;
      final old = await RiverStore.open(file);
      addTearDown(old.dispose);
      expect(old.language, RiverLanguage.system);
      await old.setLanguage(RiverLanguage.simplifiedChinese);
      await Future.wait([
        old.setAppearance(RiverAppearance.dark),
        old.setAppearance(RiverAppearance.light),
      ]);
      final restored = await RiverStore.open(file);
      addTearDown(restored.dispose);
      expect(restored.language, RiverLanguage.simplifiedChinese);
      expect(restored.appearance, RiverAppearance.light);
      expect(restored.active?.id, id);
    },
  );

  test('unreadable data remains untouched', () async {
    const unsupported = '{"version":999}';
    await file.writeAsString(unsupported);
    await expectLater(RiverStore.open(file), throwsFormatException);
    expect(await file.readAsString(), unsupported);
  });
}
