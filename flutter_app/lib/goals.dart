import 'package:material_ui/material_ui.dart';
import 'package:prism_ui/card_surface.dart' as prism show PressLook;
import 'package:prism_ui/common_button.dart' as prism;
import 'package:prism_ui/press_surface.dart' as prism;

import 'record_forms.dart';
import 'app_localizations.dart';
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
      final app = AppLocalizations.of(context);
      final active =
          store.goals.where((goal) => goal.completedAt == null).toList()
            ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      final completedCount = store.goals.length - active.length;
      final gutter = riverPageGutter(context);
      return SingleChildScrollView(
        key: const PageStorageKey('goals'),
        padding: EdgeInsets.fromLTRB(
          gutter,
          riverPageTopInset(context),
          gutter,
          bottom,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                Row(
                  children: [
                    Expanded(child: _heading(context, app.activeGoals)),
                    if (active.isNotEmpty)
                      Tooltip(
                        message: app.addGoal,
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
                  RiverCard(
                    padding: const EdgeInsets.all(16),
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
                          completedCount == 0
                              ? app.firstGoalTitle
                              : app.noActiveGoals,
                        ),
                        Text(
                          completedCount == 0
                              ? app.goalLinkHint
                              : app.goalCompletedHint,
                          textAlign: TextAlign.center,
                          style: riverMuted(context),
                        ),
                        riverButton(
                          context,
                          label: completedCount == 0
                              ? app.addFirstGoal
                              : app.addGoal,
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
                        Expanded(child: Text(app.completedGoals)),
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
  Widget build(BuildContext context) {
    final app = AppLocalizations.of(context);
    return RiverPage(
      title: app.completedGoals,
      child: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final goals =
              store.goals.where((goal) => goal.completedAt != null).toList()
                ..sort((a, b) {
                  final order = b.completedAt!.compareTo(a.completedAt!);
                  return order == 0
                      ? b.createdAt.compareTo(a.createdAt)
                      : order;
                });
          final gutter = riverPageGutter(context);
          return ListView.separated(
            key: const PageStorageKey('completed-goals'),
            padding: EdgeInsets.fromLTRB(
              gutter,
              riverPageTopInset(context),
              gutter,
              24,
            ),
            itemCount: goals.isEmpty ? 1 : goals.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) => Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: goals.isEmpty
                    ? RiverCard(
                        padding: const EdgeInsets.all(20),
                        child: Text(app.noCompletedGoals),
                      )
                    : _goalRow(context, store, goals[index], onEditEntry),
              ),
            ),
          );
        },
      ),
    );
  }
}

Widget _goalRow(
  BuildContext context,
  RiverStore store,
  Goal goal,
  ValueChanged<TimeEntry> onEditEntry,
) {
  final app = AppLocalizations.of(context);
  final seconds = _goalRecords(
    store,
    goal.id,
  ).fold<double>(0, (total, entry) => total + _fullSeconds(entry));
  final completed = goal.completedAt;
  final status = completed == null
      ? goal.subtitle
      : app.completedOn(_goalDate(context, completed));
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
              Text(goal.title, style: riverListTitle(context)),
              if (status.isNotEmpty)
                Text(
                  status,
                  style: riverMuted(context),
                  maxLines: completed == null ? 1 : null,
                  overflow: completed == null ? TextOverflow.ellipsis : null,
                ),
              Text(
                app.totalInvested(app.duration(seconds)),
                style: riverMuted(context),
              ),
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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).goalUpdateFailed),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _updating = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.store,
    builder: (context, _) {
      final app = AppLocalizations.of(context);
      final goal = widget.store.goals
          .where((goal) => goal.id == widget.goalId)
          .firstOrNull;
      if (goal == null) {
        return RiverPage(
          title: app.goalDetails,
          child: Center(child: Text(app.goalNotFound)),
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
      final gutter = riverPageGutter(context);
      return RiverPage(
        title: app.goalDetails,
        actions: [
          prism.TextButton(
            onPressed: _updating
                ? null
                : () => _showGoalForm(context, widget.store, goal),
            child: Text(app.edit),
          ),
        ],
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: CustomScrollView(
              key: PageStorageKey(('goal', goal.id, span?.start)),
              slivers: [
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    gutter,
                    riverPageTopInset(context),
                    gutter,
                    12,
                  ),
                  sliver: SliverToBoxAdapter(
                    child: Column(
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
                            label: app.markComplete,
                            icon: Icons.check_rounded,
                            onPressed: _updating ? null : _toggleGoal,
                          )
                        else
                          riverButton(
                            context,
                            label: app.markActive,
                            icon: Icons.undo_rounded,
                            tonal: true,
                            onPressed: _updating ? null : _toggleGoal,
                          ),
                        if (totals.isNotEmpty) ...[
                          _heading(context, app.activityBreakdown),
                          RiverCard(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Column(
                              children: [
                                for (final (index, (category, seconds))
                                    in totals.values.indexed) ...[
                                  if (index != 0)
                                    const Divider(height: 1, indent: 28),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                    ),
                                    child: Row(
                                      spacing: 10,
                                      children: [
                                        Icon(
                                          categoryIcon(category.symbol),
                                          size: 18,
                                          color: category.color.tint(context),
                                        ),
                                        Expanded(
                                          child: Text(app.category(category)),
                                        ),
                                        Flexible(
                                          child: Text(
                                            app.duration(seconds),
                                            textAlign: TextAlign.end,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                        _heading(context, app.relatedRecords),
                        if (records.isEmpty)
                          RiverCard(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              spacing: 8,
                              children: [
                                Text(
                                  span == null
                                      ? app.noLinkedRecords
                                      : app.noRecordsThisPeriod,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium,
                                ),
                                Text(
                                  span == null
                                      ? app.goalLinkEmptyHint
                                      : app.goalRangeEmptyHint,
                                  style: riverMuted(context),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                if (records.isNotEmpty)
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(gutter, 0, gutter, 24),
                    sliver: riverRecordSliver(
                      context,
                      store: widget.store,
                      entries: records,
                      span: span,
                      onEdit: widget.onEditEntry,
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

Widget _goalSummary(
  BuildContext context,
  Goal goal,
  double cumulative,
  int count,
  double? periodSeconds,
  bool hasActive,
  double todaySeconds,
) {
  final app = AppLocalizations.of(context);
  final colors = Theme.of(context).colorScheme;
  final completed = goal.completedAt;
  final target = goal.dailyTargetMinutes * 60;
  return RiverCard(
    padding: const EdgeInsets.all(16),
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
                    Text(goal.subtitle, style: riverMuted(context)),
                ],
              ),
            ),
          ],
        ),
        if (completed != null)
          Text(
            app.completedOnLine(_goalDate(context, completed)),
            style: riverMuted(context),
          ),
        const Divider(height: 1),
        Wrap(
          spacing: 28,
          runSpacing: 16,
          children: [
            _metric(
              context,
              periodSeconds == null
                  ? app.cumulativeInvestment
                  : app.periodInvestment,
              app.duration(periodSeconds ?? cumulative),
              primary: true,
            ),
            _metric(context, app.relatedRecords, app.recordCount(count)),
          ],
        ),
        if (periodSeconds != null)
          Text(
            app.totalInvested(app.duration(cumulative)),
            style: riverMuted(context),
          ),
        if (hasActive)
          Text(app.runningCounted, style: riverMuted(context)),
        if (target > 0 && completed == null && periodSeconds == null) ...[
          const Divider(height: 1),
          Text(
            app.todayAndGoal(
              app.duration(todaySeconds),
              app.duration(target),
            ),
            style: riverMuted(context),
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
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 4,
    children: [
      Text(label, style: riverMuted(context)),
      Text(value, style: riverReadout(context, primary ? 32 : 16)),
    ],
  );
}

Iterable<TimeEntry> _goalRecords(RiverStore store, String id) => store.entries
    .where((entry) => entry.endedAt != null && store.goalFor(entry)?.id == id);

double _fullSeconds(TimeEntry entry) =>
    TimeSpan(entry.startedAt, entry.endedAt!).seconds(entry);

String _goalDate(BuildContext context, DateTime date) =>
    MaterialLocalizations.of(context).formatCompactDate(date.toLocal());

Widget _heading(BuildContext context, String title) =>
    Semantics(header: true, child: Text(title, style: riverHeading(context)));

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

Widget _goalLink(
  BuildContext context, {
  required Widget child,
  required VoidCallback onTap,
}) {
  return RiverCard(
    child: prism.PressSurface(
      fill: Theme.of(context).colorScheme.surface,
      shape: RiverCard.shape,
      padding: const EdgeInsets.all(16),
      onPressed: onTap,
      look: prism.PressLook.tint,
      child: child,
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
  Widget build(BuildContext context) {
    final app = AppLocalizations.of(context);
    return RiverFormBody(
      title: widget.goal == null ? app.addGoalTitle : app.editGoal,
      busy: _saving,
      dirty:
          _title.text.trim() != (widget.goal?.title ?? '') ||
          _subtitle.text.trim() != (widget.goal?.subtitle ?? '') ||
          _color != (widget.goal?.color ?? RiverColor.mint),
      onClose: () => Navigator.pop(context),
      actionLabel: app.save,
      onAction: _saving ? null : _save,
      formKey: _form,
      error: _failed ? app.goalUpdateFailed : null,
      children: [
        RiverFormGroup(
          children: [
            RiverFormField(
              label: app.goalName,
              hint: app.requiredField,
              controller: _title,
              onChanged: (_) => setState(() {}),
              enabled: !_saving,
              autofocus: true,
              textInputAction: TextInputAction.next,
              validator: (value) {
                final title = value!.trim().toLowerCase();
                if (title.isEmpty) return app.goalNameRequired;
                if (widget.store.goals.any(
                  (goal) =>
                      goal.id != widget.goal?.id &&
                      goal.title.trim().toLowerCase() == title,
                )) {
                  return app.goalNameExists;
                }
                return null;
              },
            ),
            RiverFormField(
              label: app.goalDescription,
              hint: app.optionalField,
              controller: _subtitle,
              onChanged: (_) => setState(() {}),
              enabled: !_saving,
              textInputAction: TextInputAction.done,
            ),
            RiverFormPicker(
              label: app.color,
              value: app.colorName(_color),
              choices: [
                for (final color in RiverColor.values)
                  RiverFormChoice(
                    app.colorName(color),
                    color == _color,
                    () => setState(() => _color = color),
                  ),
              ],
              enabled: !_saving,
            ),
          ],
        ),
      ],
    );
  }
}
