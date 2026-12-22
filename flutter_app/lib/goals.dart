import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:prism_ui/card_surface.dart' as prism show PressLook;
import 'package:prism_ui/common_button.dart' as prism;
import 'package:prism_ui/press_surface.dart' as prism;
import 'package:prism_ui/shape.dart' as prism;
import 'package:prism_ui/slider.dart' as prism;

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
                          onPressed: () => showGoalForm(context, store),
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
                          onPressed: () => showGoalForm(context, store),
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

  Future<void> _startOrSwitchGoal(Goal goal) async {
    final active = widget.store.active;
    if (active != null) {
      await showRiverForm(
        context,
        TimerStartForm(
          store: widget.store,
          draft: TimerDraft(),
          switching: active,
          initialGoalId: goal.id,
        ),
        height: 640,
        detents: const [0.84],
      );
    } else {
      await showRiverForm(
        context,
        TimerStartForm(
          store: widget.store,
          draft: TimerDraft(),
          initialGoalId: goal.id,
        ),
        height: 580,
        detents: const [0.76],
      );
    }
  }

  Future<void> _backfillForGoal(Goal goal) => showRiverForm(
    context,
    EntryForm(
      store: widget.store,
      date: DateTime.now(),
      initialGoalId: goal.id,
    ),
  );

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
      return RiverPage(
        title: app.goalDetails,
        actions: [
          prism.TextButton(
            onPressed: _updating
                ? null
                : () => showGoalForm(context, widget.store, goal),
            child: Text(app.edit),
          ),
        ],
        builder: (context) {
          final gutter = riverPageGutter(context);
          return Center(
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
                      records.isEmpty ? 24 : 12,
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
                        if (goal.completedAt == null) ...[
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            spacing: 10,
                            children: [
                              if (!hasActive)
                                Row(
                                  spacing: 10,
                                  children: [
                                    Expanded(
                                      flex: 6,
                                      child: riverButton(
                                        context,
                                        label: widget.store.active == null
                                            ? app.startTimer
                                            : app.switchToGoal,
                                        icon: widget.store.active == null
                                            ? Icons.play_arrow_rounded
                                            : Icons.swap_horiz_rounded,
                                        expand: true,
                                        onPressed: _updating
                                            ? null
                                            : () => _startOrSwitchGoal(goal),
                                      ),
                                    ),
                                    Expanded(
                                      flex: 4,
                                      child: riverButton(
                                        context,
                                        label: app.backfill,
                                        icon: Icons.add_rounded,
                                        tonal: true,
                                        expand: true,
                                        onPressed: _updating
                                            ? null
                                            : () => _backfillForGoal(goal),
                                      ),
                                    ),
                                  ],
                                )
                              else
                                riverButton(
                                  context,
                                  label: app.backfill,
                                  icon: Icons.add_rounded,
                                  tonal: true,
                                  expand: true,
                                  onPressed: _updating
                                      ? null
                                      : () => _backfillForGoal(goal),
                                ),
                              riverButton(
                                context,
                                label: app.markComplete,
                                icon: Icons.check_rounded,
                                tonal: true,
                                expand: true,
                                onPressed: _updating ? null : _toggleGoal,
                              ),
                            ],
                          ),
                        ] else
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
        );
        },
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
  final tint = goal.tint(context);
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

Future<String?> showGoalForm(
  BuildContext context,
  RiverStore store, [
  Goal? goal,
]) => showRiverForm<String>(
  context,
  _GoalForm(store: store, goal: goal),
  height: 620,
);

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
  late int? _customRgb = widget.goal?.customRgb;
  late HSLColor? _customHsl = _customRgb == null
      ? null
      : HSLColor.fromColor(Color(0xff000000 | (_customRgb! & 0xffffff)));
  bool _customOpen = false;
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
      final savedId = await widget.store.saveGoal(
        id: widget.goal?.id,
        title: _title.text.trim(),
        subtitle: _subtitle.text.trim(),
        color: _color,
        customRgb: _customRgb,
        dailyTargetMinutes: widget.goal?.dailyTargetMinutes ?? 120,
      );
      if (mounted) Navigator.pop(context, savedId);
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _failed = true;
        });
      }
    }
  }

  void _selectCustom() {
    FocusScope.of(context).unfocus();
    setState(() {
      if (_customRgb == null) {
        final base = HSLColor.fromColor(_color.tint(context));
        final hsl = base.withLightness(base.lightness.clamp(0.15, 0.85));
        _customHsl = hsl;
        _customRgb = hsl.toColor().toARGB32() & 0xffffff;
        _customOpen = true;
      } else {
        _customOpen = !_customOpen;
      }
    });
  }

  void _updateCustomHsl(HSLColor hsl) {
    setState(() {
      _customHsl = hsl;
      _customRgb = hsl.toColor().toARGB32() & 0xffffff;
    });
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
          _color != (widget.goal?.color ?? RiverColor.mint) ||
          _customRgb != widget.goal?.customRgb,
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
            _GoalColorPicker(
              selected: _color,
              customRgb: _customRgb,
              customHsl: _customHsl,
              customOpen: _customOpen,
              enabled: !_saving,
              onSelectPreset: (color) => setState(() {
                _color = color;
                _customRgb = null;
                _customOpen = false;
              }),
              onTapCustom: _selectCustom,
              onChangeCustom: _updateCustomHsl,
            ),
          ],
        ),
      ],
    );
  }
}

class _GoalColorPicker extends StatelessWidget {
  const _GoalColorPicker({
    required this.selected,
    required this.customRgb,
    required this.customHsl,
    required this.customOpen,
    required this.enabled,
    required this.onSelectPreset,
    required this.onTapCustom,
    required this.onChangeCustom,
  });

  final RiverColor selected;
  final int? customRgb;
  final HSLColor? customHsl;
  final bool customOpen, enabled;
  final ValueChanged<RiverColor> onSelectPreset;
  final VoidCallback onTapCustom;
  final ValueChanged<HSLColor> onChangeCustom;

  static const _hueColors = [
    Color(0xFFFF0000),
    Color(0xFFFFFF00),
    Color(0xFF00FF00),
    Color(0xFF00FFFF),
    Color(0xFF0000FF),
    Color(0xFFFF00FF),
    Color(0xFFFF0000),
  ];

  @override
  Widget build(BuildContext context) {
    final app = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final activeTint = customRgb == null
        ? selected.tint(context)
        : Color(0xff000000 | (customRgb! & 0xffffff));
    final hsl = customHsl ?? HSLColor.fromColor(activeTint);
    final hex = (customRgb ?? (activeTint.toARGB32() & 0xffffff))
        .toRadixString(16)
        .padLeft(6, '0')
        .toUpperCase();
    final reduce = MediaQuery.disableAnimationsOf(context);

    final customPanel = customOpen && customRgb != null
        ? Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 4,
              children: [
                Row(
                  children: [
                    Text(app.customColor, style: riverListSubtitle(context)),
                    const Spacer(),
                    Text(
                      '#$hex',
                      key: const ValueKey('goal-custom-hex'),
                      style: riverListSubtitle(context).copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                Semantics(
                  label: app.colorHue,
                  child: prism.Slider(
                    key: const ValueKey('goal-hue-slider'),
                    value: hsl.hue,
                    min: 0,
                    max: 360,
                    onChanged: enabled
                        ? (hue) => onChangeCustom(hsl.withHue(hue))
                        : null,
                    shape: _ColorSliderShape(
                      colors: _hueColors,
                      thumbColor: HSLColor.fromAHSL(1, hsl.hue, 1, 0.5).toColor(),
                    ),
                  ),
                ),
                Semantics(
                  label: app.colorSaturation,
                  child: prism.Slider(
                    key: const ValueKey('goal-sat-slider'),
                    value: hsl.saturation,
                    min: 0,
                    max: 1,
                    onChanged: enabled
                        ? (sat) => onChangeCustom(hsl.withSaturation(sat))
                        : null,
                    shape: _ColorSliderShape(
                      colors: [
                        hsl.withSaturation(0).toColor(),
                        hsl.withSaturation(1).toColor(),
                      ],
                      thumbColor: activeTint,
                    ),
                  ),
                ),
                Semantics(
                  label: app.colorLightness,
                  child: prism.Slider(
                    key: const ValueKey('goal-light-slider'),
                    value: hsl.lightness,
                    min: 0.15,
                    max: 0.85,
                    onChanged: enabled
                        ? (light) => onChangeCustom(hsl.withLightness(light))
                        : null,
                    shape: _ColorSliderShape(
                      colors: [
                        hsl.withLightness(0.15).toColor(),
                        hsl.withLightness(0.5).toColor(),
                        hsl.withLightness(0.85).toColor(),
                      ],
                      thumbColor: activeTint,
                    ),
                  ),
                ),
              ],
            ),
          )
        : const SizedBox(width: double.infinity);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SizedBox(
            height: riverRowHeight,
            child: Row(
              children: [
                Text(
                  app.color,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: colors.onSurface,
                  ),
                ),
                const Spacer(),
                Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    color: activeTint,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  customRgb == null ? app.colorName(selected) : app.customColor,
                  style: riverListSubtitle(context).copyWith(
                    color: colors.onSurface,
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: LayoutBuilder(
            builder: (context, constraints) {
              const cell = RiverColorSwatch.size, minGap = 6.0;
              final columns = math.max(
                1,
                ((constraints.maxWidth + minGap) / (cell + minGap)).floor(),
              );
              final gap = columns > 1
                  ? ((constraints.maxWidth - columns * cell) / (columns - 1))
                        .floorToDouble()
                  : 0.0;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final color in RiverColor.values)
                    RiverColorSwatch(
                      key: ValueKey('goal-color-${color.name}'),
                      tint: color.tint(context),
                      label: app.colorName(color),
                      selected: customRgb == null && color == selected,
                      onPressed: enabled ? () => onSelectPreset(color) : null,
                    ),
                  if (customRgb != null)
                    RiverColorSwatch(
                      key: const ValueKey('goal-custom-color'),
                      tint: activeTint,
                      label: app.customColor,
                      selected: true,
                      onPressed: enabled ? onTapCustom : null,
                    )
                  else
                    Semantics(
                      button: true,
                      selected: false,
                      label: app.customColor,
                      child: SizedBox.square(
                        dimension: RiverColorSwatch.size,
                        child: prism.PressSurface(
                          key: const ValueKey('goal-custom-color'),
                          fill: Colors.transparent,
                          shape: prism.AppShape.circle,
                          childFills: true,
                          tapTarget: const Size(48, 48),
                          onPressed: enabled ? onTapCustom : null,
                          child: Center(
                            child: Container(
                              width: RiverColorSwatch.dot,
                              height: RiverColorSwatch.dot,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: SweepGradient(colors: _hueColors),
                              ),
                              alignment: Alignment.center,
                              child: Container(
                                width: 18,
                                height: 18,
                                decoration: BoxDecoration(
                                  color: riverSheetCardColor(context),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  Icons.add_rounded,
                                  size: 14,
                                  color: colors.onSurface,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
        if (reduce)
          customPanel
        else
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: customPanel,
          ),
      ],
    );
  }
}

class _ColorSliderShape extends prism.SliderShape {
  const _ColorSliderShape({required this.colors, required this.thumbColor});

  final List<Color> colors;
  final Color thumbColor;

  @override
  double get height => 44;

  @override
  double get thumbInset => 12;

  @override
  void paint(
    Canvas canvas,
    Size size, {
    required double value,
    required double activation,
    required bool enabled,
    required int? divisions,
    required TextDirection textDirection,
  }) {
    final trackRect = Rect.fromCenter(
      center: Offset(size.width / 2, size.height / 2),
      width: size.width - thumbInset * 2 + 16,
      height: 16,
    );
    final rrect = RRect.fromRectAndRadius(trackRect, const Radius.circular(8));
    final trackColors = textDirection == TextDirection.rtl
        ? colors.reversed.toList()
        : colors;
    if (!enabled) {
      canvas.saveLayer(
        Offset.zero & size,
        Paint()..color = const Color(0x80FFFFFF),
      );
    }
    canvas.drawRRect(
      rrect,
      Paint()..shader = LinearGradient(colors: trackColors).createShader(trackRect),
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = const Color(0x26000000),
    );
    final t = textDirection == TextDirection.rtl ? 1 - value : value;
    final cx = thumbInset + (size.width - thumbInset * 2) * t;
    final cy = size.height / 2;
    final radius = 11.0 + 1.5 * activation;
    canvas.drawCircle(
      Offset(cx, cy + 1),
      radius,
      Paint()..color = const Color(0x33000000),
    );
    canvas.drawCircle(
      Offset(cx, cy),
      radius,
      Paint()..color = const Color(0xFFFFFFFF),
    );
    canvas.drawCircle(Offset(cx, cy), radius - 3, Paint()..color = thumbColor);
    if (!enabled) {
      canvas.restore();
    }
  }
}
