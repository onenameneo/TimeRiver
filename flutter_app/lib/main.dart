import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:path_provider/path_provider.dart';
import 'package:prism_ui/color.dart' as prism show ColorStyle;
import 'package:prism_ui/fade_through.dart' as prism show FadeThroughTransition;
import 'package:prism_ui/icons/icons.dart' as glyph;
import 'package:prism_ui/liquid_glass.dart' as prism;
import 'package:prism_ui/navigation_dock.dart' as prism;
import 'package:prism_ui/popup.dart' as prism;
import 'package:prism_ui/press_surface.dart' as prism;
import 'package:prism_ui/theme_data.dart' as prism;
import 'package:prism_ui/view_scope.dart' as prism;

import 'goals.dart';
import 'insights.dart';
import 'record_forms.dart';
import 'river_model.dart';
import 'river_scene.dart';
import 'river_ui.dart';

void main() => runApp(const TimeRiverApp());

/// The dock's timer strip (60) plus its gap, kept clear at the foot of a page.
const _stripRoom = 96.0;

/// Three 86pt items and the pill's padding, as prism_ui 0.1.3 sizes the dock,
/// so the strip stacks flush with the tab pill instead of overhanging it.
const _dockWidth = 3 * 86.0 + 16.0;

class TimeRiverApp extends StatefulWidget {
  const TimeRiverApp({super.key, this.store});
  final RiverStore? store;

  @override
  State<TimeRiverApp> createState() => _TimeRiverAppState();
}

class _TimeRiverAppState extends State<TimeRiverApp> {
  late Future<RiverStore> _loaded = _open();
  RiverStore? _owned;
  // Refracting the tall record panel costs more than a 120 Hz frame while the
  // page moves; the solid surface returns when it stops.
  final _pausedGlass = ValueNotifier(false);

  Future<RiverStore> _open() async {
    if (widget.store != null) return widget.store!;
    final dir = await getApplicationSupportDirectory();
    await dir.create(recursive: true);
    final loaded = await RiverStore.open(File('${dir.path}/river-v1.json'));
    if (!mounted) {
      loaded.dispose();
    } else {
      _owned = loaded;
    }
    return loaded;
  }

  @override
  void dispose() {
    _owned?.dispose();
    _pausedGlass.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<RiverStore>(
    future: _loaded,
    builder: (context, snapshot) {
      final store = snapshot.data;
      if (store == null) {
        return MaterialApp(
          theme: riverTheme(Brightness.light),
          darkTheme: riverTheme(Brightness.dark),
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            body: SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: snapshot.hasError
                      ? Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text('无法读取记录。原有数据未修改。'),
                            TextButton(
                              onPressed: () =>
                                  setState(() => _loaded = _open()),
                              child: const Text('重试'),
                            ),
                          ],
                        )
                      : const CircularProgressIndicator(
                          semanticsLabel: '正在读取记录',
                        ),
                ),
              ),
            ),
          ),
        );
      }
      return ListenableBuilder(
        listenable: store,
        builder: (context, _) => MaterialApp(
          title: 'Time River',
          debugShowCheckedModeBanner: false,
          locale: const Locale('zh', 'CN'),
          supportedLocales: const [Locale('zh', 'CN')],
          localizationsDelegates: const [
            ...GlobalMaterialLocalizations.delegates,
            RiverUiLocalizations.delegate,
          ],
          theme: riverTheme(Brightness.light),
          darkTheme: riverTheme(Brightness.dark),
          themeMode: ThemeMode.values[store.appearance.index],
          builder: (context, child) {
            final theme = Theme.of(context);
            final colors = theme.colorScheme;
            final scheme =
                prism.ColorScheme.fromSeed(
                  seedColor: colors.primary,
                  brightness: colors.brightness,
                  style: prism.ColorStyle.tinted,
                ).copyWith(
                  primary: colors.primary,
                  onPrimary: colors.onPrimary,
                  surface: colors.surface,
                  onSurface: colors.onSurface,
                  onSurfaceVariant: colors.onSurfaceVariant,
                  surfaceContainer: colors.surfaceContainerHighest,
                  outlineVariant: colors.outlineVariant,
                );
            final glass = !MediaQuery.highContrastOf(context);
            final size = MediaQuery.sizeOf(context);
            return prism.Theme(
              data: prism.ThemeData(
                colorScheme: scheme,
                scaffoldBackgroundColor: theme.scaffoldBackgroundColor,
              ),
              child: prism.ViewScope(
                size: size,
                isMobile: !wideLayout(context, size.width),
                child: ValueListenableBuilder<bool>(
                  valueListenable: _pausedGlass,
                  builder: (context, paused, scopeChild) =>
                      prism.LiquidGlassScope(
                        enabled: glass && !paused,
                        quality: prism.LiquidGlassQuality.standard,
                        child: prism.LiquidGlassHost(
                          enabled: glass && !paused,
                          child: scopeChild!,
                        ),
                      ),
                  child: child!,
                ),
              ),
            );
          },
          home: _RiverHome(store: store, pausedGlass: _pausedGlass),
        ),
      );
    },
  );
}

class _RiverHome extends StatefulWidget {
  const _RiverHome({required this.store, required this.pausedGlass});
  final RiverStore store;
  final ValueNotifier<bool> pausedGlass;

  @override
  State<_RiverHome> createState() => _RiverHomeState();
}

class _RiverHomeState extends State<_RiverHome>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  static const _timerChannel = MethodChannel('timeriver/timer');
  final _draft = TimerDraft();
  late final _tabMotion = AnimationController(
    vsync: this,
    value: 1,
    duration: const Duration(milliseconds: 260),
  );
  int _tab = 0;
  bool _foreground = true, _covered = false, _stopping = false;
  Future<void>? _timerSync;
  bool _syncAgain = false;
  (String, String?)? _synced;
  bool _didSync = false;

  RiverStore get _store => widget.store;
  (String, String?)? get _timerKey {
    final entry = _store.active;
    if (entry == null) return null;
    return (entry.id, _store.goalFor(entry)?.title);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _store.addListener(_onStoreChanged);
    _timerChannel.setMethodCallHandler((call) async {
      if (call.method == 'timerStopped') await _syncTimer();
    });
    unawaited(_syncTimer());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _store.removeListener(_onStoreChanged);
    _timerChannel.setMethodCallHandler(null);
    _tabMotion.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final foreground = state == AppLifecycleState.resumed;
    if (_foreground != foreground) setState(() => _foreground = foreground);
    if (foreground) unawaited(_syncTimer());
  }

  void _onStoreChanged() {
    if (!_didSync || _synced != _timerKey) unawaited(_syncTimer());
  }

  Future<void> _syncTimer() {
    _syncAgain = true;
    return _timerSync ??= _reconcileTimer().whenComplete(
      () => _timerSync = null,
    );
  }

  Future<void> _reconcileTimer() async {
    try {
      while (_syncAgain && mounted) {
        _syncAgain = false;
        while (mounted) {
          final pending = await _timerChannel.invokeMapMethod<String, Object?>(
            'pendingStop',
          );
          if (!mounted) return;
          if (pending case {'id': final String id, 'endedAt': final int end}) {
            await _store.stop(id, at: DateTime.fromMillisecondsSinceEpoch(end));
            await _timerChannel.invokeMethod<void>('ackStop', id);
          } else {
            break;
          }
        }
        if (!mounted) break;
        final key = _timerKey;
        final entry = _store.active;
        final category = entry == null ? null : _store.categoryFor(entry);
        await _timerChannel.invokeMethod<void>(
          'sync',
          entry == null
              ? null
              : {
                  'id': entry.id,
                  'title': category!.title,
                  'symbol': category.symbol,
                  'color': category.color.name,
                  'startedAt': entry.startedAt.millisecondsSinceEpoch,
                  'goal': key?.$2,
                },
        );
        _synced = key;
        _didSync = true;
      }
    } on MissingPluginException {
      _didSync = true;
      _synced = _timerKey;
    } on PlatformException catch (error) {
      // A system surface is optional; the timer is always saved independently.
      debugPrint('Timer surface unavailable: ${error.code}');
    } on FileSystemException {
      if (mounted) {
        showSaveError(context, const RiverInputError('未能保存系统结束操作。请重试。'));
      }
    }
  }

  Future<void> _form(
    Widget child, {
    double height = 580,
    List<double>? detents,
  }) async {
    if (_covered) return;
    setState(() => _covered = true);
    try {
      await showRiverForm(context, child, height: height, detents: detents);
    } finally {
      if (mounted) setState(() => _covered = false);
    }
  }

  void _edit(TimeEntry entry) =>
      _form(EntryForm(store: _store, date: entry.startedAt, entry: entry));

  Future<void> _record() async {
    final entry = _store.active;
    if (entry == null) {
      await _form(
        TimerStartForm(store: _store, draft: _draft),
        height: 660,
        // The pickers sit below the category grid, so the sheet opens tall.
        detents: const [0.8],
      );
      return;
    }
    if (_stopping) return;
    setState(() => _stopping = true);
    try {
      // Apply a pending system stop first so its earlier timestamp is retained.
      await _syncTimer();
      await _store.stop(entry.id);
    } catch (error) {
      if (mounted) showSaveError(context, error);
    } finally {
      if (mounted) setState(() => _stopping = false);
    }
  }

  void _select(int index) {
    if (_tab == index) return;
    setState(() => _tab = index);
    if (!MediaQuery.disableAnimationsOf(context)) _tabMotion.forward(from: 0);
  }

  /// The dock's timer strip: idle it starts, running it shows the clock and
  /// ends. It sits on every tab, so a running timer is never out of sight.
  Widget _timerStrip(BuildContext context) {
    final active = _store.active;
    final colors = Theme.of(context).colorScheme;
    final running = active != null;
    final icon = running
        ? CupertinoIcons.stop_circle
        : CupertinoIcons.play_circle_fill;
    final reduce = MediaQuery.disableAnimationsOf(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 60),
      child: riverGlass(
        context,
        radius: 22,
        child: prism.PressSurface(
          fill: const Color(0x00000000),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          onPressed: _stopping ? null : _record,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                AnimatedSwitcher(
                  duration: reduce
                      ? Duration.zero
                      : const Duration(milliseconds: 220),
                  transitionBuilder: (child, animation) => ScaleTransition(
                    scale: animation,
                    child: FadeTransition(opacity: animation, child: child),
                  ),
                  child: Icon(
                    icon,
                    key: ValueKey(running),
                    size: 22,
                    color: colors.primary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: running
                      ? Row(
                          children: [
                            Flexible(
                              child: Text(
                                _store.categoryFor(active).title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            RiverElapsed(
                              seconds: (now) => now
                                  .difference(active.startedAt)
                                  .inSeconds
                                  .toDouble(),
                            ),
                          ],
                        )
                      : Text(
                          '开始记录',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                ),
                Text(
                  _stopping ? '正在保存' : (running ? '结束' : '开始'),
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: colors.primary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _recordPanelButton(BuildContext context) => riverButton(
    context,
    label: _stopping ? '正在保存' : (_store.active == null ? '开始记录' : '结束并保存'),
    icon: _store.active == null
        ? CupertinoIcons.play_fill
        : CupertinoIcons.stop_fill,
    onPressed: _stopping ? null : _record,
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    body: LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final wide = wideLayout(context, width);
        final theme = Theme.of(context);
        final colors = theme.colorScheme;
        final dock = prism.NavigationDock(
          destinations: _dockItems,
          selectedIndex: _tab,
          onSelected: _select,
        );
        final bottom = wide
            ? 24.0
            : prism.NavigationDock.insetOf(context) + _stripRoom;
        final pages = [
          _Timeline(
            store: _store,
            active: _foreground && !_covered && _tab == 0,
            bottom: bottom,
            onManual: (date) => _form(EntryForm(store: _store, date: date)),
            onEdit: _edit,
            recordButton: wide ? _recordPanelButton(context) : null,
            pausedGlass: widget.pausedGlass,
          ),
          GoalsPage(store: _store, onEditEntry: _edit, bottom: bottom),
          InsightsPage(store: _store, onEditEntry: _edit, bottom: bottom),
        ];
        final content = prism.FadeThroughTransition(
          animation: MediaQuery.disableAnimationsOf(context)
              ? kAlwaysCompleteAnimation
              : _tabMotion,
          secondaryAnimation: kAlwaysDismissedAnimation,
          child: IndexedStack(
            index: _tab,
            children: [
              for (final (i, page) in pages.indexed)
                TickerMode(enabled: _foreground && _tab == i, child: page),
            ],
          ),
        );
        return DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                theme.scaffoldBackgroundColor,
                riverTone(context, 0xEBF7F4, 0x132936),
                theme.scaffoldBackgroundColor,
              ],
            ),
          ),
          child: SafeArea(
            bottom: false,
            child: wide
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      NavigationRail(
                        backgroundColor: colors.surface.withValues(alpha: .66),
                        labelType: NavigationRailLabelType.all,
                        selectedIndex: _tab,
                        onDestinationSelected: _select,
                        destinations: const [
                          NavigationRailDestination(
                            icon: Icon(Icons.waves),
                            label: Text('时间流'),
                          ),
                          NavigationRailDestination(
                            icon: Icon(CupertinoIcons.flag),
                            label: Text('目标'),
                          ),
                          NavigationRailDestination(
                            icon: Icon(CupertinoIcons.chart_pie),
                            label: Text('复盘'),
                          ),
                        ],
                      ),
                      Expanded(child: content),
                    ],
                  )
                : Stack(
                    fit: StackFit.expand,
                    children: [
                      content,
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Center(
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: _dockWidth,
                                  ),
                                  child: MediaQuery.withClampedTextScaling(
                                    maxScaleFactor: 1.4,
                                    child: _timerStrip(context),
                                  ),
                                ),
                              ),
                            ),
                            dock,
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

const _dockItems = [
  prism.NavigationDockDestination(
    label: '时间流',
    glyph: glyph.Glyph([
      glyph.GlyphPath(
        'M3 8 C6 8 6 5 9 5 C12 5 12 8 15 8 C18 8 18 5 21 5 M3 13 C6 13 6 10 9 10 C12 10 12 13 15 13 C18 13 18 10 21 10 M3 18 C6 18 6 15 9 15 C12 15 12 18 15 18 C18 18 18 15 21 15',
      ),
    ]),
  ),
  prism.NavigationDockDestination(
    label: '目标',
    glyph: glyph.Glyph([
      glyph.GlyphPath('M5 21 V4 C11 0 13 8 20 4 V14 C13 18 11 10 5 14'),
    ]),
  ),
  prism.NavigationDockDestination(
    label: '复盘',
    glyph: glyph.Glyph([
      glyph.GlyphPath(
        'M11 3 A9 9 0 1 0 21 13 H11 Z M15 3 A8 8 0 0 1 21 9 H15 Z',
      ),
    ]),
  ),
];

class _Timeline extends StatefulWidget {
  const _Timeline({
    required this.store,
    required this.active,
    required this.bottom,
    required this.onManual,
    required this.onEdit,
    required this.recordButton,
    required this.pausedGlass,
  });
  final RiverStore store;
  final bool active;
  final double bottom;
  final ValueChanged<DateTime> onManual;
  final ValueChanged<TimeEntry> onEdit;
  final Widget? recordButton;
  final ValueNotifier<bool> pausedGlass;

  @override
  State<_Timeline> createState() => _TimelineState();
}

class _TimelineState extends State<_Timeline> {
  final _scroll = ScrollController();
  Timer? _clock;
  Timer? _scrollIdle;
  DateTime? _selected;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _updateClock();
  }

  void _onScroll() {
    widget.pausedGlass.value = true;
    _scrollIdle?.cancel();
    _scrollIdle = Timer(const Duration(milliseconds: 140), () {
      if (mounted) widget.pausedGlass.value = false;
    });
  }

  @override
  void didUpdateWidget(_Timeline oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active) _updateClock();
  }

  void _updateClock() {
    _clock?.cancel();
    if (widget.active) {
      _clock = Timer.periodic(
        const Duration(seconds: 30),
        (_) => setState(() {}),
      );
    }
  }

  @override
  void dispose() {
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    _clock?.cancel();
    _scrollIdle?.cancel();
    super.dispose();
  }

  void _select(DateTime date) => setState(
    () => _selected = date == civilDay(DateTime.now()) ? null : date,
  );

  Future<void> _pickDate(DateTime date) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: date,
      firstDate: DateTime(math.min(2000, date.year)),
      lastDate: civilDay(DateTime.now()),
    );
    if (picked != null && mounted) _select(picked);
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final now = DateTime.now();
    final today = civilDay(now);
    final date = _selected ?? today;
    final isToday = date == today;
    final span = TimePeriod.day.span(date);
    final entries = store.entries;
    final dayEntries =
        entries
            .where(
              (e) =>
                  span.seconds(e, runningAt: now) > 0 ||
                  (e.endedAt == null && civilDay(e.startedAt) == date),
            )
            .toList()
          ..sort((a, b) => b.startedAt.compareTo(a.startedAt));
    final active = dayEntries.where((e) => e.endedAt == null).firstOrNull;
    final total = span.total(entries);
    final progress = waterProgress(entries, span, now);
    final reduced = MediaQuery.disableAnimationsOf(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final recordButton = widget.recordButton;
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = recordButton != null;
        final width = math.min(1200.0, constraints.maxWidth - 40);
        // Hug the diorama: the island draws 0.804 as tall as it is wide, so a
        // taller box only adds empty air above and below it.
        final height = wide
            ? math.min(520.0, width * .48)
            : math.min(constraints.maxHeight * .42, width * .86);
        final hero = SizedBox(
          height: height,
          child: ListenableBuilder(
            listenable: _scroll,
            builder: (context, _) {
              final offset = !wide && _scroll.hasClients ? _scroll.offset : 0.0;
              final fraction = (offset / (height * .92)).clamp(0.0, 1.0);
              final collapse = fraction * fraction * (3 - 2 * fraction);
              final pull = (-offset).clamp(0.0, 120.0);
              return Transform.translate(
                offset: Offset(
                  0,
                  reduced || wide ? 0 : math.max(0, offset) * .62 + pull * .24,
                ),
                child: Transform(
                  alignment: Alignment.topCenter,
                  // Tilting the painted layer costs the compositor nothing and
                  // reads as the ground falling away without re-projecting it.
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, .0012)
                    ..rotateX(reduced ? 0 : collapse * .30),
                  child: RiverScene(
                    progress: progress,
                    collapse: reduced ? 0 : collapse,
                    // Ripples pause while the page moves, so a scroll only
                    // composites the cached scene.
                    active: widget.active && offset <= 2,
                    reducedMotion: reduced,
                    pull: pull,
                  ),
                ),
              );
            },
          ),
        );
        final summary = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '已记录',
              style: theme.textTheme.labelMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              durationLabel(total),
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        );
        final manual = riverButton(
          context,
          label: '补记',
          icon: CupertinoIcons.plus,
          tonal: true,
          minHeight: 44,
          onPressed: () => widget.onManual(date),
        );
        final record = riverGlass(
          context,
          child: Material(
            type: MaterialType.transparency,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: wide ? 500 : 360),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 30,
                        height: 4,
                        decoration: BoxDecoration(
                          color: colors.outlineVariant,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 15),
                    if (wide ||
                        MediaQuery.textScalerOf(context).scale(16) > 24) ...[
                      summary,
                      const SizedBox(height: 8),
                      Wrap(spacing: 12, children: [?recordButton, manual]),
                    ] else
                      Row(
                        children: [
                          Expanded(child: summary),
                          const SizedBox(width: 12),
                          manual,
                        ],
                      ),
                    if (active != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          '${store.categoryFor(active).title}正在计时，停止后计入统计',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    const SizedBox(height: 16),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: theme.scaffoldBackgroundColor,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          IconButton(
                            tooltip: '前一天',
                            onPressed: () =>
                                _select(TimePeriod.day.move(date, -1)),
                            icon: const Icon(
                              CupertinoIcons.chevron_left,
                              size: 16,
                            ),
                          ),
                          Expanded(
                            child: TextButton(
                              onPressed: () => _pickDate(date),
                              child: Text(
                                yearDate(date),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),
                          if (!isToday)
                            TextButton(
                              onPressed: () => _select(today),
                              child: const Text('今天'),
                            ),
                          IconButton(
                            tooltip: '后一天',
                            onPressed: isToday
                                ? null
                                : () => _select(TimePeriod.day.move(date, 1)),
                            icon: const Icon(
                              CupertinoIcons.chevron_right,
                              size: 16,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (dayEntries.isEmpty)
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 26),
                          child: Column(
                            children: [
                              Icon(
                                Icons.eco_outlined,
                                color: colors.primary,
                                size: 32,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                '留下一点时间',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                isToday ? '开始记录，或补记已经做过的事' : '这一天还没有记录，可以补记',
                                style: TextStyle(
                                  color: colors.onSurfaceVariant,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      ),
                    for (final (i, entry) in dayEntries.indexed) ...[
                      _RevealRow(
                        index: i,
                        child: entryTile(
                          context,
                          store,
                          entry,
                          span,
                          () => widget.onEdit(entry),
                        ),
                      ),
                      if (i + 1 < dayEntries.length)
                        const Divider(indent: 56, height: 1),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
        return SingleChildScrollView(
          controller: _scroll,
          key: const PageStorageKey('timeline'),
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          padding: EdgeInsets.fromLTRB(20, 10, 20, widget.bottom),
          child: Center(
            child: SizedBox(
              width: width,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          isToday ? '今天' : shortDate(date),
                          style: theme.textTheme.displaySmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      prism.PopupAnchor(
                        bare: true,
                        targetBuilder: (open) => IconButton(
                          tooltip: '外观',
                          onPressed: open,
                          icon: const Icon(CupertinoIcons.circle_lefthalf_fill),
                        ),
                        popupBuilder: (_) => prism.PopupMenu(
                          items: [
                            for (final value in RiverAppearance.values)
                              prism.PopupMenuItem(
                                label: const ['跟随系统', '浅色', '深色'][value.index],
                                checked: value == store.appearance,
                                onPressed: () async {
                                  try {
                                    await store.setAppearance(value);
                                  } catch (error) {
                                    if (context.mounted) {
                                      showSaveError(context, error);
                                    }
                                  }
                                },
                              ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: '管理分类',
                        icon: const Icon(CupertinoIcons.square_grid_2x2),
                        onPressed: () async {
                          _clock?.cancel();
                          await Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) => CategoryManager(store: store),
                            ),
                          );
                          if (mounted) _updateClock();
                        },
                      ),
                    ],
                  ),
                  Text(
                    '${shortDate(date)} · 星期${'一二三四五六日'[date.weekday - 1]}',
                    style: TextStyle(color: colors.onSurfaceVariant),
                  ),
                  const SizedBox(height: 2),
                  if (wide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 46, child: hero),
                        const SizedBox(width: 20),
                        Expanded(flex: 54, child: record),
                      ],
                    )
                  else ...[
                    hero,
                    // The glass panel sits into the island's foot rather than
                    // leaving a strip of empty background between them.
                    Transform.translate(
                      offset: const Offset(0, -12),
                      child: record,
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Rows rise into place when a day's list appears, staggered so the order reads.
class _RevealRow extends StatelessWidget {
  const _RevealRow({required this.index, required this.child});
  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context) || index > 8) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 240 + 45 * index),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 14 * (1 - t)),
          child: child,
        ),
      ),
      child: child,
    );
  }
}
