import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';
import 'package:prism_ui/common_button.dart' as prism;
import 'package:prism_ui/popup.dart' as prism;
import 'package:prism_ui/press_surface.dart' as prism;
import 'package:prism_ui/shape.dart' as prism;

import 'app_localizations.dart';
import 'goals.dart';
import 'river_model.dart';
import 'river_ui.dart';

class InsightsPage extends StatefulWidget {
  const InsightsPage({
    super.key,
    required this.store,
    required this.onEditEntry,
    this.bottom = 120,
  });

  final RiverStore store;
  final ValueChanged<TimeEntry> onEditEntry;
  final double bottom;

  @override
  State<InsightsPage> createState() => _InsightsPageState();
}

class _InsightsPageState extends State<InsightsPage> {
  TimePeriod _period = TimePeriod.day;
  DateTime _anchor = DateTime.now();
  String? _trendCategoryId;
  final _drafts = <String, _NoteDraft>{};

  Future<void> _writeNote(String key, String text) async {
    final draft = _NoteDraft(text);
    setState(() => _drafts[key] = draft);
    try {
      await widget.store.saveNote(key, text);
      if (mounted && identical(_drafts[key], draft)) {
        setState(() => _drafts.remove(key));
      }
    } catch (_) {
      if (mounted && identical(_drafts[key], draft)) {
        setState(() => draft.failed = true);
      }
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.store,
    builder: (context, _) {
      final store = widget.store;
      final l10n = AppLocalizations.of(context);
      final now = DateTime.now();
      final span = _period.span(_anchor);
      final past = span.start.isBefore(_period.span(now).start);
      final denominator = _period.denominator(_anchor);
      final categories = {
        for (final category in store.categories) category.id: category,
      };
      final entries = store.entries
          .where((entry) => span.seconds(entry) > 0)
          .toList();
      final noteKey = _period.key(_anchor);
      final draft = _drafts[noteKey];
      final note = draft?.text ?? store.notes[noteKey] ?? '';
      final gutter = riverPageGutter(context);
      return SingleChildScrollView(
        key: const PageStorageKey('insights'),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.fromLTRB(gutter, 10, gutter, widget.bottom),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final wide =
                    constraints.maxWidth >= 810 &&
                    MediaQuery.textScalerOf(context).scale(16) < 21;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 12,
                  children: [
                    _title(context, l10n.review, large: true),
                    SizedBox(
                      width: wide ? 420 : double.infinity,
                      child: Column(
                        spacing: 4,
                        children: [
                          if (MediaQuery.disableAnimationsOf(context) ||
                              MediaQuery.textScalerOf(context).scale(16) > 21)
                            SegmentedButton<TimePeriod>(
                              segments: [
                                for (final item in TimePeriod.values)
                                  ButtonSegment(
                                    value: item,
                                    label: Text(l10n.periodLabel(item)),
                                  ),
                              ],
                              selected: {_period},
                              showSelectedIcon: false,
                              onSelectionChanged: (values) =>
                                  setState(() => _period = values.single),
                            )
                          else
                            RiverSegmentedControl<TimePeriod>(
                              segments: [
                                for (final item in TimePeriod.values)
                                  (item, l10n.periodLabel(item)),
                              ],
                              value: _period,
                              onChanged: (item) =>
                                  setState(() => _period = item),
                            ),
                          DecoratedBox(
                            decoration: ShapeDecoration(
                              color: Theme.of(context).colorScheme.surface,
                              shape: prism.AppShape.md,
                            ),
                            child: Row(
                              children: [
                                prism.IconButton(
                                  tooltip: l10n.previousPeriod,
                                  icon: const Icon(Icons.chevron_left_rounded),
                                  onPressed: () => setState(
                                    () => _anchor = _period.move(_anchor, -1),
                                  ),
                                ),
                                Expanded(
                                  child: Text(
                                    l10n.periodCaption(_period, _anchor),
                                    textAlign: TextAlign.center,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleSmall,
                                  ),
                                ),
                                prism.IconButton(
                                  tooltip: l10n.nextPeriod,
                                  icon: const Icon(Icons.chevron_right_rounded),
                                  onPressed: past
                                      ? () => setState(() {
                                          final next = _period.move(_anchor, 1);
                                          _anchor = next.isAfter(now)
                                              ? now
                                              : next;
                                        })
                                      : null,
                                ),
                                if (past)
                                  prism.TextButton(
                                    onPressed: () =>
                                        setState(() => _anchor = now),
                                    child: Text(l10n.currentPeriod),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Flex(
                      direction: wide ? Axis.horizontal : Axis.vertical,
                      crossAxisAlignment: wide
                          ? CrossAxisAlignment.start
                          : CrossAxisAlignment.stretch,
                      spacing: wide ? 24 : 12,
                      children: [
                        Flexible(
                          flex: wide ? 52 : 0,
                          child: _distribution(
                            context,
                            span,
                            entries,
                            categories,
                            denominator,
                            now,
                          ),
                        ),
                        Flexible(
                          flex: wide ? 48 : 0,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            spacing: 12,
                            children: [
                              if (_period != TimePeriod.day)
                                RiverCard(
                                  padding: const EdgeInsets.all(16),
                                  child: _trend(
                                    context,
                                    span,
                                    entries,
                                    categories,
                                    now,
                                  ),
                                ),
                              if (store.goals.isNotEmpty)
                                RiverCard(
                                  padding: const EdgeInsets.all(16),
                                  child: RiverExpansion(
                                    label: l10n.moreStats,
                                    child: _goalStats(
                                      context,
                                      span,
                                      entries,
                                      denominator,
                                    ),
                                  ),
                                ),
                              _NoteEditor(
                                key: ValueKey(noteKey),
                                text: note,
                                failed: draft?.failed ?? false,
                                saving: draft != null && !draft.failed,
                                onChanged: (text) => _writeNote(noteKey, text),
                              ),
                            ],
                          ),
                        ),
                      ],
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

  void _showRecords(
    BuildContext context,
    String title,
    TimeSpan span,
    bool Function(TimeEntry) filter,
  ) {
    pushSecondaryPage(
      context,
      _ReflectionRecords(
        store: widget.store,
        title: title,
        span: span,
        filter: filter,
        onEditEntry: widget.onEditEntry,
      ),
    );
  }

  Widget _distribution(
    BuildContext context,
    TimeSpan span,
    List<TimeEntry> entries,
    Map<String, ActivityCategory> categories,
    double denominator,
    DateTime now,
  ) {
    final l10n = AppLocalizations.of(context);
    final amounts = <String?, double>{};
    for (final entry in entries) {
      final id = categories[entry.categoryId]?.id;
      amounts.update(
        id,
        (seconds) => seconds + span.seconds(entry),
        ifAbsent: () => span.seconds(entry),
      );
    }
    final ids = amounts.keys.toList()
      ..sort((a, b) {
        if (a == null) return b == null ? 0 : 1;
        if (b == null) return -1;
        final comparison = amounts[b]!.compareTo(amounts[a]!);
        return comparison == 0 ? a.compareTo(b) : comparison;
      });
    final slices = [
      for (final id in ids) (category: categories[id], seconds: amounts[id]!),
    ];
    final total = span.total(entries);
    final active = widget.store.entries
        .where(
          (entry) =>
              entry.endedAt == null &&
              entry.startedAt.isBefore(span.end) &&
              now.isAfter(span.start),
        )
        .firstOrNull;
    final colors = Theme.of(context).colorScheme;
    void open(_Slice slice) {
      final category = slice.category;
      if (category != null) {
        pushSecondaryPage(
          context,
          _ReflectionRecords(
            store: widget.store,
            title: l10n.category(category),
            span: span,
            filter: (entry) => entry.categoryId == category.id,
            categoryId: category.id,
            denominator: denominator,
            periodName: _period == TimePeriod.day
                ? l10n.wholeDay
                : l10n.period,
            onEditEntry: widget.onEditEntry,
          ),
        );
      } else {
        _showRecords(
          context,
          slice.title(l10n),
          span,
          (entry) => !widget.store.categories.any(
            (value) => value.id == entry.categoryId,
          ),
        );
      }
    }

    return RiverCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          _title(context, l10n.timeDistribution),
          _ReflectionRing(
            slices: slices,
            denominator: denominator,
            total: total,
            periodName: _period == TimePeriod.day
                ? l10n.wholeDay
                : l10n.fullPeriod,
            onTap: open,
          ),
          if (slices.isEmpty)
            Text(
              l10n.noFinishedRecords,
              style: riverMuted(context),
              textAlign: TextAlign.center,
            ),
          if (slices.isNotEmpty)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (index, slice) in slices.indexed) ...[
                  if (index > 0) const Divider(height: 1),
                  _StatLink(
                    title: slice.title(l10n),
                    detail: l10n.detailWithPercent(
                      l10n.duration(slice.seconds),
                      _period == TimePeriod.day ? l10n.wholeDay : l10n.period,
                      _percent(slice.seconds, denominator),
                    ),
                    tint:
                        slice.category?.color._ringTint(context) ??
                        colors.onSurfaceVariant,
                    onTap: () => open(slice),
                  ),
                ],
              ],
            ),
          if (active != null)
            Text(
              l10n.runningAndCounting(
                categories[active.categoryId] == null
                    ? active.title
                    : l10n.category(categories[active.categoryId]!),
              ),
              style: riverMuted(context),
            ),
          if (total > denominator)
            Text(
              l10n.overFullPeriod,
              style: riverMuted(context),
            )
          else if (slices.isNotEmpty)
            Text(l10n.grayNotCounted, style: riverMuted(context)),
        ],
      ),
    );
  }

  Widget _goalStats(
    BuildContext context,
    TimeSpan span,
    List<TimeEntry> entries,
    double denominator,
  ) {
    final l10n = AppLocalizations.of(context);
    final goals = {for (final goal in widget.store.goals) goal.id: goal};
    final amounts = <String?, double>{};
    for (final entry in entries) {
      final id = goals[entry.goalId]?.id;
      amounts.update(
        id,
        (seconds) => seconds + span.seconds(entry),
        ifAbsent: () => span.seconds(entry),
      );
    }
    final periodName = _period == TimePeriod.day
        ? l10n.wholeDay
        : l10n.period;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        _title(context, l10n.goalTime),
        for (final goal in goals.values)
          if (amounts.containsKey(goal.id))
            _investmentLink(
              context,
              title: goal.completedAt == null
                  ? goal.title
                  : l10n.goalCompletedTitle(goal.title),
              tint: goal.color.tint(context),
              seconds: amounts[goal.id]!,
              denominator: denominator,
              periodName: periodName,
              onTap: () => pushSecondaryPage(
                context,
                GoalDetailPage(
                  store: widget.store,
                  goalId: goal.id,
                  span: span,
                  onEditEntry: widget.onEditEntry,
                ),
              ),
            ),
        _investmentLink(
          context,
          title: l10n.noGoal,
          tint: Theme.of(context).colorScheme.onSurfaceVariant,
          seconds: amounts[null] ?? 0,
          denominator: denominator,
          periodName: periodName,
          onTap: () => _showRecords(
            context,
            l10n.noGoal,
            span,
            (entry) => widget.store.goalFor(entry) == null,
          ),
        ),
      ],
    );
  }

  Widget _trend(
    BuildContext context,
    TimeSpan span,
    List<TimeEntry> entries,
    Map<String, ActivityCategory> categories,
    DateTime now,
  ) {
    final categoryId = categories[_trendCategoryId]?.id;
    final filtered = categoryId == null
        ? entries
        : entries.where((entry) => entry.categoryId == categoryId).toList();
    final points = [
      for (final day in span.days.where((day) => !day.start.isAfter(now)))
        (day, day.total(filtered)),
    ];
    final maximum = points.fold<double>(
      3600,
      (limit, point) => math.max(limit, point.$2),
    );
    final colors = Theme.of(context).colorScheme;
    final app = AppLocalizations.of(context);
    final material = MaterialLocalizations.of(context);
    void open(TimeSpan day) => _showRecords(
      context,
      app.shortDate(day.start),
      day,
      (entry) => categoryId == null || entry.categoryId == categoryId,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _title(context, app.dailyTrend),
            riverPopupButton(
              context,
              label: categories[categoryId] == null
                  ? app.allCategories
                  : app.category(categories[categoryId]!),
              items: [
                prism.PopupMenuItem(
                  label: app.allCategories,
                  checked: categoryId == null,
                  onPressed: () => setState(() => _trendCategoryId = null),
                ),
                for (final category in categories.values)
                  prism.PopupMenuItem(
                    label: app.category(category),
                    checked: categoryId == category.id,
                    onPressed: () =>
                        setState(() => _trendCategoryId = category.id),
                  ),
              ],
            ),
          ],
        ),
        if (points.every((point) => point.$2 == 0))
          Text(app.noMatchingRecords, style: riverMuted(context))
        else ...[
          Text(
            app.maxLabel(app.duration(maximum)),
            style: riverMuted(context),
          ),
          SingleChildScrollView(
            key: PageStorageKey(('reflection-trend', _period.key(_anchor))),
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final (day, seconds) in points)
                  Tooltip(
                    message:
                        '${app.shortDate(day.start)} · ${app.duration(seconds)}',
                    excludeFromSemantics: true,
                    child: Semantics(
                      button: true,
                      label:
                          '${app.shortDate(day.start)}，${app.duration(seconds)}',
                      onTap: () => open(day),
                      excludeSemantics: true,
                      child: SizedBox(
                        width: 48,
                        child: prism.PressSurface(
                          fill: Colors.transparent,
                          shape: prism.AppShape.sm,
                          onPressed: () => open(day),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Column(
                              spacing: 6,
                              children: [
                                SizedBox(
                                  height: 82,
                                  child: Align(
                                    alignment: Alignment.bottomCenter,
                                    child: Container(
                                      width: 22,
                                      height: seconds == 0
                                          ? 1
                                          : math.max(1, 82 * seconds / maximum),
                                      decoration: BoxDecoration(
                                        color: seconds == 0
                                            ? colors.outlineVariant
                                            : colors.primary,
                                        borderRadius:
                                            const BorderRadius.vertical(
                                              top: Radius.circular(4),
                                            ),
                                      ),
                                    ),
                                  ),
                                ),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    material.formatDecimal(day.start.day),
                                    style: riverMuted(context),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
        RiverExpansion(
          label: app.dailyDetails,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (day, seconds) in points)
                _StatLink(
                  title: app.shortDate(day.start),
                  detail: app.duration(seconds),
                  onTap: () => open(day),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _NoteDraft {
  _NoteDraft(this.text);
  final String text;
  bool failed = false;
}

class _NoteEditor extends StatefulWidget {
  const _NoteEditor({
    super.key,
    required this.text,
    required this.failed,
    required this.saving,
    required this.onChanged,
  });

  final String text;
  final bool failed, saving;
  final ValueChanged<String> onChanged;

  @override
  State<_NoteEditor> createState() => _NoteEditorState();
}

class _NoteEditorState extends State<_NoteEditor> with WidgetsBindingObserver {
  final _focus = FocusNode();
  bool _ensureScheduled = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _focus.addListener(_onFocusChanged);
  }

  @override
  void dispose() {
    _focus.removeListener(_onFocusChanged);
    WidgetsBinding.instance.removeObserver(this);
    _focus.dispose();
    super.dispose();
  }

  @override
  void didChangeMetrics() => _scheduleEnsureVisible();

  void _onFocusChanged() {
    if (_focus.hasFocus) _scheduleEnsureVisible();
  }

  void _scheduleEnsureVisible() {
    if (!_focus.hasFocus || _ensureScheduled) return;
    _ensureScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _ensureScheduled = false;
      if (!mounted || !_focus.hasFocus) return;
      final box = context.findRenderObject() as RenderBox?;
      final scrollable = Scrollable.maybeOf(context);
      if (box == null || scrollable == null || !box.hasSize) return;
      // Keep the whole card clear of the keyboard when it fits in the viewport.
      if (box.size.height <= scrollable.position.viewportDimension) {
        Scrollable.ensureVisible(
          context,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = AppLocalizations.of(context);
    return RiverCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          ListenableBuilder(
            listenable: _focus,
            builder: (context, _) => Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _title(context, app.notes),
                if (_focus.hasFocus)
                  prism.TextButton(
                    onPressed: _focus.unfocus,
                    child: Text(app.done),
                  )
                else if (widget.text.isNotEmpty &&
                    !widget.failed &&
                    !widget.saving)
                  Text(app.saved, style: riverMuted(context)),
              ],
            ),
          ),
          Semantics(
            label: app.noteLabel,
            child: TextFormField(
              key: const ValueKey('reflection-note'),
              initialValue: widget.text,
              focusNode: _focus,
              keyboardType: TextInputType.multiline,
              minLines: 4,
              maxLines: 12,
              decoration: InputDecoration(
                hintText: app.noteHint,
                enabledBorder: const OutlineInputBorder(
                  borderRadius: prism.AppRadius.md,
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: prism.AppRadius.md,
                  borderSide: BorderSide(
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ),
              onChanged: widget.onChanged,
            ),
          ),
          if (widget.failed)
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                Semantics(
                  liveRegion: true,
                  child: Text(
                    app.notSavedRetry,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
                prism.TextButton(
                  onPressed: () => widget.onChanged(widget.text),
                  child: Text(app.retry),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

typedef _Slice = ({ActivityCategory? category, double seconds});

extension on _Slice {
  String title(AppLocalizations l10n) =>
      category == null ? l10n.otherRecord : l10n.category(category!);
}

class _ReflectionRing extends StatefulWidget {
  const _ReflectionRing({
    required this.slices,
    required this.denominator,
    required this.total,
    required this.periodName,
    required this.onTap,
  });

  final List<_Slice> slices;
  final double denominator, total;
  final String periodName;
  final ValueChanged<_Slice> onTap;

  @override
  State<_ReflectionRing> createState() => _ReflectionRingState();
}

class _ReflectionRingState extends State<_ReflectionRing> {
  _Slice? _hovered;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final app = AppLocalizations.of(context);
      final size = math.min(constraints.maxWidth, 232.0);
      final separateReadout =
          size < 200 || MediaQuery.textScalerOf(context).scale(16) > 21;
      final colors = Theme.of(context).colorScheme;
      final fractions = [
        for (final slice in widget.slices) slice.seconds / widget.denominator,
      ];
      final index = _hovered == null
          ? -1
          : widget.slices.indexWhere(
              (slice) => slice.category?.id == _hovered!.category?.id,
            );
      final selected = index < 0 ? null : widget.slices[index];
      final categoryColors = [
        for (final slice in widget.slices) slice.category?.color,
      ];
      final showCategoryColors = _canShareRing(categoryColors);
      _Slice? hit(Offset position) {
        final offset = position - Offset(size / 2, size / 2);
        if ((offset.distance - (size / 2 - 8)).abs() > 24) return null;
        final fraction =
            ((math.atan2(offset.dy, offset.dx) / (2 * math.pi) + 1.25) % 1);
        var end = 0.0;
        for (var i = 0; i < fractions.length; i++) {
          end += fractions[i];
          if (fraction < end) return widget.slices[i];
        }
        return null;
      }

      final seconds = selected?.seconds ?? widget.total;
      final readout = Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 4,
        children: [
          SizedBox(
            width: separateReadout ? double.infinity : size - 60,
            child: Text(
              selected == null ? app.recorded : selected.title(app),
              style: riverMuted(context),
              textAlign: TextAlign.center,
              maxLines: separateReadout ? null : 2,
              overflow: separateReadout ? null : TextOverflow.ellipsis,
            ),
          ),
          Text(
            app.duration(seconds),
            style: riverReadout(context, 32),
            textAlign: TextAlign.center,
          ),
          Text(
            app.percentOfPeriod(
              _percent(seconds, widget.denominator),
              widget.periodName,
            ),
            style: riverMuted(context)
                ?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
            textAlign: TextAlign.center,
          ),
        ],
      );
      final chart = Center(
        child: MouseRegion(
          onHover: (event) {
            final slice = hit(event.localPosition);
            if (_hovered != slice) setState(() => _hovered = slice);
          },
          onExit: (_) => setState(() => _hovered = null),
          cursor: index < 0 ? MouseCursor.defer : SystemMouseCursors.click,
          child: GestureDetector(
            excludeFromSemantics: true,
            onTapUp: (details) {
              final slice = hit(details.localPosition);
              if (slice != null) widget.onTap(slice);
            },
            child: CustomPaint(
              key: const ValueKey('reflection-ring'),
              painter: _RingPainter(
                fractions,
                colors.surfaceContainerHighest,
                [
                  for (final color in categoryColors)
                    if (showCategoryColors)
                      color?._ringTint(context) ?? colors.onSurfaceVariant
                    else
                      RiverColor.mint._ringTint(context),
                ],
                index,
                selected?.category?.color._ringTint(context) ??
                    colors.onSurfaceVariant,
              ),
              child: SizedBox.square(
                dimension: size,
                child: separateReadout
                    ? null
                    : Center(
                        child: Padding(
                          padding: const EdgeInsets.all(30),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: readout,
                          ),
                        ),
                      ),
              ),
            ),
          ),
        ),
      );
      return separateReadout
          ? Column(spacing: 12, children: [readout, chart])
          : chart;
    },
  );
}

class _RingPainter extends CustomPainter {
  const _RingPainter(
    this.fractions,
    this.track,
    this.mark,
    this.selected,
    this.highlight,
  );

  final List<double> fractions;
  final List<Color> mark;
  final Color track, highlight;
  final int selected;

  @override
  void paint(Canvas canvas, Size size) {
    const circle = 2 * math.pi;
    final radius = size.shortestSide / 2 - 8;
    if (radius <= 0) return;
    final center = size.center(Offset.zero);
    final bounds = Rect.fromCircle(center: center, radius: radius);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 16
      ..color = track;
    canvas.drawCircle(center, radius, paint);
    var start = 0.0;
    for (var i = 0; i < fractions.length && start < circle; i++) {
      final sweep = math.min(circle - start, circle * fractions[i]);
      final gap = fractions.length == 1 ? 0.0 : math.min(1 / radius, sweep / 4);
      paint.color = i == selected
          ? highlight
          : selected == -1
          ? mark[i]
          : Color.lerp(track, mark[i], .35)!;
      canvas.drawArc(
        bounds,
        start - math.pi / 2 + gap,
        sweep - 2 * gap,
        false,
        paint,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      selected != oldDelegate.selected ||
      track != oldDelegate.track ||
      highlight != oldDelegate.highlight ||
      !listEquals(mark, oldDelegate.mark) ||
      !listEquals(fractions, oldDelegate.fractions);
}

// Contrast-checked chart ring inks, in RiverColor order.
extension on RiverColor {
  Color _ringTint(BuildContext context) => riverTone(
    context,
    const [
      0x276A9D,
      0x9569D5,
      0xBC793A,
      0x209D83,
      0xA44E72,
      0x506E29,
      0x4A5190,
      0xBB5957,
      0xB88A27,
      0x249EAF,
    ][index],
    const [
      0x3898E0,
      0x8E64CA,
      0xB07137,
      0x1D8B74,
      0xDB6898,
      0x7EAF42,
      0x6771C7,
      0xBB5957,
      0x987120,
      0x26A6B8,
    ][index],
  );
}

bool _canShareRing(List<RiverColor?> colors) {
  // Users can reuse colors; unvalidated pairs fall back to one ink and a labeled legend.
  const compatible = [
    0x1BE,
    0x3BD,
    0x27B,
    0x1F7,
    0x36F,
    0x3DF,
    0x3BC,
    0x26B,
    0x27B,
    0x1F6,
  ];
  if (colors.length > 6) return false;
  var seen = 0;
  for (final color in colors.whereType<RiverColor>()) {
    if (seen & ~compatible[color.index] != 0) return false;
    seen |= 1 << color.index;
  }
  return true;
}

class _ReflectionRecords extends StatelessWidget {
  const _ReflectionRecords({
    required this.store,
    required this.title,
    required this.span,
    required this.filter,
    required this.onEditEntry,
    this.categoryId,
    this.denominator,
    this.periodName,
  });

  final RiverStore store;
  final String title;
  final TimeSpan span;
  final bool Function(TimeEntry) filter;
  final ValueChanged<TimeEntry> onEditEntry;
  final String? categoryId, periodName;
  final double? denominator;

  @override
  Widget build(BuildContext context) => RiverPage(
    title: title,
    child: ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final app = AppLocalizations.of(context);
        final entries =
            store.entries
                .where((entry) => span.seconds(entry) > 0 && filter(entry))
                .toList()
              ..sort((a, b) => b.startedAt.compareTo(a.startedAt));
        final total = span.total(entries);
        final category = store.categories
            .where((item) => item.id == categoryId)
            .firstOrNull;
        final subcategories = store.subcategories.where(
          (item) => item.categoryId == categoryId,
        );
        final subcategoryIds = subcategories.map((item) => item.id).toSet();
        Widget subcategory(String name, bool Function(TimeEntry) predicate) =>
            _investmentLink(
              context,
              title: name,
              tint: category!.color.tint(context),
              seconds: span.total(entries.where(predicate)),
              denominator: denominator!,
              periodName: periodName!,
              onTap: () => pushSecondaryPage(
                context,
                _ReflectionRecords(
                  store: store,
                  title: name,
                  span: span,
                  filter: (entry) => filter(entry) && predicate(entry),
                  onEditEntry: onEditEntry,
                ),
              ),
            );
        bool undivided(TimeEntry entry) =>
            !subcategoryIds.contains(entry.subcategoryId);
        final gutter = riverPageGutter(context);
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: CustomScrollView(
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
                      spacing: 12,
                      children: [
                        RiverCard(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: 4,
                            children: [
                              Text(app.recorded, style: riverMuted(context)),
                              Text(
                                app.duration(total),
                                style: riverReadout(context, 32),
                              ),
                              if (denominator != null)
                                Text(
                                  app.percentOfPeriod(
                                    _percent(total, denominator!),
                                    periodName!,
                                  ),
                                  style: riverMuted(context),
                                ),
                              if (entries.isEmpty)
                                Text(
                                  app.noMatchingRecords,
                                  style: riverMuted(context),
                                ),
                            ],
                          ),
                        ),
                        if (category != null) ...[
                          if (subcategories.isNotEmpty ||
                              entries.any(undivided))
                            RiverCard(
                              padding: const EdgeInsets.all(8),
                              child: Column(
                                children: [
                                  for (final (index, item)
                                      in subcategories.indexed) ...[
                                    if (index != 0)
                                      const Divider(height: 1, indent: 24),
                                    subcategory(
                                      app.subcategory(item),
                                      (entry) => entry.subcategoryId == item.id,
                                    ),
                                  ],
                                  if (entries.any(undivided)) ...[
                                    if (subcategories.isNotEmpty)
                                      const Divider(height: 1, indent: 24),
                                    subcategory(app.noSubcategory, undivided),
                                  ],
                                ],
                              ),
                            ),
                          _title(context, app.recordDetails),
                        ],
                      ],
                    ),
                  ),
                ),
                if (entries.isNotEmpty)
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(gutter, 0, gutter, 24),
                    sliver: riverRecordSliver(
                      context,
                      store: store,
                      entries: entries,
                      span: span,
                      onEdit: onEditEntry,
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

Widget _investmentLink(
  BuildContext context, {
  required String title,
  required Color tint,
  required double seconds,
  required double denominator,
  required String periodName,
  required VoidCallback onTap,
}) {
  final app = AppLocalizations.of(context);
  return _StatLink(
    title: title,
    tint: tint,
    onTap: onTap,
    detail: app.detailWithPercent(
      app.duration(seconds),
      periodName,
      _percent(seconds, denominator),
    ),
    progress: (seconds / denominator).clamp(0.0, 1.0),
  );
}

class _StatLink extends StatelessWidget {
  const _StatLink({
    required this.title,
    required this.detail,
    required this.onTap,
    this.tint,
    this.progress,
  });

  final String title, detail;
  final Color? tint;
  final double? progress;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final ink = tint ?? colors.primary;
    return prism.PressSurface(
      onPressed: onTap,
      fill: Colors.transparent,
      shape: prism.AppShape.md,
      minimum: const BoxConstraints(minHeight: 48),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        child: Row(
          children: [
            if (tint != null) ...[
              Icon(Icons.circle, size: 9, color: ink),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 4,
                children: [
                  Text(title, style: riverListTitle(context)),
                  Text(detail, style: riverListSubtitle(context)),
                  if (progress != null)
                    ExcludeSemantics(
                      child: LinearProgressIndicator(
                        value: progress,
                        color: ink,
                        backgroundColor: ink.withValues(alpha: .14),
                        minHeight: 5,
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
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

String _percent(double value, double denominator) =>
    '${(value / denominator * 100).toStringAsFixed(1)}%';
Widget _title(BuildContext context, String text, {bool large = false}) =>
    Semantics(
      header: true,
      child: Text(text, style: riverHeading(context, page: large)),
    );
