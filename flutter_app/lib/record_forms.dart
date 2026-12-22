import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:prism_ui/card_surface.dart' as prism show PressLook;
import 'package:prism_ui/common_button.dart' as prism;
import 'package:prism_ui/dialog.dart' as prism;
import 'package:prism_ui/inherited.dart' as prism;
import 'package:prism_ui/list_row.dart' as prism;
import 'package:prism_ui/navigation_dock.dart' as prism show ElasticPress;
import 'package:prism_ui/press_surface.dart' as prism;
import 'package:prism_ui/shape.dart' as prism;
import 'package:prism_ui/sheet.dart' as prism;
import 'package:prism_ui/typography.dart' as prism;

import 'app_localizations.dart';
import 'goals.dart';
import 'river_model.dart';
import 'river_ui.dart';
import 'unfold_group.dart';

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
  const TimerStartForm({
    super.key,
    required this.store,
    required this.draft,
    this.switching,
    this.initialGoalId,
  });
  final RiverStore store;
  final TimerDraft draft;
  final TimeEntry? switching;
  final String? initialGoalId;

  @override
  State<TimerStartForm> createState() => _TimerStartFormState();
}

class _TimerStartFormState extends State<TimerStartForm> {
  bool _busy = false;
  bool _switchTimeOpen = false;
  String? _error;
  String? _switchCategoryId, _switchSubcategoryId, _switchGoalId;
  DateTime? _switchAt;

  bool get _isSwitching => widget.switching != null;

  String? get _categoryId =>
      _isSwitching ? _switchCategoryId : widget.draft.categoryId;
  set _categoryId(String? value) {
    if (_isSwitching) {
      _switchCategoryId = value;
    } else {
      widget.draft.categoryId = value;
    }
  }

  String? get _subcategoryId =>
      _isSwitching ? _switchSubcategoryId : widget.draft.subcategoryId;
  set _subcategoryId(String? value) {
    if (_isSwitching) {
      _switchSubcategoryId = value;
    } else {
      widget.draft.subcategoryId = value;
    }
  }

  String? get _goalId => _isSwitching ? _switchGoalId : widget.draft.goalId;
  set _goalId(String? value) {
    if (_isSwitching) {
      _switchGoalId = value;
    } else {
      widget.draft.goalId = value;
    }
  }

  @override
  void initState() {
    super.initState();
    final switching = widget.switching;
    final initialGoalId = widget.initialGoalId;
    if (switching != null) {
      _switchCategoryId = switching.categoryId;
      _switchSubcategoryId = switching.subcategoryId;
      final preferredGoal = initialGoalId ?? switching.goalId;
      final activeGoal = widget.store.goals.any(
        (g) => g.id == preferredGoal && g.completedAt == null,
      );
      _switchGoalId = activeGoal ? preferredGoal : null;
    } else if (initialGoalId != null &&
        widget.store.goals.any(
          (g) => g.id == initialGoalId && g.completedAt == null,
        )) {
      widget.draft.goalId = initialGoalId;
      if (widget.draft.categoryId == null) {
        final suggested = widget.store.lastCategoryForGoal(initialGoalId);
        if (suggested != null) {
          widget.draft.categoryId = suggested.categoryId;
          widget.draft.subcategoryId = suggested.subcategoryId;
        }
      }
    }
  }

  bool get _dirty {
    final switching = widget.switching;
    if (switching == null) {
      return _categoryId != null || _goalId != null;
    }
    final initialGoal = widget.store.goals.any(
      (g) => g.id == switching.goalId && g.completedAt == null,
    )
        ? switching.goalId
        : null;
    return _switchCategoryId != switching.categoryId ||
        _switchSubcategoryId != switching.subcategoryId ||
        _switchGoalId != initialGoal ||
        _switchAt != null;
  }

  RiverInputError? get _switchValidation => !_isSwitching
      ? null
      : widget.store.switchError(
          categoryId: _switchCategoryId,
          subcategoryId: _switchSubcategoryId,
          goalId: _switchGoalId,
          at: _switchAt,
        );

  bool get _canSubmit {
    if (_busy) return false;
    if (_isSwitching) return _switchValidation == null;
    return _categoryId != null;
  }

  Future<void> _createGoal() async {
    if (_busy) return;
    final createdId = await showGoalForm(context, widget.store);
    if (createdId == null || !mounted) return;
    setState(() {
      _goalId = createdId;
      _error = null;
    });
  }

  void _toggleGoal(Goal goal, String? selectedGoal) {
    setState(() {
      final selecting = selectedGoal != goal.id;
      _goalId = selecting ? goal.id : null;
      // When starting fresh, picking a goal first prefills its last used category.
      if (selecting && !_isSwitching && _categoryId == null) {
        final suggested = widget.store.lastCategoryForGoal(goal.id);
        if (suggested != null) {
          _categoryId = suggested.categoryId;
          _subcategoryId = suggested.subcategoryId;
        }
      }
      _error = null;
    });
  }

  Future<void> _pickSwitchTime() async {
    final switching = widget.switching;
    if (_busy || switching == null) return;
    final now = DateTime.now();
    final initial = _switchAt ?? now;
    DateTime day = DateTime(initial.year, initial.month, initial.day);
    if (civilDay(switching.startedAt) != civilDay(now)) {
      final pickedDay = await showDatePicker(
        context: context,
        initialDate: day,
        firstDate: civilDay(switching.startedAt),
        lastDate: civilDay(now),
      );
      if (pickedDay == null || !mounted) return;
      day = pickedDay;
    }
    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (pickedTime == null || !mounted) return;
    var candidate = DateTime(
      day.year,
      day.month,
      day.day,
      pickedTime.hour,
      pickedTime.minute,
    );
    // When spanning midnight without a date picker step, keep the chosen time in range.
    if (candidate.isAfter(now)) {
      final yesterday = candidate.subtract(const Duration(days: 1));
      if (yesterday.isAfter(switching.startedAt)) {
        candidate = yesterday;
      }
    }
    setState(() {
      _switchAt = candidate;
      _error = null;
    });
  }

  Future<void> _submit() async {
    final id = _categoryId;
    if (!_canSubmit || id == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_isSwitching) {
        await widget.store.switchActive(
          id,
          subcategoryId: _subcategoryId,
          goalId: _goalId,
          at: _switchAt,
        );
      } else {
        await widget.store.start(
          id,
          subcategoryId: _subcategoryId,
          goalId: _goalId,
        );
        widget.draft.clear();
      }
      HapticFeedback.lightImpact();
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = _saveMessage(context, error);
        });
      }
    }
  }

  String _activitySummary(AppLocalizations app, TimeEntry entry) {
    final category = app.category(widget.store.categoryFor(entry));
    final subcategory = widget.store.subcategoryFor(entry);
    final goal = widget.store.goalFor(entry);
    final parts = [
      category,
      if (subcategory != null) app.subcategory(subcategory),
      if (goal != null) goal.title,
    ];
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final app = AppLocalizations.of(context);
    final store = widget.store;
    final switching = widget.switching;
    final goals = store.goalsByRecentUsage();
    final categoryId = _categoryId;
    final subcategoryId = _subcategoryId;
    final subcategories = categoryId == null
        ? const <ActivitySubcategory>[]
        : store.subcategories
              .where((s) => s.categoryId == categoryId)
              .toList();
    final selectedGoal = goals.any((g) => g.id == _goalId) ? _goalId : null;
    final colors = Theme.of(context).colorScheme;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final switchError = _switchValidation;
    final now = DateTime.now();
    final quickOffsets = switching == null
        ? const <int>[]
        : [
            for (final minutes in const [5, 10, 15, 30])
              if (now
                  .subtract(Duration(minutes: minutes))
                  .isAfter(switching.startedAt))
                minutes,
          ];
    final subcategorySection = subcategories.isEmpty
        ? const SizedBox(width: double.infinity)
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 14),
                child: Divider(height: 1),
              ),
              _sectionHeader(
                context,
                app.subcategoryPicker,
                trailing: app.optionalField,
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final s in subcategories)
                    _choiceChip(
                      context,
                      label: app.subcategory(s),
                      selected: subcategoryId == s.id,
                      onPressed: _busy
                          ? null
                          : () => setState(() {
                              _subcategoryId =
                                  subcategoryId == s.id ? null : s.id;
                              _error = null;
                            }),
                    ),
                ],
              ),
            ],
          );
    final actionLabel = _isSwitching ? app.switchAction : app.startTimer;
    return RiverFormBody(
      title: _isSwitching ? app.switchTitle : app.startRecording,
      busy: _busy,
      dirty: _dirty,
      error: _error,
      onClose: () {
        if (!_isSwitching) widget.draft.clear();
        Navigator.pop(context);
      },
      actionLabel: actionLabel,
      onAction: _canSubmit ? _submit : null,
      children: [
        if (switching != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              spacing: 8,
              children: [
                riverColorDot(
                  store.categoryFor(switching).color.tint(context),
                  size: 10,
                ),
                Expanded(
                  child: Text(
                    app.switchingFrom(_activitySummary(app, switching)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: riverMuted(context)?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: colors.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
        RiverCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _sectionHeader(
                context,
                app.categoryField,
                trailing: categoryId == null
                    ? (selectedGoal != null
                          ? app.riverError(
                              const RiverInputError(
                                RiverErrorCode.missingCategory,
                              ),
                            )
                          : app.requiredField)
                    : null,
                emphasizeTrailing: categoryId == null && selectedGoal != null,
              ),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, constraints) {
                  final large = MediaQuery.textScalerOf(context).scale(15) > 22;
                  final minWidth = large ? 130 : 70;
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
                            selected: categoryId == category.id,
                            child: prism.PressSurface(
                              fill: categoryId == category.id
                                  ? colors.primaryContainer
                                  : _sheetChipFill(context),
                              shape: prism.AppShape.md,
                              look: prism.PressLook.tint,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 8,
                              ),
                              onPressed: _busy
                                  ? null
                                  : () {
                                      HapticFeedback.selectionClick();
                                      setState(() {
                                        if (_categoryId != category.id) {
                                          _categoryId = category.id;
                                          _subcategoryId = null;
                                        }
                                        _error = null;
                                      });
                                    },
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(minHeight: 46),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    ExcludeSemantics(
                                      child: Icon(
                                        categoryId == category.id
                                            ? Icons.check_rounded
                                            : categoryIcon(category.symbol),
                                        color: categoryId == category.id
                                            ? colors.onPrimaryContainer
                                            : category.color.tint(context),
                                        size: 22,
                                      ),
                                    ),
                                    const SizedBox(height: 5),
                                    Text(
                                      app.category(category),
                                      textAlign: TextAlign.center,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium
                                          ?.copyWith(
                                            fontWeight:
                                                categoryId == category.id
                                                ? FontWeight.w600
                                                : FontWeight.w500,
                                            color: categoryId == category.id
                                                ? colors.onPrimaryContainer
                                                : colors.onSurface,
                                          ),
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
              if (reduce)
                subcategorySection
              else
                AnimatedSize(
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.topCenter,
                  child: subcategorySection,
                ),
            ],
          ),
        ),
        if (goals.isNotEmpty)
          RiverCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _sectionHeader(
                  context,
                  app.goal,
                  trailingWidget: _inlineAction(
                    context,
                    label: app.newGoalShort,
                    icon: Icons.add_rounded,
                    onPressed: _busy ? null : _createGoal,
                  ),
                ),
                const SizedBox(height: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 8,
                  children: [
                    for (final g in goals)
                      _goalOptionRow(
                        context,
                        goal: g,
                        selected: selectedGoal == g.id,
                        onPressed: _busy
                            ? null
                            : () => _toggleGoal(g, selectedGoal),
                      ),
                  ],
                ),
              ],
            ),
          )
        else
          RiverCard(
            child: RiverFormRow(
              label: app.goal,
              value: '+ ${app.newGoalShort}',
              onPressed: _busy ? null : _createGoal,
            ),
          ),
        if (switching != null)
          RiverCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                RiverFormRow(
                  label: app.switchTimeLabel,
                  value: _switchAt == null
                      ? app.nowLabel
                      : (civilDay(_switchAt!) == civilDay(now)
                            ? app.clockTime(_switchAt!)
                            : '${app.shortDate(_switchAt!)} ${app.clockTime(_switchAt!)}'),
                  hasFollowingContent: _switchTimeOpen,
                  onPressed: _busy
                      ? null
                      : () => setState(() => _switchTimeOpen = !_switchTimeOpen),
                ),
                if (reduce)
                  if (_switchTimeOpen)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: 10,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _choiceChip(
                                context,
                                label: app.nowLabel,
                                selected: _switchAt == null,
                                onPressed: _busy
                                    ? null
                                    : () => setState(() {
                                        _switchAt = null;
                                        _error = null;
                                      }),
                              ),
                              for (final minutes in quickOffsets)
                                _choiceChip(
                                  context,
                                  label: app.minutesAgo(minutes),
                                  selected:
                                      _switchAt != null &&
                                      (now.difference(_switchAt!).inMinutes -
                                                  minutes)
                                              .abs() <=
                                          1 &&
                                      now.difference(_switchAt!).inSeconds >=
                                          minutes * 60 - 30 &&
                                      now.difference(_switchAt!).inSeconds <=
                                          minutes * 60 + 30,
                                  onPressed: _busy
                                      ? null
                                      : () => setState(() {
                                          _switchAt = DateTime.now().subtract(
                                            Duration(minutes: minutes),
                                          );
                                          _error = null;
                                        }),
                                ),
                              _choiceChip(
                                context,
                                label: app.pickTime,
                                icon: Icons.schedule_rounded,
                                selected: false,
                                onPressed: _busy ? null : _pickSwitchTime,
                              ),
                            ],
                          ),
                          if (_switchAt != null &&
                              _switchAt!.isAfter(switching.startedAt) &&
                              !_switchAt!.isAfter(now))
                            Text(
                              app.switchPreview(
                                app.duration(
                                  _switchAt!
                                      .difference(switching.startedAt)
                                      .inSeconds,
                                ),
                                app.duration(
                                  now.difference(_switchAt!).inSeconds,
                                ),
                              ),
                              style: riverMuted(context),
                            ),
                        ],
                      ),
                    )
                  else
                    const SizedBox(width: double.infinity)
                else
                  AnimatedSize(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.topCenter,
                    child: _switchTimeOpen
                        ? Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              spacing: 10,
                              children: [
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    _choiceChip(
                                      context,
                                      label: app.nowLabel,
                                      selected: _switchAt == null,
                                      onPressed: _busy
                                          ? null
                                          : () => setState(() {
                                              _switchAt = null;
                                              _error = null;
                                            }),
                                    ),
                                    for (final minutes in quickOffsets)
                                      _choiceChip(
                                        context,
                                        label: app.minutesAgo(minutes),
                                        selected:
                                            _switchAt != null &&
                                            (now
                                                        .difference(_switchAt!)
                                                        .inMinutes -
                                                    minutes)
                                                .abs() <=
                                                1 &&
                                            now
                                                    .difference(_switchAt!)
                                                    .inSeconds >=
                                                minutes * 60 - 30 &&
                                            now
                                                    .difference(_switchAt!)
                                                    .inSeconds <=
                                                minutes * 60 + 30,
                                        onPressed: _busy
                                            ? null
                                            : () => setState(() {
                                                _switchAt = DateTime.now()
                                                    .subtract(
                                                      Duration(
                                                        minutes: minutes,
                                                      ),
                                                    );
                                                _error = null;
                                              }),
                                      ),
                                    _choiceChip(
                                      context,
                                      label: app.pickTime,
                                      icon: Icons.schedule_rounded,
                                      selected: false,
                                      onPressed: _busy ? null : _pickSwitchTime,
                                    ),
                                  ],
                                ),
                                if (_switchAt != null &&
                                    _switchAt!.isAfter(switching.startedAt) &&
                                    !_switchAt!.isAfter(now))
                                  Text(
                                    app.switchPreview(
                                      app.duration(
                                        _switchAt!
                                            .difference(switching.startedAt)
                                            .inSeconds,
                                      ),
                                      app.duration(
                                        now.difference(_switchAt!).inSeconds,
                                      ),
                                    ),
                                    style: riverMuted(context),
                                  ),
                              ],
                            ),
                          )
                        : const SizedBox(width: double.infinity),
                  ),
              ],
            ),
          ),
        if (switchError != null &&
            switchError.code != RiverErrorCode.sameActivity)
          Text(app.riverError(switchError), style: riverMuted(context)),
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
    this.initialGoalId,
  });
  final RiverStore store;
  final DateTime date;
  final TimeEntry? entry;
  final String? initialGoalId;

  @override
  State<EntryForm> createState() => _EntryFormState();
}

class _EntryFormState extends State<EntryForm> {
  String? _categoryId, _subcategoryId, _goalId, _saveError;
  late DateTime _start, _end;
  late final (String?, String?, String?, DateTime, DateTime) _original;
  bool _busy = false;

  bool get _isRunning => widget.entry != null && widget.entry!.endedAt == null;

  (String?, String?, String?, DateTime, DateTime) get _values =>
      (_categoryId, _subcategoryId, _goalId, _start, _end);

  @override
  void initState() {
    super.initState();
    final entry = widget.entry;
    if (entry != null) {
      _start = entry.startedAt;
      _end = entry.endedAt ?? DateTime.now();
      _categoryId = entry.categoryId;
      _subcategoryId = entry.subcategoryId;
      _goalId = entry.goalId;
    } else {
      final range = widget.store.suggestedBackfillRange(widget.date);
      _start = range.start;
      _end = range.end;
      _goalId = widget.initialGoalId;
      if (_goalId != null) {
        final suggested = widget.store.lastCategoryForGoal(_goalId!);
        _categoryId = suggested?.categoryId;
        _subcategoryId = suggested?.subcategoryId;
      }
    }
    _original = _values;
  }

  RiverInputError? get _errorObject => _isRunning
      ? widget.store.activeEntryError(
          id: widget.entry!.id,
          categoryId: _categoryId,
          subcategoryId: _subcategoryId,
          goalId: _goalId,
          start: _start,
        )
      : widget.store.entryError(
          id: widget.entry?.id,
          categoryId: _categoryId,
          subcategoryId: _subcategoryId,
          goalId: _goalId,
          start: _start,
          end: _end,
        );

  Future<void> _pickDate(bool isStart) async {
    final initial = isStart ? _start : _end;
    final now = DateTime.now();
    final day = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(math.min(2000, initial.year)),
      lastDate: DateTime(math.max(now.year, initial.year) + 1),
    );
    if (day == null || !mounted) return;
    final picked = DateTime(
      day.year,
      day.month,
      day.day,
      initial.hour,
      initial.minute,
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

  Future<void> _pickClockTime(bool isStart) async {
    final initial = isStart ? _start : _end;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (time == null || !mounted) return;
    final picked = DateTime(
      initial.year,
      initial.month,
      initial.day,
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

  Future<void> _createGoal() async {
    if (_busy) return;
    final createdId = await showGoalForm(context, widget.store);
    if (createdId == null || !mounted) return;
    setState(() {
      _goalId = createdId;
      _saveError = null;
    });
  }

  Future<void> _save() async {
    if (_busy || _errorObject != null) return;
    setState(() {
      _busy = true;
      _saveError = null;
    });
    try {
      if (_isRunning) {
        await widget.store.updateActive(
          id: widget.entry!.id,
          categoryId: _categoryId!,
          subcategoryId: _subcategoryId,
          goalId: _goalId,
          start: _start,
        );
      } else {
        await widget.store.saveEntry(
          id: widget.entry?.id,
          categoryId: _categoryId!,
          subcategoryId: _subcategoryId,
          goalId: _goalId,
          start: _start,
          end: _end,
        );
      }
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _saveError = _saveMessage(context, error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppLocalizations.of(context);
    final store = widget.store;
    final goals = _isRunning
        ? [
            ...store.goalsByRecentUsage(),
            for (final item in store.goals)
              if (item.completedAt != null && item.id == widget.entry?.goalId)
                item,
          ]
        : store.goalsByRecentUsage(includeCompleted: true);
    final category = store.categories
        .where((item) => item.id == _categoryId)
        .firstOrNull;
    final subcategories = category == null
        ? const <ActivitySubcategory>[]
        : store.subcategories
              .where((item) => item.categoryId == category.id)
              .toList();
    final subcategory = subcategories
        .where((item) => item.id == _subcategoryId)
        .firstOrNull;
    final goal = goals.where((item) => item.id == _goalId).firstOrNull;
    Widget picker({
      required String label,
      required String hint,
      String? value,
      Color? valueAccent,
      required List<RiverFormChoice> choices,
    }) => RiverFormPicker(
      label: label,
      hint: hint,
      value: value,
      valueAccent: valueAccent,
      choices: choices,
      enabled: !_busy,
    );
    return RiverFormBody(
      title: _isRunning
          ? app.editRunningTitle
          : (widget.entry == null ? app.backfillTitle : app.editRecord),
      busy: _busy,
      dirty: _values != _original,
      onClose: () => Navigator.pop(context),
      error: _saveError,
      actionLabel: app.save,
      onAction: _errorObject == null && !_busy ? _save : null,
      children: [
        RiverFormGroup(
          children: [
            picker(
              label: app.categoryField,
              hint: app.requiredField,
              value: category == null ? null : app.category(category),
              choices: [
                for (final item in store.categories)
                  RiverFormChoice(
                    app.category(item),
                    item.id == _categoryId,
                    () => setState(() {
                      _categoryId = item.id;
                      _subcategoryId = null;
                      _saveError = null;
                    }),
                  ),
              ],
            ),
            if (subcategories.isNotEmpty)
              picker(
                label: app.subcategoryField,
                hint: app.optionalField,
                value: subcategory == null
                    ? (_categoryId == null ? null : app.noSubcategoryOption)
                    : app.subcategory(subcategory),
                choices: [
                  RiverFormChoice(
                    app.noSubcategoryOption,
                    _subcategoryId == null,
                    () => setState(() {
                      _subcategoryId = null;
                      _saveError = null;
                    }),
                  ),
                  for (final item in subcategories)
                    RiverFormChoice(
                      app.subcategory(item),
                      item.id == _subcategoryId,
                      () => setState(() {
                        _subcategoryId = item.id;
                        _saveError = null;
                      }),
                    ),
                ],
              ),
            for (final (label, date, start) in [
              (app.startLabel, _start, true),
              if (!_isRunning) (app.endLabel, _end, false),
            ])
              _DateTimeRow(
                label: label,
                dateText: app.compactDate(date),
                timeText: app.clockTime(date),
                onPickDate: _busy ? null : () => _pickDate(start),
                onPickTime: _busy ? null : () => _pickClockTime(start),
              ),
            picker(
              label: app.goal,
              hint: app.optionalField,
              value: goal?.title,
              valueAccent: goal?.tint(context),
              choices: [
                RiverFormChoice(
                  app.noGoalOption,
                  _goalId == null,
                  () => setState(() {
                    _goalId = null;
                    _saveError = null;
                  }),
                ),
                for (final item in goals)
                  RiverFormChoice(
                    item.completedAt == null
                        ? item.title
                        : app.completedSuffix(item.title),
                    item.id == _goalId,
                    () => setState(() {
                      _goalId = item.id;
                      _saveError = null;
                    }),
                    accent: item.tint(context),
                  ),
                RiverFormChoice(
                  app.newGoalShort,
                  false,
                  _createGoal,
                  icon: Icons.add_rounded,
                ),
              ],
            ),
          ],
        ),
        if (_isRunning)
          Text(app.editRunningHint, style: riverMuted(context))
        else if (_end.isAfter(_start))
          Text(
            app.durationLine(
              app.duration(_end.difference(_start).inSeconds),
            ),
            style: riverMuted(context),
          ),
        // The check stays disabled for an invalid range; explain it without alarm.
        if (_categoryId != null && _errorObject != null)
          Text(app.riverError(_errorObject!), style: riverMuted(context)),
      ],
    );
  }
}

class _DateTimeRow extends StatelessWidget {
  const _DateTimeRow({
    required this.label,
    required this.dateText,
    required this.timeText,
    required this.onPickDate,
    required this.onPickTime,
  });

  final String label, dateText, timeText;
  final VoidCallback? onPickDate, onPickTime;

  Widget _pill(
    BuildContext context, {
    required String text,
    required String semanticsLabel,
    required VoidCallback? onPressed,
  }) {
    final colors = Theme.of(context).colorScheme;
    final fill = colors.brightness == Brightness.dark
        ? colors.surface.withValues(alpha: .55)
        : colors.surfaceContainerLow;
    return Semantics(
      button: true,
      label: semanticsLabel,
      child: prism.PressSurface(
        fill: fill,
        shape: prism.AppShape.sm,
        look: prism.PressLook.tint,
        minimum: const BoxConstraints(minHeight: 34),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        onPressed: onPressed,
        child: Text(
          text,
          style: riverListSubtitle(context).copyWith(
            color: colors.onSurface,
            fontWeight: FontWeight.w500,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final compact = MediaQuery.textScalerOf(context).scale(16) > 22;
    final controls = Wrap(
      spacing: 8,
      runSpacing: 6,
      alignment: WrapAlignment.end,
      children: [
        _pill(
          context,
          text: dateText,
          semanticsLabel: '$label · ${app.changeDate}',
          onPressed: onPickDate,
        ),
        _pill(
          context,
          text: timeText,
          semanticsLabel: '$label · ${app.changeTime}',
          onPressed: onPickTime,
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: compact
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 8,
              children: [
                Text(
                  label,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: colors.onSurface,
                  ),
                ),
                controls,
              ],
            )
          : Row(
              spacing: 12,
              children: [
                Text(
                  label,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: colors.onSurface,
                  ),
                ),
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: controls,
                  ),
                ),
              ],
            ),
    );
  }
}

Color _sheetChipFill(BuildContext context) {
  final colors = Theme.of(context).colorScheme;
  return colors.brightness == Brightness.dark
      ? colors.surface
      : colors.surfaceContainerHighest;
}

Widget _inlineAction(
  BuildContext context, {
  required String label,
  required IconData icon,
  required VoidCallback? onPressed,
}) {
  final colors = Theme.of(context).colorScheme;
  return prism.PressSurface(
    fill: Colors.transparent,
    shape: prism.AppShape.full,
    look: prism.PressLook.tint,
    minimum: const BoxConstraints(minHeight: 32),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    onPressed: onPressed,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        Icon(icon, size: 16, color: colors.primary),
        Text(
          label,
          style: riverMuted(context)?.copyWith(
            color: colors.primary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );
}

Widget _sectionHeader(
  BuildContext context,
  String label, {
  String? trailing,
  Widget? trailingWidget,
  bool emphasizeTrailing = false,
}) {
  final colors = Theme.of(context).colorScheme;
  return Row(
    children: [
      Expanded(
        child: Text(
          label,
          style: riverMuted(context)?.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
      if (trailingWidget != null)
        trailingWidget
      else if (trailing != null)
        Text(
          trailing,
          style: riverMuted(context)?.copyWith(
            color: emphasizeTrailing ? colors.primary : colors.onSurfaceVariant,
            fontWeight: emphasizeTrailing ? FontWeight.w600 : null,
          ),
        ),
    ],
  );
}

Widget _goalOptionRow(
  BuildContext context, {
  required Goal goal,
  required bool selected,
  required VoidCallback? onPressed,
}) {
  final colors = Theme.of(context).colorScheme;
  final foreground = selected ? colors.onPrimaryContainer : colors.onSurface;
  return Semantics(
    selected: selected,
    child: prism.PressSurface(
      fill: selected ? colors.primaryContainer : _sheetChipFill(context),
      shape: prism.AppShape.md,
      look: prism.PressLook.tint,
      minimum: const BoxConstraints(minHeight: 48),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      onPressed: onPressed == null
          ? null
          : () {
              HapticFeedback.selectionClick();
              onPressed();
            },
      child: Row(
        spacing: 12,
        children: [
          riverColorDot(goal.tint(context), size: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              spacing: 2,
              children: [
                Text(
                  goal.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: foreground,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
                if (goal.subtitle.isNotEmpty)
                  Text(
                    goal.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: riverMuted(context),
                  ),
              ],
            ),
          ),
          if (selected)
            ExcludeSemantics(
              child: Icon(Icons.check_rounded, size: 20, color: foreground),
            ),
        ],
      ),
    ),
  );
}

Widget _choiceChip(
  BuildContext context, {
  required String label,
  required bool selected,
  Color? accent,
  IconData? icon,
  required VoidCallback? onPressed,
}) {
  final colors = Theme.of(context).colorScheme;
  final foreground = selected ? colors.onPrimaryContainer : colors.onSurface;
  return Semantics(
    selected: selected,
    child: prism.PressSurface(
      fill: selected ? colors.primaryContainer : _sheetChipFill(context),
      shape: prism.AppShape.full,
      look: prism.PressLook.tint,
      minimum: const BoxConstraints(minHeight: 40),
      tapTarget: const Size(48, 48),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      onPressed: onPressed == null
          ? null
          : () {
              HapticFeedback.selectionClick();
              onPressed();
            },
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          if (accent != null)
            riverColorDot(accent)
          else if (icon != null)
            ExcludeSemantics(
              child: Icon(icon, size: 16, color: selected ? foreground : colors.primary),
            )
          else if (selected)
            ExcludeSemantics(
              child: Icon(Icons.check_rounded, size: 16, color: foreground),
            ),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: prism.AppTextStyle.subheadline
                  .of(context, emphasized: selected)
                  .copyWith(color: foreground),
            ),
          ),
          if (selected && accent != null)
            ExcludeSemantics(
              child: Icon(Icons.check_rounded, size: 16, color: foreground),
            ),
        ],
      ),
    ),
  );
}

class RiverFormBody extends StatefulWidget {
  const RiverFormBody({
    super.key,
    required this.title,
    required this.busy,
    required this.onClose,
    required this.actionLabel,
    required this.onAction,
    required this.children,
    required this.dirty,
    this.error,
    this.formKey,
  });
  final String title;
  final bool busy, dirty;
  final VoidCallback onClose;
  final String actionLabel;
  final VoidCallback? onAction;
  final List<Widget> children;
  final String? error;
  final GlobalKey<FormState>? formKey;

  @override
  State<RiverFormBody> createState() => _RiverFormBodyState();
}

class _RiverFormBodyState extends State<RiverFormBody> {
  bool _confirming = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final dismiss = prism.SheetDismissScope.of(context);
    if (dismiss != null) dismiss.value = _requestClose;
  }

  Future<void> _requestClose() async {
    if (!mounted || widget.busy || _confirming) return;
    if (!widget.dirty) {
      widget.onClose();
      return;
    }
    final app = AppLocalizations.of(context);
    _confirming = true;
    try {
      final result = await prism.showFloatingDialog<bool>(
        context: context,
        child: Builder(
          builder: (context) => prism.AlertDialog(
            title: app.unsavedChanges,
            destructive: widget.onAction == null,
            actions: [
              prism.TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(app.keepEditing),
              ),
              prism.TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(app.discardChanges),
              ),
              if (widget.onAction != null)
                prism.TextButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: Text(widget.actionLabel),
                ),
            ],
          ),
        ),
      );
      if (!mounted || widget.busy) return;
      if (result == true) widget.onAction?.call();
      if (result == false) widget.onClose();
    } finally {
      _confirming = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final content = ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        for (final child in widget.children)
          Padding(padding: const EdgeInsets.only(bottom: 12), child: child),
        if (widget.error case final error?)
          Semantics(
            liveRegion: true,
            child: Text(error, style: TextStyle(color: colors.error)),
          ),
      ],
    );
    return PopScope(
      canPop: !widget.busy && !widget.dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _requestClose();
      },
      // The sheet sits on the page surface; a group card is the next step up,
      // so the fill separates it without a shadow.
      child: Material(
        type: MaterialType.transparency,
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              // The sheet's pull indicator; Prism's own forms don't draw one.
              ExcludeSemantics(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(top: 8),
                  decoration: BoxDecoration(
                    color: colors.onSurfaceVariant.withValues(alpha: .4),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Row(
                  children: [
                    riverRoundButton(
                      context,
                      icon: CupertinoIcons.xmark,
                      label: AppLocalizations.of(context).close,
                      onPressed: widget.busy ? null : _requestClose,
                    ),
                    Expanded(
                      child: Center(
                        child: Text(
                          widget.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    riverRoundButton(
                      context,
                      label: widget.actionLabel,
                      prominent: true,
                      onPressed: widget.busy ? null : widget.onAction,
                      child: widget.busy
                          ? SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: colors.onSurfaceVariant,
                              ),
                            )
                          : const Icon(Icons.check_rounded, size: 22),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: widget.formKey == null
                    ? content
                    : Form(key: widget.formKey, child: content),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A sheet's fields, grouped on one card with a divider between rows.
class RiverFormGroup extends StatelessWidget {
  const RiverFormGroup({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => RiverGroup(children: children);
}

/// A label with its chosen value or hint on the right; tapping opens a picker.
class RiverFormRow extends StatelessWidget {
  const RiverFormRow({
    super.key,
    required this.label,
    this.value,
    this.valueAccent,
    this.hint,
    this.onPressed,
    this.hasFollowingContent = false,
  });

  final String label;
  final String? value, hint;
  final Color? valueAccent;
  final VoidCallback? onPressed;
  final bool hasFollowingContent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final text = value ?? hint;
    return prism.PressSurface(
      fill: riverSheetCardColor(context),
      shape: riverGroupRowShape(
        context,
        hasFollowingContent: hasFollowingContent,
      ),
      look: prism.PressLook.tint,
      onPressed: onPressed,
      child: prism.ListRow(
        minHeight: riverRowHeight,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        title: Text(
          label,
          style: theme.textTheme.bodyLarge?.copyWith(color: colors.onSurface),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [
            if (value != null && valueAccent != null)
              riverColorDot(valueAccent!),
            if (text != null)
              Flexible(
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: riverListSubtitle(context).copyWith(
                    color: value == null
                        ? colors.onSurfaceVariant
                        : colors.onSurface,
                  ),
                ),
              ),
            if (onPressed != null)
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: colors.onSurfaceVariant,
              ),
          ],
        ),
      ),
    );
  }
}

/// One choice of a [RiverFormPicker].
class RiverFormChoice {
  const RiverFormChoice(
    this.label,
    this.selected,
    this.onPick, {
    this.accent,
    this.icon,
  });
  final String label;
  final bool selected;
  final VoidCallback onPick;
  final Color? accent;
  final IconData? icon;
}

/// A row that unfolds its choices in place, keeping the label visible.
class RiverFormPicker extends StatefulWidget {
  const RiverFormPicker({
    super.key,
    required this.label,
    this.value,
    this.valueAccent,
    this.hint,
    required this.choices,
    this.enabled = true,
  });

  final String label;
  final String? value, hint;
  final Color? valueAccent;
  final List<RiverFormChoice> choices;
  final bool enabled;

  @override
  State<RiverFormPicker> createState() => _RiverFormPickerState();
}

class _RiverFormPickerState extends State<RiverFormPicker> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    final choices = _open
        ? Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final choice in widget.choices)
                  _choiceChip(
                    context,
                    label: choice.label,
                    selected: choice.selected,
                    accent: choice.accent,
                    icon: choice.icon,
                    onPressed: () {
                      choice.onPick();
                      setState(() => _open = false);
                    },
                  ),
              ],
            ),
          )
        : const SizedBox(width: double.infinity);
    return Semantics(
      expanded: _open,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          RiverFormRow(
            label: widget.label,
            value: widget.value,
            valueAccent: widget.valueAccent,
            hint: widget.hint,
            hasFollowingContent: _open,
            onPressed: widget.enabled
                ? () => setState(() => _open = !_open)
                : null,
          ),
          if (reduce)
            choices
          else
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: choices,
            ),
        ],
      ),
    );
  }
}

/// A label with the field's text right-aligned, keeping the row rhythm.
class RiverFormField extends StatelessWidget {
  const RiverFormField({
    super.key,
    required this.label,
    required this.controller,
    this.hint,
    this.validator,
    this.enabled = true,
    this.autofocus = false,
    this.keyboardType,
    this.textInputAction,
    this.onChanged,
    this.onSubmitted,
  });

  final String label;
  final TextEditingController controller;
  final String? hint;
  final FormFieldValidator<String>? validator;
  final bool enabled, autofocus;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final style = theme.textTheme.bodyLarge?.copyWith(color: colors.onSurface);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(label, style: style),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: TextFormField(
              controller: controller,
              enabled: enabled,
              autofocus: autofocus,
              keyboardType: keyboardType,
              textInputAction: textInputAction,
              validator: validator,
              onChanged: onChanged,
              onFieldSubmitted: onSubmitted,
              textAlign: TextAlign.end,
              style: style,
              decoration: InputDecoration(
                hintText: hint,
                hintStyle: style?.copyWith(color: colors.onSurfaceVariant),
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                errorStyle: TextStyle(color: colors.error),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String _saveMessage(BuildContext context, Object error) {
  final app = AppLocalizations.of(context);
  return error is RiverInputError
      ? app.riverError(error)
      : app.saveFailedKept;
}

Future<void> _confirmDelete(
  BuildContext context, {
  required String title,
  required String message,
  required VoidCallback onDelete,
}) {
  final app = AppLocalizations.of(context);
  return prism.showFloatingDialog<void>(
    context: context,
    child: Builder(
      builder: (context) => prism.AlertDialog(
        title: title,
        destructive: true,
        actions: [
          prism.TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(app.cancel),
          ),
          prism.TextButton(
            onPressed: () {
              Navigator.pop(context);
              onDelete();
            },
            child: Text(app.delete),
          ),
        ],
        child: Text(message),
      ),
    ),
  );
}

class CategoryManager extends StatefulWidget {
  const CategoryManager({super.key, required this.store});
  final RiverStore store;

  @override
  State<CategoryManager> createState() => _CategoryManagerState();
}

class _CategoryManagerState extends State<CategoryManager> {
  final _openIds = <String>{};
  final _groupKeys = <String, GlobalKey>{};

  RiverStore get store => widget.store;

  /// Brings a group whose header is above the viewport or below it back into
  /// view; a header already in view stays put, so a group in the middle folds
  /// where it is instead of jumping to the top first.
  void _toggle(ActivityCategory category) {
    _revealHeader(_groupKeys[category.id]?.currentContext);
    setState(() {
      if (!_openIds.remove(category.id)) _openIds.add(category.id);
    });
  }

  void _revealHeader(BuildContext? target) {
    final render = target?.findRenderObject();
    if (target == null || render == null) return;
    final scrollable = Scrollable.maybeOf(target);
    final viewport = RenderAbstractViewport.maybeOf(render);
    final position = scrollable?.position;
    if (viewport == null ||
        position == null ||
        !position.hasContentDimensions) {
      return;
    }
    final headerHeight = (target.widget as UnfoldGroupSliver).headerHeight;
    final top = viewport.getOffsetToReveal(render, 0).offset;
    final bottom = top + headerHeight;
    final viewTop = position.pixels;
    final viewBottom = viewTop + position.viewportDimension;
    if (top >= viewTop && bottom <= viewBottom) return;
    final next = top < viewTop ? top : bottom - position.viewportDimension + 24;
    position.jumpTo(
      next.clamp(position.minScrollExtent, position.maxScrollExtent),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = AppLocalizations.of(context);
    return RiverPage(
      title: app.categories,
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 16),
          child: riverRoundButton(
            context,
            label: app.addCategory,
            icon: Icons.add_rounded,
            onPressed: () =>
                showRiverForm(context, _CategoryForm(store: store)),
          ),
        ),
      ],
    child: ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final categories = store.categories;
        final subs = {
          for (final c in categories)
            c.id: store.subcategories
                .where((item) => item.categoryId == c.id)
                .toList(),
        };
        final gutter = riverPageGutter(context);
        final scaler = MediaQuery.textScalerOf(context);
        double lineHeight(prism.AppTextStyle style) =>
            (scaler.scale(style.size) * style.leading / style.size)
                .ceilToDouble();
        final titleHeight = lineHeight(prism.AppTextStyle.body);
        final subtitleHeight = lineHeight(prism.AppTextStyle.subheadline);
        final headerHeight = math.max(
          68.0,
          20 + titleHeight + 2 + subtitleHeight,
        );
        final itemHeight = math.max(72.0, 28 + 2 * titleHeight);
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: CustomScrollView(
              slivers: [
                // Pinned so an expanded group's header settles under the page
                // title instead of sliding behind it.
                PinnedHeaderSliver(
                  child: SizedBox(height: riverPageTopInset(context)),
                ),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(gutter, 0, gutter, 24),
                  sliver: SliverMainAxisGroup(
                    slivers: [
                      for (final category in categories)
                        UnfoldGroupSliver(
                          key: _groupKeys.putIfAbsent(
                            category.id,
                            GlobalKey.new,
                          ),
                          expanded: _openIds.contains(category.id),
                          onToggle: () => _toggle(category),
                          headerHeight: headerHeight,
                          itemExtent: itemHeight,
                          itemCount: subs[category.id]!.length + 1,
                          columns: 2,
                          headerBuilder: (context, header) => _CategoryHeader(
                            category: category,
                            count: subs[category.id]!.length,
                          ),
                          trailingBuilder: (context, header) =>
                              _CategoryTrailing(
                                unfold: header.unfold,
                                onToggle: () => _toggle(category),
                                onEdit: () => _editCategory(context, category),
                              ),
                          itemBuilder: (context, index) {
                            final items = subs[category.id]!;
                            if (index == items.length) {
                              return _ActionTile(
                                icon: Icons.add_rounded,
                                label: app.addSubcategory,
                                onPressed: () =>
                                    _addSubcategory(context, category),
                              );
                            }
                            final item = items[index];
                            return _SubcategoryTile(
                              title: app.subcategory(item),
                              onPressed: () =>
                                  _editSubcategory(context, category, item),
                            );
                          },
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
  }

  Future<void> _addSubcategory(
    BuildContext context,
    ActivityCategory category,
  ) => showRiverForm(
    context,
    _SubcategoryForm(store: store, category: category),
  );

  Future<void> _editCategory(BuildContext context, ActivityCategory category) =>
      showRiverForm(context, _CategoryForm(store: store, category: category));

  Future<void> _editSubcategory(
    BuildContext context,
    ActivityCategory category,
    ActivitySubcategory subcategory,
  ) => showRiverForm(
    context,
    _SubcategoryForm(
      store: store,
      category: category,
      subcategory: subcategory,
    ),
  );
}

/// A category's summary row, as the proxy page's group cards are laid out.
class _CategoryHeader extends StatelessWidget {
  const _CategoryHeader({required this.category, required this.count});

  final ActivityCategory category;
  final int count;

  @override
  Widget build(BuildContext context) {
    final app = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(
        spacing: 12,
        children: [
          categoryMark(context, category),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(
                  app.category(category),
                  style: riverListTitle(context)
                      .copyWith(fontWeight: FontWeight.w600),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  count == 0
                      ? app.noSubcategories
                      : app.subcategoryCount(count),
                  style: riverListSubtitle(context),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The group's own controls: unfold, and edit the category the header names.
class _CategoryTrailing extends StatelessWidget {
  const _CategoryTrailing({
    required this.unfold,
    required this.onToggle,
    required this.onEdit,
  });

  final Animation<double> unfold;
  final VoidCallback onToggle;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final app = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(right: 12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          _RoundButton(
            label: app.expand,
            decorative: true,
            onPressed: onToggle,
            child: RotationTransition(
              turns: unfold.drive(UnfoldMotion.playTurns),
              child: Icon(
                Icons.play_arrow_rounded,
                size: 26,
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
          _RoundButton(
            label: app.editCategory,
            onPressed: onEdit,
            child: Icon(
              Icons.edit_rounded,
              size: 24,
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// A round control that answers with the same spring as the page's round
/// buttons. A [decorative] one leaves the tap's semantics and focus to the
/// row that already carries them.
class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.label,
    required this.onPressed,
    required this.child,
    this.decorative = false,
  });

  final String label;
  final VoidCallback onPressed;
  final Widget child;
  final bool decorative;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final button = prism.ElasticPress(
      enabled: !MediaQuery.disableAnimationsOf(context),
      child: prism.PressSurface(
        fill: colors.surfaceContainerHighest,
        shape: prism.AppShape.all(prism.AppCorner.full),
        look: prism.PressLook.tint,
        minimum: const BoxConstraints.tightFor(width: 40, height: 40),
        onPressed: onPressed,
        child: child,
      ),
    );
    if (decorative) {
      return ExcludeFocus(child: ExcludeSemantics(child: button));
    }
    return Tooltip(
      message: label,
      child: Semantics(button: true, label: label, child: button),
    );
  }
}

class _SubcategoryTile extends StatelessWidget {
  const _SubcategoryTile({required this.title, required this.onPressed});
  final String title;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return prism.PressSurface(
      fill: colors.surfaceContainerHighest,
      shape: prism.AppShape.lg,
      look: prism.PressLook.tint,
      onPressed: onPressed,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          spacing: 8,
          children: [
            Expanded(
              child: Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: riverListTitle(context)
                    .copyWith(fontWeight: FontWeight.w500),
              ),
            ),
            ExcludeSemantics(
              child: Icon(
                Icons.edit_rounded,
                size: 20,
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.label,
    required this.onPressed,
  });
  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return prism.PressSurface(
      fill: colors.surfaceContainerHighest,
      foreground: colors.onSurfaceVariant,
      shape: prism.AppShape.lg,
      look: prism.PressLook.tint,
      onPressed: onPressed,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          spacing: 8,
          children: [
            Icon(icon, size: 20),
            Flexible(
              child: Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: riverListTitle(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SubcategoryForm extends StatefulWidget {
  const _SubcategoryForm({
    required this.store,
    required this.category,
    this.subcategory,
  });
  final RiverStore store;
  final ActivityCategory category;
  final ActivitySubcategory? subcategory;

  @override
  State<_SubcategoryForm> createState() => _SubcategoryFormState();
}

class _SubcategoryFormState extends State<_SubcategoryForm> {
  final _name = TextEditingController();
  bool _busy = false;
  String? _error;
  late String _originalName;
  bool _prefilled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_prefilled) return;
    _prefilled = true;
    final subcategory = widget.subcategory;
    _originalName = subcategory == null
        ? ''
        : AppLocalizations.of(context).subcategory(subcategory);
    _name.text = _originalName;
  }

  Future<void> _save() async {
    if (_busy || _name.text.trim().isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final subcategory = widget.subcategory;
      final name =
          subcategory != null && _name.text.trim() == _originalName
          ? subcategory.title
          : _name.text;
      if (subcategory == null) {
        await widget.store.addSubcategory(widget.category.id, name);
      } else {
        await widget.store.updateSubcategory(subcategory.id, name);
      }
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = _saveMessage(context, error);
        });
      }
    }
  }

  Future<void> _delete() async {
    final subcategory = widget.subcategory;
    if (subcategory == null || _busy) return;
    final app = AppLocalizations.of(context);
    await _confirmDelete(
      context,
      title: app.deleteSubcategoryTitle(app.subcategory(subcategory)),
      message: app.deleteSubcategoryMessage,
      onDelete: () => _deleteNow(subcategory),
    );
  }

  Future<void> _deleteNow(ActivitySubcategory subcategory) async {
    if (!mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.store.deleteSubcategory(subcategory.id);
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = _saveMessage(context, error);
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
  Widget build(BuildContext context) {
    final app = AppLocalizations.of(context);
    return RiverFormBody(
      title: widget.subcategory == null
          ? app.addSubcategory
          : app.editSubcategory,
      busy: _busy,
      dirty: _name.text.trim() != _originalName,
      error: _error,
      onClose: () => Navigator.pop(context),
      actionLabel: widget.subcategory == null ? app.add : app.save,
      onAction: _busy || _name.text.trim().isEmpty ? null : _save,
      children: [
        Text(
          widget.subcategory == null
              ? app.addToCategory(app.category(widget.category))
              : app.inCategory(app.category(widget.category)),
          style: riverMuted(context),
        ),
        RiverFormGroup(
          children: [
            RiverFormField(
              label: app.name,
              hint: app.requiredField,
              controller: _name,
              enabled: !_busy,
              textInputAction: TextInputAction.done,
              onChanged: (_) => setState(() => _error = null),
              onSubmitted: (_) => _save(),
            ),
          ],
        ),
        if (widget.subcategory != null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: prism.TextButton(
              style: prism.ButtonStyle.from(
                foregroundColor: Theme.of(context).colorScheme.error,
              ),
              onPressed: _busy ? null : _delete,
              child: Text(app.deleteSubcategory),
            ),
          ),
      ],
    );
  }
}

class _CategoryForm extends StatefulWidget {
  const _CategoryForm({required this.store, this.category});
  final RiverStore store;
  final ActivityCategory? category;

  @override
  State<_CategoryForm> createState() => _CategoryFormState();
}

class _CategoryFormState extends State<_CategoryForm> {
  final _name = TextEditingController();
  late String _symbol;
  late RiverColor _color;
  bool _busy = false;
  String? _error;
  late String _originalName;
  bool _prefilled = false;
  static const _symbols = [
    'circle.grid.2x2.fill',
    'briefcase',
    'laptopcomputer',
    'book',
    'book.closed',
    'heart',
    'leaf',
    'paintbrush',
    'figure.run',
    'figure.walk',
    'music.note',
    'moon.zzz',
    'gamecontroller',
    'person.2',
    'fork.knife',
    'tram.fill',
    'house',
  ];

  @override
  void initState() {
    super.initState();
    final category = widget.category;
    _symbol = category?.symbol ?? _symbols.first;
    _color = category?.color ?? RiverColor.mint;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_prefilled) return;
    _prefilled = true;
    final category = widget.category;
    _originalName = category == null
        ? ''
        : AppLocalizations.of(context).category(category);
    _name.text = _originalName;
  }

  Future<void> _save() async {
    if (_busy || _name.text.trim().isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final category = widget.category;
      final name = category != null && _name.text.trim() == _originalName
          ? category.title
          : _name.text;
      if (category == null) {
        await widget.store.addCategory(name, _symbol, _color);
      } else {
        await widget.store.updateCategory(
          category.id,
          name: name,
          symbol: _symbol,
          color: _color,
        );
      }
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = _saveMessage(context, error);
        });
      }
    }
  }

  Future<void> _delete() async {
    final category = widget.category;
    if (category == null || _busy) return;
    final app = AppLocalizations.of(context);
    await _confirmDelete(
      context,
      title: app.deleteCategoryTitle(app.category(category)),
      message: app.deleteCategoryMessage,
      onDelete: () => _deleteNow(category),
    );
  }

  Future<void> _deleteNow(ActivityCategory category) async {
    if (!mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.store.deleteCategory(category.id);
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = _saveMessage(context, error);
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
  Widget build(BuildContext context) {
    final app = AppLocalizations.of(context);
    return RiverFormBody(
      title: widget.category == null ? app.addCategory : app.editCategory,
      busy: _busy,
      dirty:
          _name.text.trim() != _originalName ||
          _symbol != (widget.category?.symbol ?? _symbols.first) ||
          _color != (widget.category?.color ?? RiverColor.mint),
      error: _error,
      onClose: () => Navigator.pop(context),
      actionLabel: app.save,
      onAction: _busy || _name.text.trim().isEmpty ? null : _save,
      children: [
        RiverFormGroup(
          children: [
            RiverFormField(
              label: app.categoryName,
              hint: app.requiredField,
              controller: _name,
              enabled: !_busy,
              textInputAction: TextInputAction.done,
              onChanged: (_) => setState(() => _error = null),
              onSubmitted: (_) => _save(),
            ),
            RiverFormPicker(
              label: app.icon,
              value: app.iconLabel(_symbol),
              choices: [
                for (final symbol in _symbols)
                  RiverFormChoice(
                    app.iconLabel(symbol),
                    symbol == _symbol,
                    () => setState(() => _symbol = symbol),
                  ),
              ],
              enabled: !_busy,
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
              enabled: !_busy,
            ),
          ],
        ),
        if (widget.category != null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: prism.TextButton(
              style: prism.ButtonStyle.from(
                foregroundColor: Theme.of(context).colorScheme.error,
              ),
              onPressed: _busy ? null : _delete,
              child: Text(app.deleteCategory),
            ),
          ),
      ],
    );
  }
}
