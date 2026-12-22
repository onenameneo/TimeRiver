import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

enum RiverColor {
  blue,
  purple,
  peach,
  mint,
  pink,
  green,
  indigo,
  red,
  amber,
  teal,
}

enum RiverAppearance { system, light, dark }

enum RiverGlass { none, standard, ultra }

enum RiverLanguage { system, simplifiedChinese, english }

DateTime _date(Object? value) =>
    DateTime.fromMillisecondsSinceEpoch(value as int);
int? _millis(DateTime? date) => date?.millisecondsSinceEpoch;
final _random = math.Random.secure();
String _id() {
  final bytes = List.generate(16, (_) => _random.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

typedef _Json = Map<String, Object?>;

class ActivityCategory {
  const ActivityCategory(this.id, this.title, this.symbol, this.color);
  final String id, title, symbol;
  final RiverColor color;

  factory ActivityCategory._fromJson(_Json json) => ActivityCategory(
    json['id'] as String,
    json['title'] as String,
    json['symbol'] as String,
    RiverColor.values.byName(json['color'] as String),
  );
  _Json _toJson() => {
    'id': id,
    'title': title,
    'symbol': symbol,
    'color': color.name,
  };
}

class ActivitySubcategory {
  const ActivitySubcategory(this.id, this.categoryId, this.title);
  final String id, categoryId, title;

  factory ActivitySubcategory._fromJson(_Json json) => ActivitySubcategory(
    json['id'] as String,
    json['categoryId'] as String,
    json['title'] as String,
  );
  _Json _toJson() => {'id': id, 'categoryId': categoryId, 'title': title};
}

class TimeEntry {
  const TimeEntry({
    required this.id,
    required this.title,
    required this.categoryId,
    this.subcategoryId,
    this.goalId,
    required this.startedAt,
    this.endedAt,
  });
  final String id, title, categoryId;
  final String? subcategoryId, goalId;
  final DateTime startedAt;
  final DateTime? endedAt;

  factory TimeEntry._fromJson(_Json json) => TimeEntry(
    id: json['id'] as String,
    title: json['title'] as String,
    categoryId: json['categoryId'] as String,
    subcategoryId: json['subcategoryId'] as String?,
    goalId: json['goalId'] as String?,
    startedAt: _date(json['startedAt']),
    endedAt: json['endedAt'] == null ? null : _date(json['endedAt']),
  );
  _Json _toJson() => {
    'id': id,
    'title': title,
    'categoryId': categoryId,
    'subcategoryId': subcategoryId,
    'goalId': goalId,
    'startedAt': _millis(startedAt),
    'endedAt': _millis(endedAt),
  };

  TimeEntry withTitle(String title) => TimeEntry(
    id: id,
    title: title,
    categoryId: categoryId,
    subcategoryId: subcategoryId,
    goalId: goalId,
    startedAt: startedAt,
    endedAt: endedAt,
  );
}

class Goal {
  const Goal({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.color,
    this.customRgb,
    required this.dailyTargetMinutes,
    required this.createdAt,
    this.completedAt,
  });
  final String id, title, subtitle;
  final RiverColor color;
  final int? customRgb;
  final int dailyTargetMinutes;
  final DateTime createdAt;
  final DateTime? completedAt;

  factory Goal._fromJson(_Json json) => Goal(
    id: json['id'] as String,
    title: json['title'] as String,
    subtitle: json['subtitle'] as String,
    color: RiverColor.values.byName(json['color'] as String),
    customRgb: json['customRgb'] as int?,
    dailyTargetMinutes: json['dailyTargetMinutes'] as int,
    createdAt: _date(json['createdAt']),
    completedAt: json['completedAt'] == null
        ? null
        : _date(json['completedAt']),
  );
  _Json _toJson() => {
    'id': id,
    'title': title,
    'subtitle': subtitle,
    'color': color.name,
    if (customRgb != null) 'customRgb': customRgb,
    'dailyTargetMinutes': dailyTargetMinutes,
    'createdAt': _millis(createdAt),
    'completedAt': _millis(completedAt),
  };
}

const _defaults = [
  ('工作', 'laptopcomputer', RiverColor.blue, ['深度工作', '会议', '沟通']),
  ('学习', 'book.closed', RiverColor.purple, ['阅读', '课程', '练习']),
  ('休息', 'leaf', RiverColor.mint, ['放松', '放空', '冥想']),
  ('睡眠', 'moon.zzz', RiverColor.indigo, ['夜间睡眠', '午睡']),
  ('娱乐', 'gamecontroller', RiverColor.red, ['游戏', '影音', '兴趣']),
  ('运动', 'figure.run', RiverColor.green, ['散步', '有氧', '力量']),
  ('社交', 'person.2', RiverColor.pink, ['家人', '朋友', '聚会']),
  ('饮食', 'fork.knife', RiverColor.amber, ['用餐', '做饭', '茶歇']),
  ('通勤', 'tram.fill', RiverColor.teal, ['步行', '公共交通', '驾车']),
  ('生活事务', 'house', RiverColor.peach, ['家务', '购物', '就医']),
];
String _defaultId(int i) =>
    'A1000000-0000-0000-0000-${(i + 1).toString().padLeft(12, '0')}';

class RiverStore extends ChangeNotifier {
  RiverStore._(this._file, this._now, this._data);

  final File _file;
  final DateTime Function() _now;
  _Json _data;
  final _parsed = <String, List<Object>>{};
  Future<void> _tail = Future.value();

  static Future<RiverStore> open(File file, {DateTime Function()? now}) async {
    if (await file.exists()) {
      final data = jsonDecode(await file.readAsString()) as _Json;
      if (data['version'] != 1) throw const FormatException('无法读取此版本的记录');
      final store = RiverStore._(file, now ?? DateTime.now, data);
      // Reject unreadable snapshots instead of seeding over user data.
      store.categories;
      store.subcategories;
      store.entries;
      store.goals;
      store.notes;
      store.appearance;
      store.themeColor;
      store.glass;
      store.language;
      return store;
    }
    return RiverStore._(file, now ?? DateTime.now, {
      'version': 1,
      'categories': [
        for (final (i, item) in _defaults.indexed)
          ActivityCategory(_defaultId(i), item.$1, item.$2, item.$3)._toJson(),
      ],
      'subcategories': [
        for (final (i, item) in _defaults.indexed)
          for (final (j, title) in item.$4.indexed)
            ActivitySubcategory(
              '${_defaultId(i)}-$j',
              _defaultId(i),
              title,
            )._toJson(),
      ],
      'goals': <_Json>[],
      'entries': <_Json>[],
      'notes': <String, String>{},
      'appearance': 'system',
    });
  }

  List<T> _rows<T extends Object>(String key, T Function(_Json) parse) =>
      _parsed.putIfAbsent(
        key,
        () =>
            List<T>.unmodifiable((_data[key] as List).cast<_Json>().map(parse)),
      ) as List<T>;
  List<TimeEntry> get entries => _rows('entries', TimeEntry._fromJson);
  List<ActivityCategory> get categories =>
      _rows('categories', ActivityCategory._fromJson);
  List<ActivitySubcategory> get subcategories =>
      _rows('subcategories', ActivitySubcategory._fromJson);
  List<Goal> get goals => _rows('goals', Goal._fromJson);
  Map<String, String> get notes => Map.unmodifiable(_data['notes'] as Map);
  RiverAppearance get appearance =>
      RiverAppearance.values.byName(_data['appearance'] as String);
  RiverColor get themeColor =>
      RiverColor.values.byName(_data['themeColor'] as String? ?? 'mint');
  RiverGlass get glass =>
      RiverGlass.values.byName(_data['glass'] as String? ?? 'standard');
  RiverLanguage get language =>
      RiverLanguage.values.byName(_data['language'] as String? ?? 'system');
  TimeEntry? get active => entries.where((e) => e.endedAt == null).firstOrNull;

  ActivityCategory categoryFor(TimeEntry entry) =>
      categories.where((c) => c.id == entry.categoryId).firstOrNull ??
      ActivityCategory(entry.categoryId, entry.title, 'house', RiverColor.mint);
  ActivitySubcategory? subcategoryFor(TimeEntry entry) => entry.subcategoryId == null
      ? null
      : subcategories.where((s) => s.id == entry.subcategoryId).firstOrNull;
  Goal? goalFor(TimeEntry entry) =>
      goals.where((g) => g.id == entry.goalId).firstOrNull;

  /// Active goals ordered by most recent linked record (then newest created).
  /// When [includeCompleted] is true, completed goals follow by completion date.
  List<Goal> goalsByRecentUsage({bool includeCompleted = false}) {
    final lastUsed = <String, DateTime>{};
    for (final entry in entries) {
      final goalId = entry.goalId;
      if (goalId == null) continue;
      final stamp = entry.endedAt ?? entry.startedAt;
      final previous = lastUsed[goalId];
      if (previous == null || stamp.isAfter(previous)) {
        lastUsed[goalId] = stamp;
      }
    }
    final activeGoals = goals.where((g) => g.completedAt == null).toList()
      ..sort((a, b) {
        final aUsed = lastUsed[a.id];
        final bUsed = lastUsed[b.id];
        if (aUsed != null && bUsed != null) {
          final order = bUsed.compareTo(aUsed);
          if (order != 0) return order;
        } else if (aUsed != null || bUsed != null) {
          return aUsed != null ? -1 : 1;
        }
        return b.createdAt.compareTo(a.createdAt);
      });
    if (!includeCompleted) return activeGoals;
    final completedGoals = goals.where((g) => g.completedAt != null).toList()
      ..sort((a, b) {
        final order = b.completedAt!.compareTo(a.completedAt!);
        return order != 0 ? order : b.createdAt.compareTo(a.createdAt);
      });
    return [...activeGoals, ...completedGoals];
  }

  /// Most recently used category (and valid subcategory) for [goalId], if any.
  ({String categoryId, String? subcategoryId})? lastCategoryForGoal(
    String goalId,
  ) {
    TimeEntry? latest;
    DateTime? latestStamp;
    for (final entry in entries) {
      if (entry.goalId != goalId) continue;
      if (!categories.any((c) => c.id == entry.categoryId)) continue;
      final stamp = entry.endedAt ?? entry.startedAt;
      if (latestStamp == null || stamp.isAfter(latestStamp)) {
        latest = entry;
        latestStamp = stamp;
      }
    }
    if (latest == null) return null;
    final subId = latest.subcategoryId;
    final validSub = subId != null &&
        subcategories.any(
          (s) => s.id == subId && s.categoryId == latest!.categoryId,
        );
    return (
      categoryId: latest.categoryId,
      subcategoryId: validSub ? subId : null,
    );
  }

  /// Suggested non-overlapping range when adding a past record on [date].
  ({DateTime start, DateTime end}) suggestedBackfillRange(DateTime date) {
    final now = _now();
    final day = civilDay(date);
    if (day != civilDay(now)) {
      final end = DateTime(date.year, date.month, date.day, 13);
      return (start: end.subtract(const Duration(hours: 1)), end: end);
    }
    final current = active;
    final end = current != null && current.startedAt.isAfter(day)
        ? current.startedAt
        : now;
    DateTime? latestEnd;
    for (final entry in entries) {
      final ended = entry.endedAt;
      if (ended == null || !ended.isBefore(end)) continue;
      if (latestEnd == null || ended.isAfter(latestEnd)) {
        latestEnd = ended;
      }
    }
    final fallbackStart = end.subtract(const Duration(hours: 1));
    if (latestEnd != null &&
        !latestEnd.isBefore(day) &&
        end.difference(latestEnd) <= const Duration(hours: 4)) {
      return (start: latestEnd, end: end);
    }
    if (latestEnd != null && latestEnd.isAfter(fallbackStart)) {
      return (start: latestEnd, end: end);
    }
    return (start: fallbackStart, end: end);
  }

  Future<void> _change(_Json? Function() change) {
    final result = _tail.then((_) async {
      final patch = change();
      if (patch == null) return;
      final next = {..._data, ...patch};
      final temp = File('${_file.path}.tmp');
      await temp.writeAsString(jsonEncode(next), flush: true);
      await temp.rename(_file.path);
      _data = next;
      patch.keys.forEach(_parsed.remove);
      notifyListeners();
    });
    _tail = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  RiverInputError? entryError({
    String? id,
    required String? categoryId,
    String? subcategoryId,
    String? goalId,
    required DateTime start,
    required DateTime end,
  }) {
    if (!categories.any((c) => c.id == categoryId)) {
      return const RiverInputError(RiverErrorCode.missingCategory);
    }
    if (subcategoryId != null &&
        !subcategories.any(
          (c) => c.id == subcategoryId && c.categoryId == categoryId,
        )) {
      return const RiverInputError(RiverErrorCode.wrongSubcategory);
    }
    if (goalId != null && !goals.any((g) => g.id == goalId)) {
      return const RiverInputError(RiverErrorCode.invalidGoal);
    }
    if (!end.isAfter(start)) {
      return const RiverInputError(RiverErrorCode.endNotAfterStart);
    }
    final now = _now();
    if (end.isAfter(now)) {
      return const RiverInputError(RiverErrorCode.endInFuture);
    }
    final conflict = _conflict(id, start, end, now);
    if (conflict != null) {
      return RiverInputError(
        RiverErrorCode.overlap,
        categoryId: conflict.categoryId,
        title: conflict.title,
        start: conflict.startedAt,
        end: conflict.endedAt ?? now,
      );
    }
    return null;
  }

  TimeEntry? _conflict(
    String? id,
    DateTime start,
    DateTime end,
    DateTime now,
  ) => entries
      .where(
        (e) =>
            e.id != id &&
            e.startedAt.isBefore(end) &&
            (e.endedAt ?? now).isAfter(start),
      )
      .firstOrNull;

  Future<void> saveEntry({
    String? id,
    required String categoryId,
    String? subcategoryId,
    String? goalId,
    required DateTime start,
    required DateTime end,
  }) => _change(() {
    final error = entryError(
      id: id,
      categoryId: categoryId,
      subcategoryId: subcategoryId,
      goalId: goalId,
      start: start,
      end: end,
    );
    if (error != null) throw error;
    final category = categories.firstWhere((c) => c.id == categoryId);
    return _withEntry(
      TimeEntry(
        id: id ?? _id(),
        title: category.title,
        categoryId: categoryId,
        subcategoryId: subcategoryId,
        goalId: goalId,
        startedAt: start,
        endedAt: end,
      ),
    );
  });

  Future<void> start(
    String categoryId, {
    String? subcategoryId,
    String? goalId,
  }) => _change(() {
    if (active != null) throw const RiverInputError(RiverErrorCode.alreadyRunning);
    final category = categories.where((c) => c.id == categoryId).firstOrNull;
    if (category == null) throw const RiverInputError(RiverErrorCode.missingCategory);
    if (subcategoryId != null &&
        !subcategories.any(
          (c) => c.id == subcategoryId && c.categoryId == categoryId,
        )) {
      throw const RiverInputError(RiverErrorCode.wrongSubcategory);
    }
    if (goalId != null &&
        !goals.any((g) => g.id == goalId && g.completedAt == null)) {
      throw const RiverInputError(RiverErrorCode.completedGoal);
    }
    return _withEntry(
      TimeEntry(
        id: _id(),
        title: category.title,
        categoryId: categoryId,
        subcategoryId: subcategoryId,
        goalId: goalId,
        startedAt: _now(),
      ),
    );
  });

  RiverInputError? activeEntryError({
    required String id,
    required String? categoryId,
    required String? subcategoryId,
    required String? goalId,
    required DateTime start,
  }) {
    final current = active;
    if (current == null || current.id != id) {
      return const RiverInputError(RiverErrorCode.noActiveTimer);
    }
    if (!categories.any((c) => c.id == categoryId)) {
      return const RiverInputError(RiverErrorCode.missingCategory);
    }
    if (subcategoryId != null &&
        !subcategories.any(
          (c) => c.id == subcategoryId && c.categoryId == categoryId,
        )) {
      return const RiverInputError(RiverErrorCode.wrongSubcategory);
    }
    if (goalId != null) {
      final goal = goals.where((g) => g.id == goalId).firstOrNull;
      if (goal == null) {
        return const RiverInputError(RiverErrorCode.invalidGoal);
      }
      if (goal.completedAt != null && goalId != current.goalId) {
        return const RiverInputError(RiverErrorCode.completedGoal);
      }
    }
    final now = _now();
    if (start.isAfter(now)) {
      return const RiverInputError(RiverErrorCode.startInFuture);
    }
    final conflict = _conflict(id, start, now, now);
    if (conflict != null) {
      return RiverInputError(
        RiverErrorCode.overlap,
        categoryId: conflict.categoryId,
        title: conflict.title,
        start: conflict.startedAt,
        end: conflict.endedAt ?? now,
      );
    }
    return null;
  }

  Future<void> updateActive({
    required String id,
    required String categoryId,
    String? subcategoryId,
    String? goalId,
    required DateTime start,
  }) => _change(() {
    final error = activeEntryError(
      id: id,
      categoryId: categoryId,
      subcategoryId: subcategoryId,
      goalId: goalId,
      start: start,
    );
    if (error != null) throw error;
    final category = categories.firstWhere((c) => c.id == categoryId);
    return _withEntry(
      TimeEntry(
        id: id,
        title: category.title,
        categoryId: categoryId,
        subcategoryId: subcategoryId,
        goalId: goalId,
        startedAt: start,
      ),
    );
  });

  RiverInputError? switchError({
    required String? categoryId,
    required String? subcategoryId,
    required String? goalId,
    DateTime? at,
  }) {
    final current = active;
    if (current == null) {
      return const RiverInputError(RiverErrorCode.noActiveTimer);
    }
    if (!categories.any((c) => c.id == categoryId)) {
      return const RiverInputError(RiverErrorCode.missingCategory);
    }
    if (subcategoryId != null &&
        !subcategories.any(
          (c) => c.id == subcategoryId && c.categoryId == categoryId,
        )) {
      return const RiverInputError(RiverErrorCode.wrongSubcategory);
    }
    if (goalId != null &&
        !goals.any((g) => g.id == goalId && g.completedAt == null)) {
      return const RiverInputError(RiverErrorCode.completedGoal);
    }
    if (categoryId == current.categoryId &&
        subcategoryId == current.subcategoryId &&
        goalId == current.goalId) {
      return const RiverInputError(RiverErrorCode.sameActivity);
    }
    if (at != null) {
      final now = _now();
      if (!at.isAfter(current.startedAt)) {
        return const RiverInputError(RiverErrorCode.switchBeforeStart);
      }
      if (at.isAfter(now)) {
        return const RiverInputError(RiverErrorCode.endInFuture);
      }
    }
    return null;
  }

  Future<void> switchActive(
    String categoryId, {
    String? subcategoryId,
    String? goalId,
    DateTime? at,
  }) => _change(() {
    final error = switchError(
      categoryId: categoryId,
      subcategoryId: subcategoryId,
      goalId: goalId,
      at: at,
    );
    if (error != null) throw error;
    final current = active!;
    final now = _now();
    var pivot = at ?? now;
    if (pivot.isAfter(now)) pivot = now;
    if (!pivot.isAfter(current.startedAt)) {
      pivot = current.startedAt.add(const Duration(milliseconds: 1));
    }
    final finished = TimeEntry(
      id: current.id,
      title: current.title,
      categoryId: current.categoryId,
      subcategoryId: current.subcategoryId,
      goalId: current.goalId,
      startedAt: current.startedAt,
      endedAt: pivot,
    );
    final category = categories.firstWhere((c) => c.id == categoryId);
    final next = TimeEntry(
      id: _id(),
      title: category.title,
      categoryId: categoryId,
      subcategoryId: subcategoryId,
      goalId: goalId,
      startedAt: pivot,
    );
    return {
      'entries': [
        next._toJson(),
        finished._toJson(),
        ...entries.where((e) => e.id != current.id).map((e) => e._toJson()),
      ],
    };
  });

  Future<void> stop(String id, {DateTime? at}) => _change(() {
    final current = active;
    if (current == null || current.id != id) return null;
    final now = _now();
    var end = at ?? now;
    if (end.isAfter(now)) end = now;
    if (!end.isAfter(current.startedAt)) {
      end = current.startedAt.add(const Duration(milliseconds: 1));
    }
    return _withEntry(
      TimeEntry(
        id: id,
        title: current.title,
        categoryId: current.categoryId,
        subcategoryId: current.subcategoryId,
        goalId: current.goalId,
        startedAt: current.startedAt,
        endedAt: end,
      ),
    );
  });

  _Json _withEntry(TimeEntry entry) => {
    'entries': [
      entry._toJson(),
      ...entries.where((e) => e.id != entry.id).map((e) => e._toJson()),
    ],
  };

  Future<void> addCategory(String name, String symbol, RiverColor color) =>
      _change(() {
        final title = name.trim();
        if (title.isEmpty) throw const RiverInputError(RiverErrorCode.categoryNameRequired);
        if (categories.any(
          (c) => c.title.toLowerCase() == title.toLowerCase(),
        )) {
          throw const RiverInputError(RiverErrorCode.categoryExists);
        }
        return {
          'categories': [
            ...categories.map((c) => c._toJson()),
            ActivityCategory(_id(), title, symbol, color)._toJson(),
          ],
        };
      });

  Future<void> addSubcategory(String categoryId, String name) => _change(() {
    final title = name.trim();
    if (title.isEmpty || !categories.any((c) => c.id == categoryId)) {
      throw const RiverInputError(RiverErrorCode.subcategoryRequired);
    }
    if (subcategories.any(
      (c) =>
          c.categoryId == categoryId &&
          c.title.toLowerCase() == title.toLowerCase(),
    )) {
      throw const RiverInputError(RiverErrorCode.subcategoryExists);
    }
    return {
      'subcategories': [
        ...subcategories.map((c) => c._toJson()),
        ActivitySubcategory(_id(), categoryId, title)._toJson(),
      ],
    };
  });

  Future<void> updateCategory(
    String id, {
    required String name,
    required String symbol,
    required RiverColor color,
  }) => _change(() {
    final previous = categories.where((c) => c.id == id).firstOrNull;
    final title = name.trim();
    if (previous == null) throw const RiverInputError(RiverErrorCode.categoryMissing);
    if (title.isEmpty) throw const RiverInputError(RiverErrorCode.categoryNameRequired);
    if (categories.any(
      (c) => c.id != id && c.title.toLowerCase() == title.toLowerCase(),
    )) {
      throw const RiverInputError(RiverErrorCode.categoryExists);
    }
    return {
      'categories': [
        for (final c in categories)
          (c.id == id ? ActivityCategory(id, title, symbol, color) : c)
              ._toJson(),
      ],
      if (previous.title != title)
        'entries': [
          for (final e in entries)
            (e.categoryId == id ? e.withTitle(title) : e)._toJson(),
        ],
    };
  });

  Future<void> deleteCategory(String id) => _change(() {
    if (!categories.any((c) => c.id == id)) {
      throw const RiverInputError(RiverErrorCode.categoryMissing);
    }
    if (categories.length <= 1) throw const RiverInputError(RiverErrorCode.lastCategory);
    if (entries.any((e) => e.categoryId == id)) {
      throw const RiverInputError(RiverErrorCode.categoryInUse);
    }
    return {
      'categories': [
        for (final c in categories)
          if (c.id != id) c._toJson(),
      ],
      'subcategories': [
        for (final s in subcategories)
          if (s.categoryId != id) s._toJson(),
      ],
    };
  });

  Future<void> updateSubcategory(String id, String name) => _change(() {
    final previous = subcategories.where((s) => s.id == id).firstOrNull;
    final title = name.trim();
    if (previous == null) throw const RiverInputError(RiverErrorCode.subcategoryMissing);
    if (title.isEmpty) throw const RiverInputError(RiverErrorCode.subcategoryNameRequired);
    if (subcategories.any(
      (s) =>
          s.categoryId == previous.categoryId &&
          s.id != id &&
          s.title.toLowerCase() == title.toLowerCase(),
    )) {
      throw const RiverInputError(RiverErrorCode.subcategoryExists);
    }
    return {
      'subcategories': [
        for (final s in subcategories)
          (s.id == id ? ActivitySubcategory(id, previous.categoryId, title) : s)
              ._toJson(),
      ],
    };
  });

  Future<void> deleteSubcategory(String id) => _change(() {
    if (!subcategories.any((s) => s.id == id)) {
      throw const RiverInputError(RiverErrorCode.subcategoryMissing);
    }
    if (entries.any((e) => e.subcategoryId == id)) {
      throw const RiverInputError(RiverErrorCode.subcategoryInUse);
    }
    return {
      'subcategories': [
        for (final s in subcategories)
          if (s.id != id) s._toJson(),
      ],
    };
  });

  Future<String> saveGoal({
    String? id,
    required String title,
    required String subtitle,
    required RiverColor color,
    int? customRgb,
    required int dailyTargetMinutes,
  }) async {
    late final String savedId;
    await _change(() {
      final name = title.trim();
      if (name.isEmpty ||
          dailyTargetMinutes < 1 ||
          dailyTargetMinutes > 1440 ||
          (customRgb != null && (customRgb < 0 || customRgb > 0xffffff))) {
        throw const RiverInputError(RiverErrorCode.goalFields);
      }
      final previous = goals.where((g) => g.id == id).firstOrNull;
      savedId = id ?? _id();
      final goal = Goal(
        id: savedId,
        title: name,
        subtitle: subtitle.trim(),
        color: color,
        customRgb: customRgb,
        dailyTargetMinutes: dailyTargetMinutes,
        createdAt: previous?.createdAt ?? _now(),
        completedAt: previous?.completedAt,
      );
      return _withGoal(goal);
    });
    return savedId;
  }

  Future<void> toggleGoal(String id) => _change(() {
    final goal = goals.firstWhere((g) => g.id == id);
    return _withGoal(
      Goal(
        id: id,
        title: goal.title,
        subtitle: goal.subtitle,
        color: goal.color,
        customRgb: goal.customRgb,
        dailyTargetMinutes: goal.dailyTargetMinutes,
        createdAt: goal.createdAt,
        completedAt: goal.completedAt == null ? _now() : null,
      ),
    );
  });

  _Json _withGoal(Goal goal) => {
    'goals':
        ([goal, ...goals.where((g) => g.id != goal.id)]
              ..sort((a, b) => a.createdAt.compareTo(b.createdAt)))
            .map((g) => g._toJson())
            .toList(),
  };

  Future<void> saveNote(String key, String text) => _change(() {
    final previous = notes;
    if ((previous[key] ?? '') == text) return null;
    final next = {...previous};
    if (text.isEmpty) {
      next.remove(key);
    } else {
      next[key] = text;
    }
    return {'notes': next};
  });

  Future<void> setAppearance(RiverAppearance appearance) => _change(
    () =>
        this.appearance == appearance ? null : {'appearance': appearance.name},
  );

  Future<void> setThemeColor(RiverColor color) =>
      _change(() => themeColor == color ? null : {'themeColor': color.name});

  Future<void> setGlass(RiverGlass glass) =>
      _change(() => this.glass == glass ? null : {'glass': glass.name});

  Future<void> setLanguage(RiverLanguage language) => _change(
    () => this.language == language ? null : {'language': language.name},
  );
}

enum RiverErrorCode {
  alreadyRunning,
  noActiveTimer,
  missingCategory,
  wrongSubcategory,
  invalidGoal,
  completedGoal,
  sameActivity,
  startInFuture,
  switchBeforeStart,
  endNotAfterStart,
  endInFuture,
  overlap,
  categoryNameRequired,
  categoryExists,
  subcategoryRequired,
  subcategoryExists,
  categoryMissing,
  lastCategory,
  categoryInUse,
  subcategoryMissing,
  subcategoryNameRequired,
  subcategoryInUse,
  goalFields,
  timerStopFailed,
  saveFailed,
}

class RiverInputError implements Exception {
  const RiverInputError(
    this.code, {
    this.categoryId,
    this.title,
    this.start,
    this.end,
  });

  final RiverErrorCode code;
  final String? categoryId;
  final String? title;
  final DateTime? start;
  final DateTime? end;

  @override
  String toString() => 'RiverInputError($code)';
}

DateTime civilDay(DateTime date) {
  final local = date.toLocal();
  return DateTime(local.year, local.month, local.day);
}

class TimeSpan {
  const TimeSpan(this.start, this.end);
  final DateTime start, end;

  double seconds(TimeEntry entry, {DateTime? runningAt}) {
    final upper = entry.endedAt ?? runningAt;
    if (upper == null) return 0;
    final from = entry.startedAt.isAfter(start) ? entry.startedAt : start;
    final to = upper.isBefore(end) ? upper : end;
    return math.max(
      0,
      to.difference(from).inMicroseconds / Duration.microsecondsPerSecond,
    );
  }

  double total(Iterable<TimeEntry> entries) =>
      entries.fold(0.0, (sum, entry) => sum + seconds(entry));
  Iterable<TimeSpan> get days sync* {
    for (var day = start; day.isBefore(end);) {
      final next = DateTime(day.year, day.month, day.day + 1);
      yield TimeSpan(day, next);
      day = next;
    }
  }
}

enum TimePeriod {
  day,
  week,
  month;

  TimeSpan span(DateTime date) {
    final day = civilDay(date);
    final start = switch (this) {
      TimePeriod.day => day,
      TimePeriod.week => DateTime(
        day.year,
        day.month,
        day.day - day.weekday + 1,
      ),
      TimePeriod.month => DateTime(day.year, day.month),
    };
    return TimeSpan(start, move(start, 1));
  }

  DateTime move(DateTime date, int count) {
    final d = civilDay(date);
    return switch (this) {
      TimePeriod.day => DateTime(d.year, d.month, d.day + count),
      TimePeriod.week => DateTime(d.year, d.month, d.day + 7 * count),
      TimePeriod.month => DateTime(
        d.year,
        d.month + count,
        math.min(d.day, DateTime(d.year, d.month + count + 1, 0).day),
      ),
    };
  }

  String key(DateTime date) {
    final d = span(date).start;
    return '$name:${d.year}-${d.month}-${d.day}';
  }

  double denominator(DateTime date) =>
      86400.0 *
      switch (this) {
        TimePeriod.day => 1,
        TimePeriod.week => 7,
        TimePeriod.month => DateTime(date.year, date.month + 1, 0).day,
      };
}

String timerLabel(num seconds) {
  final s = seconds.toInt();
  final minutes = (s ~/ 60) % 60;
  final prefix = s >= 3600
      ? '${s ~/ 3600}:${minutes.toString().padLeft(2, '0')}'
      : '$minutes';
  return '$prefix:${(s % 60).toString().padLeft(2, '0')}';
}

double waterProgress(Iterable<TimeEntry> entries, TimeSpan day, DateTime now) {
  var lastEnd = day.start;
  var active = false;
  for (final entry in entries) {
    final end = entry.endedAt;
    if (end == null) {
      active = true;
      continue;
    }
    if (end.isAfter(lastEnd) && !end.isAfter(day.end)) lastEnd = end;
  }
  final idle = !active && civilDay(now) == day.start
      ? math.max(0, now.difference(lastEnd).inSeconds / 60 - 60)
      : 0;
  final visible = math.max(0, day.total(entries) / 60 - idle * .08);
  const milestones = [0, 15, 45, 90, 180, 360];
  for (var i = 0; i < 5; i++) {
    if (visible < milestones[i + 1]) {
      return i +
          (visible - milestones[i]) / (milestones[i + 1] - milestones[i]);
    }
  }
  return 5;
}
