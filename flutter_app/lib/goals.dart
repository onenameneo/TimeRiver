import 'package:flutter/material.dart';
import 'package:prism_ui/card_surface.dart' as prism;
import 'package:prism_ui/chip.dart' as prism;
import 'package:prism_ui/press_surface.dart' as prism;
import 'package:prism_ui/shape.dart' as prism;
import 'package:prism_ui/surface.dart' as prism;

import 'record_forms.dart';
import 'river_model.dart';
import 'river_ui.dart';

Future<void> pushSecondaryPage(BuildContext context, Widget page) =>
    Navigator.of(context).push(
      MediaQuery.disableAnimationsOf(context)
          ? PageRouteBuilder<void>(
              pageBuilder: (_, _, _) => page,
              transitionDuration: Duration.zero,
              reverseTransitionDuration: Duration.zero,
            )
          : MaterialPageRoute<void>(builder: (_) => page),
    );

class GoalsPage extends StatelessWidget {
  const GoalsPage({
    super.key,
    required this.store,
    required this.onEditEntry,
    this.bottom = 120,
  });

  final RiverStore store;
  final ValueChanged<TimeEntry> onEditEntry;
  final double bottom;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) {
      final active =
          store.goals.where((goal) => goal.completedAt == null).toList()
            ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      final completedCount = store.goals.length - active.length;
      return SingleChildScrollView(
        key: const PageStorageKey('goals'),
        padding: EdgeInsets.fromLTRB(20, 20, 20, bottom),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 20,
              children: [
                Row(
                  children: [
                    Expanded(child: _heading(context, '未完成目标')),
                    Tooltip(
                      message: '添加目标',
                      child: prism.PressSurface(
                        fill: Theme.of(context).colorScheme.primaryContainer,
                        shape: const CircleBorder(),
                        foreground: Theme.of(context).colorScheme.primary,
                        minimum: const BoxConstraints.tightFor(
                          width: 48,
                          height: 48,
                        ),
                        onPressed: () => _showGoalForm(context, store),
                        child: const Icon(Icons.add_rounded),
                      ),
                    ),
                  ],
                ),
                if (active.isEmpty)
                  _goalPanel(
                    context,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 12,
                      children: [
                        Icon(
                          Icons.outlined_flag_rounded,
                          size: 36,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        _heading(
                          context,
                          completedCount == 0 ? '一件在意的事' : '暂时没有待完成的目标',
                        ),
                        Text(
                          completedCount == 0
                              ? '关联记录，慢慢看见投入的时间'
                              : '已完成的目标和投入记录仍可查看',
                          textAlign: TextAlign.center,
                          style: _muted(context),
                        ),
                        riverButton(
                          context,
                          label: completedCount == 0 ? '添加第一个目标' : '添加目标',
                          onPressed: () => _showGoalForm(context, store),
                        ),
                      ],
                    ),
                  )
                else
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final largeText =
                          MediaQuery.textScalerOf(context).scale(16) > 21;
                      final count = largeText
                          ? 1
                          : ((constraints.maxWidth + 20) / 300).floor().clamp(
                              1,
                              4,
                            );
                      final width =
                          (constraints.maxWidth - (count - 1) * 20) / count;
                      return Wrap(
                        spacing: 20,
                        runSpacing: 16,
                        children: [
                          for (final goal in active)
                            SizedBox(
                              width: width,
                              child: _goalRow(
                                context,
                                store,
                                goal,
                                onEditEntry,
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                if (completedCount > 0)
                  _goalLink(
                    context,
                    onTap: () => pushSecondaryPage(
                      context,
                      _CompletedGoalsPage(store, onEditEntry),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.check_circle_outline_rounded),
                        const SizedBox(width: 12),
                        const Expanded(child: Text('已完成目标')),
                        Text('$completedCount'),
                        const SizedBox(width: 8),
                        const Icon(Icons.chevron_right_rounded, size: 18),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _CompletedGoalsPage extends StatelessWidget {
  const _CompletedGoalsPage(this.store, this.onEditEntry);

  final RiverStore store;
  final ValueChanged<TimeEntry> onEditEntry;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('已完成目标')),
    body: ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final goals =
            store.goals.where((goal) => goal.completedAt != null).toList()
              ..sort((a, b) {
                final order = b.completedAt!.compareTo(a.completedAt!);
                return order == 0 ? b.createdAt.compareTo(a.createdAt) : order;
              });
        return ListView.separated(
          key: const PageStorageKey('completed-goals'),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          itemCount: goals.isEmpty ? 1 : goals.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (context, index) => Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: goals.isEmpty
                  ? const Text('还没有已完成目标')
                  : _goalRow(context, store, goals[index], onEditEntry),
            ),
          ),
        );
      },
    ),
  );
}

Widget _goalRow(
  BuildContext context,
  RiverStore store,
  Goal goal,
  ValueChanged<TimeEntry> onEditEntry,
) {
  final seconds = _goalRecords(
    store,
    goal.id,
  ).fold<double>(0, (total, entry) => total + _fullSeconds(entry));
  final completed = goal.completedAt;
  final status = completed == null
      ? goal.subtitle
      : '完成于 ${_goalDate(context, completed)}';
  return _goalLink(
    context,
    onTap: () => pushSecondaryPage(
      context,
      GoalDetailPage(store: store, goalId: goal.id, onEditEntry: onEditEntry),
    ),
    child: Row(
      children: [
        _goalIcon(context, goal),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Text(
                goal.title,
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              if (status.isNotEmpty)
                Text(
                  status,
                  style: _muted(context),
                  maxLines: completed == null ? 1 : null,
                  overflow: completed == null ? TextOverflow.ellipsis : null,
                ),
              Text('累计投入 ${durationLabel(seconds)}', style: _muted(context)),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Icon(
          Icons.chevron_right_rounded,
          size: 18,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ],
    ),
  );
}

class GoalDetailPage extends StatefulWidget {
  const GoalDetailPage({
    super.key,
    required this.store,
    required this.goalId,
    required this.onEditEntry,
    this.span,
  });

  final RiverStore store;
  final String goalId;
  final ValueChanged<TimeEntry> onEditEntry;
  final TimeSpan? span;

  @override
  State<GoalDetailPage> createState() => _GoalDetailPageState();
}

class _GoalDetailPageState extends State<GoalDetailPage> {
  bool _updating = false;

  Future<void> _toggleGoal() async {
    setState(() => _updating = true);
    try {
      await widget.store.toggleGoal(widget.goalId);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('无法更新目标，请重试。')));
      }
    } finally {
      if (mounted) setState(() => _updating = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.store,
    builder: (context, _) {
      final goal = widget.store.goals
          .where((goal) => goal.id == widget.goalId)
          .firstOrNull;
      if (goal == null) {
        return Scaffold(
          appBar: AppBar(title: const Text('目标详情')),
          body: const Center(child: Text('找不到这个目标')),
        );
      }
      final entries = widget.store.entries;
      final matching = entries
          .where((entry) => entry.endedAt != null && entry.goalId == goal.id)
          .toList();
      final span = widget.span;
      final records =
          matching
              .where((entry) => span == null || span.seconds(entry) > 0)
              .toList()
            ..sort((a, b) => b.startedAt.compareTo(a.startedAt));
      final cumulative = matching.fold<double>(
        0,
        (sum, entry) => sum + _fullSeconds(entry),
      );
      final hasActive = entries.any(
        (entry) => entry.endedAt == null && entry.goalId == goal.id,
      );
      final totals = <String, (ActivityCategory, double)>{};
      final categories = {
        for (final category in widget.store.categories) category.id: category,
      };
      for (final entry in records) {
        final category = categories[entry.categoryId];
        if (category == null) continue;
        totals[category.id] = (
          category,
          (totals[category.id]?.$2 ?? 0) +
              (span?.seconds(entry) ?? _fullSeconds(entry)),
        );
      }
      return Scaffold(
        appBar: AppBar(
          title: const Text('目标详情'),
          actions: [
            TextButton(
              onPressed: _updating
                  ? null
                  : () => _showGoalForm(context, widget.store, goal),
              child: const Text('编辑'),
            ),
          ],
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView.builder(
              key: PageStorageKey(('goal', goal.id, span?.start)),
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              itemCount: records.length + 1,
              itemBuilder: (context, index) {
                if (index != 0) {
                  final entry = records[index - 1];
                  return Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: entryTile(
                      context,
                      widget.store,
                      entry,
                      span ?? TimeSpan(entry.startedAt, entry.endedAt!),
                      () => widget.onEditEntry(entry),
                    ),
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 16,
                  children: [
                    _goalSummary(
                      context,
                      goal,
                      cumulative,
                      matching.length,
                      span?.total(records),
                      hasActive,
                      TimePeriod.day.span(DateTime.now()).total(matching),
                    ),
                    if (goal.completedAt == null)
                      riverButton(
                        context,
                        label: '标记完成',
                        icon: Icons.check_rounded,
                        onPressed: _updating ? null : _toggleGoal,
                      )
                    else
                      riverButton(
                        context,
                        label: '撤销完成',
                        icon: Icons.undo_rounded,
                        tonal: true,
                        onPressed: _updating ? null : _toggleGoal,
                      ),
                    if (totals.isNotEmpty) ...[
                      _heading(context, '活动构成'),
                      for (final (category, seconds) in totals.values)
                        _goalPanel(
                          context,
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              Icon(
                                categoryIcon(category.symbol),
                                size: 18,
                                color: category.color.tint(context),
                              ),
                              const SizedBox(width: 10),
                              Expanded(child: Text(category.title)),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  durationLabel(seconds),
                                  textAlign: TextAlign.end,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                    _heading(context, '相关记录'),
                    if (records.isEmpty)
                      _goalPanel(
                        context,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 8,
                          children: [
                            Text(
                              span == null ? '还没有关联记录' : '本期还没有记录',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            Text(
                              span == null
                                  ? '下次计时或补记时选择这个目标，投入的时间就会出现在这里。'
                                  : '这个时间范围内还没有投入，累计记录仍会保留。',
                              style: _muted(context),
                            ),
                          ],
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      );
    },
  );
}

Widget _goalSummary(
  BuildContext context,
  Goal goal,
  double cumulative,
  int count,
  double? periodSeconds,
  bool hasActive,
  double todaySeconds,
) {
  final colors = Theme.of(context).colorScheme;
  final completed = goal.completedAt;
  final target = goal.dailyTargetMinutes * 60;
  return _goalPanel(
    context,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _goalIcon(context, goal, size: 52),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 6,
                children: [
                  _heading(context, goal.title),
                  if (goal.subtitle.isNotEmpty)
                    Text(goal.subtitle, style: _muted(context)),
                ],
              ),
            ),
          ],
        ),
        if (completed != null)
          Text(
            '已完成 · ${_goalDate(context, completed)}',
            style: _muted(context),
          ),
        const Divider(height: 1),
        Wrap(
          spacing: 28,
          runSpacing: 16,
          children: [
            _metric(
              context,
              periodSeconds == null ? '累计投入' : '本期投入',
              durationLabel(periodSeconds ?? cumulative),
              primary: true,
            ),
            _metric(context, '关联记录', '$count 条'),
          ],
        ),
        if (periodSeconds != null)
          Text('累计投入 ${durationLabel(cumulative)}', style: _muted(context)),
        if (hasActive) Text('正在计时，停止后计入累计投入', style: _muted(context)),
        if (target > 0 && completed == null && periodSeconds == null) ...[
          const Divider(height: 1),
          Text(
            '今日投入 ${durationLabel(todaySeconds)} · 每日目标 ${durationLabel(target)}',
            style: _muted(context),
          ),
          ExcludeSemantics(
            child: LinearProgressIndicator(
              value: (todaySeconds / target).clamp(0.0, 1.0),
              color: colors.primary,
              backgroundColor: colors.primary.withValues(alpha: .14),
              borderRadius: BorderRadius.circular(8),
              minHeight: 6,
            ),
          ),
        ],
      ],
    ),
  );
}

Widget _metric(
  BuildContext context,
  String label,
  String value, {
  bool primary = false,
}) {
  final typography = Theme.of(context).textTheme;
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 4,
    children: [
      Text(label, style: _muted(context)),
      Text(
        value,
        style: (primary ? typography.headlineMedium : typography.titleMedium)
            ?.copyWith(fontWeight: FontWeight.w700),
      ),
    ],
  );
}

Iterable<TimeEntry> _goalRecords(RiverStore store, String id) => store.entries
    .where((entry) => entry.endedAt != null && store.goalFor(entry)?.id == id);

double _fullSeconds(TimeEntry entry) =>
    TimeSpan(entry.startedAt, entry.endedAt!).seconds(entry);

String _goalDate(BuildContext context, DateTime date) =>
    MaterialLocalizations.of(context).formatCompactDate(date.toLocal());

TextStyle? _muted(BuildContext context) =>
    Theme.of(context).textTheme.bodySmall
        ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);

Widget _heading(BuildContext context, String title, {bool large = false}) =>
    Semantics(
      header: true,
      child: Text(
        title,
        style:
            (large
                    ? Theme.of(context).textTheme.headlineLarge
                    : Theme.of(context).textTheme.titleLarge)
                ?.copyWith(fontWeight: FontWeight.w700),
      ),
    );

Widget _goalIcon(BuildContext context, Goal goal, {double size = 44}) {
  final tint = goal.color.tint(context);
  return Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: tint.withValues(alpha: .12),
      borderRadius: BorderRadius.circular(size / 3),
    ),
    child: Icon(
      goal.completedAt == null
          ? Icons.flag_rounded
          : Icons.check_circle_rounded,
      color: tint,
    ),
  );
}

Widget _goalPanel(
  BuildContext context, {
  required Widget child,
  EdgeInsets padding = const EdgeInsets.all(20),
}) => prism.Surface(
  color: Theme.of(context).colorScheme.surface,
  shape: prism.AppShape.xl,
  child: Padding(padding: padding, child: child),
);

Widget _goalLink(
  BuildContext context, {
  required Widget child,
  required VoidCallback onTap,
}) {
  final surface = Theme.of(context).colorScheme.surface;
  const shape = prism.AppShape.xl;
  const padding = EdgeInsets.all(20);
  if (!MediaQuery.disableAnimationsOf(context)) {
    return prism.PressSurface(
      fill: surface,
      shape: shape,
      padding: padding,
      onPressed: onTap,
      look: prism.PressLook.tint,
      child: child,
    );
  }
  return Material(
    color: surface,
    shape: shape,
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      splashFactory: NoSplash.splashFactory,
      child: Padding(padding: padding, child: child),
    ),
  );
}

void _showGoalForm(BuildContext context, RiverStore store, [Goal? goal]) {
  showRiverForm(context, _GoalForm(store: store, goal: goal), height: 560);
}

class _GoalForm extends StatefulWidget {
  const _GoalForm({required this.store, required this.goal});

  final RiverStore store;
  final Goal? goal;

  @override
  State<_GoalForm> createState() => _GoalFormState();
}

class _GoalFormState extends State<_GoalForm> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.goal?.title ?? '');
  late final _subtitle = TextEditingController(
    text: widget.goal?.subtitle ?? '',
  );
  late RiverColor _color = widget.goal?.color ?? RiverColor.mint;
  bool _saving = false;
  bool _failed = false;

  @override
  void dispose() {
    _title.dispose();
    _subtitle.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _failed = false;
    });
    try {
      await widget.store.saveGoal(
        id: widget.goal?.id,
        title: _title.text.trim(),
        subtitle: _subtitle.text.trim(),
        color: _color,
        dailyTargetMinutes: widget.goal?.dailyTargetMinutes ?? 120,
      );
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    // The Prism sheet is not a Material surface, and the form's fields are.
    child: Material(
      type: MaterialType.transparency,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Form(
              key: _form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 16,
                children: [
                  _heading(context, widget.goal == null ? '添加目标' : '编辑目标'),
                  TextFormField(
                    controller: _title,
                    enabled: !_saving,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(labelText: '目标名称'),
                    validator: (value) {
                      final title = value!.trim().toLowerCase();
                      if (title.isEmpty) return '请输入目标名称。';
                      if (widget.store.goals.any(
                        (goal) =>
                            goal.id != widget.goal?.id &&
                            goal.title.trim().toLowerCase() == title,
                      )) {
                        return '已有同名目标，请换一个名称。';
                      }
                      return null;
                    },
                  ),
                  TextFormField(
                    controller: _subtitle,
                    enabled: !_saving,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(labelText: '简短说明（可选）'),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '颜色',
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
                          for (final color in RiverColor.values)
                            prism.Chip(
                              label: color.label,
                              selected: _color == color,
                              onPressed: _saving
                                  ? null
                                  : () => setState(() => _color = color),
                            ),
                        ],
                      ),
                    ],
                  ),
                  if (_failed)
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        '无法保存目标，请重试。',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      TextButton(
                        onPressed: _saving
                            ? null
                            : () => Navigator.pop(context),
                        child: const Text('取消'),
                      ),
                      riverButton(
                        context,
                        label: _saving ? '保存中' : '保存',
                        onPressed: _saving ? null : _save,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
