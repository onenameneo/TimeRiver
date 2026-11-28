import 'dart:math' as math;

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:prism_ui/card.dart' as prism;
import 'package:prism_ui/chip.dart' as prism;
import 'package:prism_ui/list_row.dart' as prism;
import 'package:prism_ui/sheet.dart' as prism;

import 'river_model.dart';
import 'river_ui.dart';

class TimerDraft {
  String? categoryId, subcategoryId, goalId;
  void clear() {
    categoryId = subcategoryId = goalId = null;
  }
}

Future<T?> showRiverForm<T>(
  BuildContext context,
  Widget child, {
  double height = 580,
  List<double>? detents,
}) {
  // A sheet's own media query already holds its current height, so the room
  // comes from the page that opens it.
  final target = math.min(height, MediaQuery.sizeOf(context).height * .86);
  return prism.showFormSheet<T>(
    context: context,
    props: detents == null
        ? const prism.SheetProps()
        : prism.SheetProps(detents: detents),
    builder: (sheetContext) => SizedBox(height: target, child: child),
  );
}

class TimerStartForm extends StatefulWidget {
  const TimerStartForm({super.key, required this.store, required this.draft});
  final RiverStore store;
  final TimerDraft draft;

  @override
  State<TimerStartForm> createState() => _TimerStartFormState();
}

class _TimerStartFormState extends State<TimerStartForm> {
  bool _busy = false;
  String? _error;

  Future<void> _start() async {
    final draft = widget.draft;
    final id = draft.categoryId;
    if (_busy || id == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.store.start(
        id,
        subcategoryId: draft.subcategoryId,
        goalId: draft.goalId,
      );
      draft.clear();
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = _saveMessage(error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final draft = widget.draft;
    final goals = store.goals.where((g) => g.completedAt == null).toList();
    return _FormBody(
      title: '开始记录',
      busy: _busy,
      error: _error,
      onClose: () {
        draft.clear();
        Navigator.pop(context);
      },
      action: riverButton(
        context,
        label: _busy ? '正在保存' : '开始计时',
        icon: CupertinoIcons.play_fill,
        onPressed: draft.categoryId == null || _busy ? null : _start,
      ),
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final minWidth = MediaQuery.textScalerOf(context).scale(15) > 22
                ? 130
                : 84;
            final count = ((constraints.maxWidth + 8) / (minWidth + 8))
                .floor()
                .clamp(1, 5);
            final width = (constraints.maxWidth - 8 * (count - 1)) / count;
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final category in store.categories)
                  SizedBox(
                    width: width,
                    child: Semantics(
                      selected: draft.categoryId == category.id,
                      child: prism.Card(
                        isSelected: draft.categoryId == category.id,
                        fillsSelection: true,
                        padding: const EdgeInsets.symmetric(
                          vertical: 10,
                          horizontal: 6,
                        ),
                        onPressed: _busy
                            ? null
                            : () {
                                HapticFeedback.selectionClick();
                                setState(() {
                                  draft.categoryId = category.id;
                                  draft.subcategoryId = null;
                                });
                              },
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 56),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                categoryIcon(category.symbol),
                                color: category.color.tint(context),
                                size: 23,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                category.title,
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        if (draft.categoryId != null) ...[
          _chips(
            context,
            label: '细分活动',
            empty: '不细分',
            value: draft.subcategoryId,
            values: [
              for (final s in store.subcategories.where(
                (s) => s.categoryId == draft.categoryId,
              ))
                (s.id, s.title),
            ],
            onChange: _busy
                ? null
                : (id) => setState(() => draft.subcategoryId = id),
          ),
          if (goals.isNotEmpty)
            _chips(
              context,
              label: '关联目标',
              empty: '不关联',
              value: draft.goalId,
              values: [for (final g in goals) (g.id, g.title)],
              onChange: _busy
                  ? null
                  : (id) => setState(() => draft.goalId = id),
            ),
        ],
      ],
    );
  }
}

class EntryForm extends StatefulWidget {
  const EntryForm({
    super.key,
    required this.store,
    required this.date,
    this.entry,
  });
  final RiverStore store;
  final DateTime date;
  final TimeEntry? entry;

  @override
  State<EntryForm> createState() => _EntryFormState();
}

class _EntryFormState extends State<EntryForm> {
  String? _categoryId, _subcategoryId, _goalId, _saveError;
  late DateTime _start, _end;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final entry = widget.entry;
    final now = DateTime.now();
    final date = widget.date;
    _end =
        entry?.endedAt ??
        (entry != null || civilDay(now) == civilDay(date)
            ? now
            : DateTime(date.year, date.month, date.day, 13));
    _start = entry?.startedAt ?? _end.subtract(const Duration(hours: 1));
    _categoryId = entry?.categoryId;
    _subcategoryId = entry?.subcategoryId;
    _goalId = entry?.goalId;
  }

  String? get _error => widget.store.entryError(
    id: widget.entry?.id,
    categoryId: _categoryId,
    subcategoryId: _subcategoryId,
    goalId: _goalId,
    start: _start,
    end: _end,
  );

  Future<void> _pickTime(bool isStart) async {
    final initial = isStart ? _start : _end;
    final now = DateTime.now();
    final day = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(math.min(2000, initial.year)),
      lastDate: DateTime(math.max(now.year, initial.year) + 1),
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (time == null || !mounted) return;
    final picked = DateTime(
      day.year,
      day.month,
      day.day,
      time.hour,
      time.minute,
    );
    setState(() {
      if (isStart) {
        _start = picked;
      } else {
        _end = picked;
      }
      _saveError = null;
    });
  }

  Future<void> _save() async {
    if (_busy || _error != null) return;
    setState(() {
      _busy = true;
      _saveError = null;
    });
    try {
      await widget.store.saveEntry(
        id: widget.entry?.id,
        categoryId: _categoryId!,
        subcategoryId: _subcategoryId,
        goalId: _goalId,
        start: _start,
        end: _end,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _saveError = _saveMessage(error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final goals = [...store.goals]
      ..sort(
        (a, b) => (a.completedAt == null ? 0 : 1).compareTo(
          b.completedAt == null ? 0 : 1,
        ),
      );
    return _FormBody(
      title: widget.entry == null ? '补记' : '编辑记录',
      busy: _busy,
      onClose: () => Navigator.pop(context),
      error: _saveError ?? _error,
      action: riverButton(
        context,
        label: _busy ? '正在保存' : '保存',
        onPressed: _error == null && !_busy ? _save : null,
      ),
      children: [
        _chips(
          context,
          label: '大类',
          empty: '选择分类',
          value: _categoryId,
          values: [for (final c in store.categories) (c.id, c.title)],
          onChange: _busy
              ? null
              : (id) => setState(() {
                  _categoryId = id;
                  _subcategoryId = null;
                  _saveError = null;
                }),
        ),
        if (_categoryId != null)
          _chips(
            context,
            label: '子类（可选）',
            empty: '不细分',
            value: _subcategoryId,
            values: [
              for (final s in store.subcategories.where(
                (s) => s.categoryId == _categoryId,
              ))
                (s.id, s.title),
            ],
            onChange: _busy
                ? null
                : (id) => setState(() {
                    _subcategoryId = id;
                    _saveError = null;
                  }),
          ),
        for (final (title, date, start) in [
          ('开始', _start, true),
          ('结束', _end, false),
        ])
          prism.Card(
            padding: EdgeInsets.zero,
            onPressed: _busy ? null : () => _pickTime(start),
            child: prism.ListRow(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              title: Text(title),
              subtitle: Text('${yearDate(date)} ${clockTime(date)}'),
              trailing: const Icon(CupertinoIcons.calendar, size: 18),
            ),
          ),
        if (_end.isAfter(_start))
          Text('时长 · ${durationLabel(_end.difference(_start).inSeconds)}'),
        if (goals.isNotEmpty)
          _chips(
            context,
            label: '关联目标（可选）',
            empty: '不关联',
            value: _goalId,
            values: [
              for (final g in goals)
                (g.id, g.completedAt == null ? g.title : '${g.title}（已完成）'),
            ],
            onChange: _busy
                ? null
                : (id) => setState(() {
                    _goalId = id;
                    _saveError = null;
                  }),
          ),
      ],
    );
  }
}

Widget _chips(
  BuildContext context, {
  required String label,
  required String empty,
  required String? value,
  required List<(String, String)> values,
  required ValueChanged<String?>? onChange,
}) {
  final selection = values.any((item) => item.$1 == value) ? value : null;
  Widget chip(String title, String? id) => prism.Chip(
    label: title,
    selected: selection == id,
    onPressed: onChange == null ? null : () => onChange(id),
  );
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          chip(empty, null),
          for (final (id, title) in values) chip(title, id),
        ],
      ),
    ],
  );
}

class _FormBody extends StatelessWidget {
  const _FormBody({
    required this.title,
    required this.busy,
    required this.onClose,
    required this.action,
    required this.children,
    this.error,
  });
  final String title;
  final bool busy;
  final VoidCallback onClose;
  final Widget action;
  final List<Widget> children;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PopScope(
      canPop: !busy,
      child: Material(
        color: theme.colorScheme.surface,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: '关闭',
                      onPressed: busy ? null : onClose,
                      icon: const Icon(CupertinoIcons.xmark),
                    ),
                  ],
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    children: [
                      for (final component in children)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: component,
                        ),
                      if (error != null)
                        Text(
                          error!,
                          style: TextStyle(color: theme.colorScheme.error),
                        ),
                    ],
                  ),
                ),
                SizedBox(width: double.infinity, child: action),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _saveMessage(Object error) =>
    error is RiverInputError ? error.message : '未能保存，填写内容已保留。请重试。';

class CategoryManager extends StatelessWidget {
  const CategoryManager({super.key, required this.store});
  final RiverStore store;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('分类'),
      actions: [
        IconButton(
          tooltip: '添加分类',
          onPressed: () => showRiverForm(context, _CategoryForm(store: store)),
          icon: const Icon(CupertinoIcons.plus),
        ),
      ],
    ),
    body: SafeArea(
      top: false,
      child: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final categories = store.categories;
          final children = store.subcategories;
          final colors = Theme.of(context).colorScheme;
          final own = {
            for (final c in categories)
              c.id: children.where((s) => s.categoryId == c.id).toList(),
          };
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
                children: [
                  for (final c in categories) ...[
                    RiverExpansion(
                      key: PageStorageKey(c.id),
                      label: c.title,
                      leading: categoryMark(context, c),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final s in own[c.id]!)
                            prism.ListRow(
                              padding: const EdgeInsets.only(
                                left: 20,
                                right: 20,
                              ),
                              title: Text(s.title),
                            ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: _SubcategoryField(
                              store: store,
                              categoryId: c.id,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  const SizedBox(height: 8),
                  Text(
                    '展开分类，查看或添加子类。',
                    style: TextStyle(color: colors.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    ),
  );
}

class _SubcategoryField extends StatefulWidget {
  const _SubcategoryField({required this.store, required this.categoryId});
  final RiverStore store;
  final String categoryId;

  @override
  State<_SubcategoryField> createState() => _SubcategoryFieldState();
}

class _SubcategoryFieldState extends State<_SubcategoryField> {
  final _text = TextEditingController();
  bool _busy = false;
  String? _error;

  Future<void> _save() async {
    if (_busy || _text.text.trim().isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.store.addSubcategory(widget.categoryId, _text.text);
      if (mounted) _text.clear();
    } catch (error) {
      if (mounted) _error = _saveMessage(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _text,
    enabled: !_busy,
    textInputAction: TextInputAction.done,
    onSubmitted: (_) => _save(),
    decoration: InputDecoration(
      labelText: '添加子类',
      errorText: _error,
      suffixIcon: IconButton(
        tooltip: '添加子类',
        onPressed: _busy ? null : _save,
        icon: const Icon(CupertinoIcons.plus_circle_fill),
      ),
    ),
  );
}

class _CategoryForm extends StatefulWidget {
  const _CategoryForm({required this.store});
  final RiverStore store;

  @override
  State<_CategoryForm> createState() => _CategoryFormState();
}

class _CategoryFormState extends State<_CategoryForm> {
  final _name = TextEditingController();
  String _symbol = 'circle.grid.2x2.fill';
  RiverColor _color = RiverColor.mint;
  bool _busy = false;
  String? _error;
  static const _symbols = [
    ('通用', 'circle.grid.2x2.fill'),
    ('工作', 'briefcase'),
    ('学习', 'book'),
    ('健康', 'heart'),
    ('自然', 'leaf'),
    ('创作', 'paintbrush'),
    ('运动', 'figure.walk'),
    ('音乐', 'music.note'),
  ];

  Future<void> _save() async {
    if (_busy || _name.text.trim().isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.store.addCategory(_name.text, _symbol, _color);
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = _saveMessage(error);
        });
      }
    }
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _FormBody(
    title: '添加分类',
    busy: _busy,
    error: _error,
    onClose: () => Navigator.pop(context),
    action: riverButton(
      context,
      label: '保存',
      onPressed: _busy || _name.text.trim().isEmpty ? null : _save,
    ),
    children: [
      TextField(
        controller: _name,
        enabled: !_busy,
        onChanged: (_) => setState(() => _error = null),
        onSubmitted: (_) => _save(),
        decoration: const InputDecoration(labelText: '分类名称'),
      ),
      const Text('图标'),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (label, symbol) in _symbols)
            IconButton.filledTonal(
              tooltip: label,
              isSelected: symbol == _symbol,
              onPressed: _busy ? null : () => setState(() => _symbol = symbol),
              icon: Icon(categoryIcon(symbol)),
              selectedIcon: Icon(
                categoryIcon(symbol),
                color: _color.tint(context),
              ),
            ),
        ],
      ),
      const Text('颜色'),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final color in RiverColor.values)
            IconButton(
              tooltip: color.label,
              isSelected: color == _color,
              onPressed: _busy ? null : () => setState(() => _color = color),
              icon: Icon(Icons.circle, color: color.tint(context)),
              selectedIcon: Icon(
                CupertinoIcons.check_mark_circled_solid,
                color: color.tint(context),
              ),
            ),
        ],
      ),
    ],
  );
}
