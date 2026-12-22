import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:prism_ui/card_surface.dart' as prism show PressLook;
import 'package:prism_ui/color.dart' as prism show ColorStyle;
import 'package:prism_ui/common_button.dart' as prism;
import 'package:prism_ui/fade_through.dart' as prism show FadeThroughTransition;
import 'package:prism_ui/icons/icons.dart' as glyph;
import 'package:prism_ui/liquid_glass.dart' as prism;
import 'package:prism_ui/navigation_dock.dart' as prism;
import 'package:prism_ui/popup.dart' as prism;
import 'package:prism_ui/press_surface.dart' as prism;
import 'package:prism_ui/shape.dart' as prism;
import 'package:prism_ui/sidebar.dart' as prism;
import 'package:prism_ui/theme_data.dart' as prism;
import 'package:prism_ui/view_scope.dart' as prism;

import 'about.dart';
import 'app_localizations.dart';
import 'goals.dart';
import 'insights.dart';
import 'record_forms.dart';
import 'river_model.dart';
import 'river_scene.dart';
import 'river_ui.dart';
import 'settings.dart';

void main() {
  registerAppLicenses();
  runApp(const TimeRiverApp());
}

const _stripHeight = 52.0;
const _stripGap = 8.0;

String _activityLabel(
  AppLocalizations l10n,
  RiverStore store,
  TimeEntry entry,
) {
  final category = l10n.category(store.categoryFor(entry));
  final subcategory = store.subcategoryFor(entry);
  return subcategory == null
      ? category
      : '$category · ${l10n.subcategory(subcategory)}';
}

class TimeRiverApp extends StatefulWidget {
  const TimeRiverApp({super.key, this.store});
  final RiverStore? store;

  @override
  State<TimeRiverApp> createState() => _TimeRiverAppState();
}

class _TimeRiverAppState extends State<TimeRiverApp> {
  late Future<RiverStore> _loaded = _open();
  RiverStore? _owned;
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
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            ...GlobalMaterialLocalizations.delegates,
            AppLocalizations.delegate,
            RiverUiLocalizations.delegate,
          ],
          home: Builder(
            builder: (context) {
              final l10n = AppLocalizations.of(context);
              return Scaffold(
                body: SafeArea(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: snapshot.hasError
                          ? Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(l10n.loadError),
                                TextButton(
                                  onPressed: () =>
                                      setState(() => _loaded = _open()),
                                  child: Text(l10n.retry),
                                ),
                              ],
                            )
                          : CircularProgressIndicator(
                              semanticsLabel: l10n.loadingRecords,
                            ),
                    ),
                  ),
                ),
              );
            },
          ),
        );
      }
      return ListenableBuilder(
        listenable: store,
        builder: (context, _) => MaterialApp(
          title: 'Time River',
          debugShowCheckedModeBanner: false,
          locale: switch (store.language) {
            RiverLanguage.system => null,
            RiverLanguage.simplifiedChinese => const Locale('zh'),
            RiverLanguage.english => const Locale('en'),
          },
          supportedLocales: AppLocalizations.supportedLocales,
          localeListResolutionCallback: (locales, supported) =>
              (locales ?? const <Locale>[]).any((locale) => locale.languageCode == 'zh')
              ? const Locale('zh')
              : const Locale('en'),
          localizationsDelegates: const [
            ...GlobalMaterialLocalizations.delegates,
            AppLocalizations.delegate,
            RiverUiLocalizations.delegate,
          ],
          theme: riverTheme(Brightness.light, store.themeColor),
          darkTheme: riverTheme(Brightness.dark, store.themeColor),
          themeAnimationDuration: Duration.zero,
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
            final glass =
                store.glass != RiverGlass.none &&
                !MediaQuery.highContrastOf(context);
            final size = MediaQuery.sizeOf(context);
            return prism.Theme(
              data: prism.ThemeData(
                colorScheme: scheme,
                scaffoldBackgroundColor: theme.scaffoldBackgroundColor,
              ),
              child: prism.ViewScope(
                size: size,
                isMobile: !wideLayout(context, size.width),
                child: prism.LiquidGlassScope(
                  enabled: glass,
                  quality: store.glass == RiverGlass.ultra
                      ? prism.LiquidGlassQuality.ultra
                      : prism.LiquidGlassQuality.standard,
                  child: prism.LiquidGlassHost(enabled: glass, child: child!),
                ),
              ),
            );
          },
          home: _RiverHome(store: store),
        ),
      );
    },
  );
}

class _RiverHome extends StatefulWidget {
  const _RiverHome({required this.store});
  final RiverStore store;

  @override
  State<_RiverHome> createState() => _RiverHomeState();
}

class _RiverHomeState extends State<_RiverHome>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  static const _timerChannel = MethodChannel('timeriver/timer');
  final _draft = TimerDraft();
  // Keeps each page's date, period and scroll when the shell swaps between
  // the bottom dock and the sidebar at the wide breakpoint.
  final _contentKey = GlobalKey();
  late final _tabMotion = AnimationController(
    vsync: this,
    value: 1,
    duration: const Duration(milliseconds: 260),
  );
  int _tab = 0;
  bool _foreground = true, _covered = false, _stopping = false;
  // Null names the destinations in a tablet-class window and keeps the icon
  // rail in short landscape windows; a tap on the toggle decides from then on.
  bool? _sidebarExpanded;
  AppLocalizations? _l10n;
  Future<void>? _timerSync;
  bool _syncAgain = false;
  (String, String, String?, int, String?)? _synced;
  bool _didSync = false;

  RiverStore get _store => widget.store;
  (String, String, String?, int, String?)? get _timerKey {
    final entry = _store.active;
    if (entry == null) return null;
    return (
      entry.id,
      entry.categoryId,
      entry.subcategoryId,
      entry.startedAt.millisecondsSinceEpoch,
      _store.goalFor(entry)?.title,
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _store.addListener(_onStoreChanged);
    _timerChannel.setMethodCallHandler((call) async {
      if (call.method == 'timerStopped') await _syncTimer();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = AppLocalizations.of(context);
    if (_l10n != next) {
      _l10n = next;
      unawaited(_syncTimer());
    }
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
    final l10n = _l10n;
    if (l10n == null) return;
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
        final title = entry == null ? null : _activityLabel(l10n, _store, entry);
        await _timerChannel.invokeMethod<void>(
          'sync',
          entry == null
              ? null
              : {
                  'id': entry.id,
                  'title': title!,
                  'symbol': category!.symbol,
                  'color': category.color.name,
                  'startedAt': entry.startedAt.millisecondsSinceEpoch,
                  'goal': key?.$5,
                  'running': l10n.timerRunning,
                  'stop': l10n.stop,
                  'stopAccessibility': l10n.stopTimerAccessibility,
                  'runningAccessibility': l10n.timerRunningAccessibility(title),
                  'started': l10n.runningStartedAt(entry.startedAt),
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
        showSaveError(
          context,
          const RiverInputError(RiverErrorCode.timerStopFailed),
        );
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

  Future<void> _switchTimer() async {
    final entry = _store.active;
    if (entry == null || _stopping) return;
    await _form(
      TimerStartForm(store: _store, draft: _draft, switching: entry),
      height: 640,
      detents: const [0.84],
    );
  }

  Future<void> _record() async {
    final entry = _store.active;
    if (entry == null) {
      await _form(
        TimerStartForm(store: _store, draft: _draft),
        height: _store.goals.any((g) => g.completedAt == null) ? 580 : 500,
        // Leave enough height for subcategories and goals without excess empty space.
        detents: const [0.76],
      );
      return;
    }
    if (_stopping) return;
    HapticFeedback.mediumImpact();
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

  Widget _timerStrip(BuildContext context, TimeEntry active) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final category = _store.categoryFor(active);
    final accent = category.color.tint(context);
    final useGlass = prism.LiquidGlassScope.of(context);
    final bar = Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 8, 6),
      child: Row(
        spacing: 8,
        children: [
          Expanded(
            child: Semantics(
              button: true,
              label: l10n.returnToTimer,
              child: prism.PressSurface(
                fill: Colors.transparent,
                shape: prism.AppShape.full,
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                minimum: const BoxConstraints(minHeight: 40),
                onPressed: () => _select(0),
                child: Row(
                  spacing: 8,
                  children: [
                    _livePulseDot(accent),
                    Expanded(
                      child: Text(
                        _activityLabel(l10n, _store, active),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: colors.onSurface,
                        ),
                      ),
                    ),
                    RiverElapsed(
                      seconds: (now) =>
                          now.difference(active.startedAt).inSeconds.toDouble(),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Semantics(
            button: true,
            label: _stopping ? l10n.saving : l10n.stopAndSave,
            child: prism.PressSurface(
              fill: colors.primaryContainer,
              foreground: colors.onPrimaryContainer,
              shape: prism.AppShape.full,
              minimum: const BoxConstraints(minHeight: 36),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              onPressed: _stopping ? null : _record,
              child: Text(
                _stopping ? l10n.saving : l10n.stop,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: colors.onPrimaryContainer,
                ),
              ),
            ),
          ),
        ],
      ),
    );
    if (useGlass) {
      return prism.LiquidGlass(
        style: prism.LiquidGlassStyle.regular(
          prism.Theme.of(context).colorScheme,
        ),
        borderRadius: prism.AppRadius.all(26),
        child: Material(type: MaterialType.transparency, child: bar),
      );
    }
    return Material(
      color: colors.surface,
      elevation: 3,
      shadowColor: Colors.black.withValues(alpha: .16),
      shape: prism.AppShape.all(26),
      clipBehavior: Clip.antiAlias,
      child: bar,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final dockItems = _dockItems(l10n);
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
    body: LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final wide = wideLayout(context, width);
        final sidebarExpanded =
            _sidebarExpanded ?? constraints.maxHeight >= 600;
        final theme = Theme.of(context);
        final showDock = !wide && !keyboardOpen;
        final active = _store.active;
        final showStrip = showDock && _tab != 0 && active != null;
        final timelineBottom = showDock
            ? prism.NavigationDock.insetOf(context) + 16
            : 24.0;
        final otherBottom =
            timelineBottom + (showStrip ? _stripHeight + _stripGap : 0);
        final pages = [
          _Timeline(
            store: _store,
            active: _foreground && !_covered && _tab == 0,
            wide: wide,
            bottom: timelineBottom,
            stopping: _stopping,
            onManual: (date) => _form(EntryForm(store: _store, date: date)),
            onEdit: _edit,
            onRecord: _record,
            onSwitch: _switchTimer,
          ),
          InsightsPage(store: _store, onEditEntry: _edit, bottom: otherBottom),
          SettingsPage(store: _store, bottom: otherBottom),
        ];
        final content = KeyedSubtree(
          key: _contentKey,
          child: prism.FadeThroughTransition(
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
                      prism.NavigationSidebar(
                        expanded: sidebarExpanded,
                        selectedIndex: _tab,
                        onSelected: _select,
                        onToggle: () =>
                            setState(() => _sidebarExpanded = !sidebarExpanded),
                        destinations: [
                          for (final item in dockItems)
                            prism.SidebarDestination(
                              glyph: item.glyph,
                              label: item.label,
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
                      if (!keyboardOpen)
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AnimatedSwitcher(
                                duration:
                                    MediaQuery.disableAnimationsOf(context)
                                    ? Duration.zero
                                    : const Duration(milliseconds: 280),
                                switchInCurve: Curves.easeOutCubic,
                                switchOutCurve: Curves.easeInCubic,
                                transitionBuilder: (child, animation) =>
                                    FadeTransition(
                                      opacity: animation,
                                      child: SlideTransition(
                                        position: Tween(
                                          begin: const Offset(0, 0.35),
                                          end: Offset.zero,
                                        ).animate(animation),
                                        child: child,
                                      ),
                                    ),
                                child: showStrip
                                    ? Padding(
                                        key: ValueKey('strip-${active.id}'),
                                        padding: const EdgeInsets.fromLTRB(
                                          16,
                                          0,
                                          16,
                                          _stripGap,
                                        ),
                                        child: Center(
                                          child: ConstrainedBox(
                                            constraints: const BoxConstraints(
                                              maxWidth: 360,
                                            ),
                                            child: TickerMode(
                                              enabled: _foreground,
                                              child:
                                                  MediaQuery.withClampedTextScaling(
                                                    maxScaleFactor: 1.4,
                                                    child: _timerStrip(
                                                      context,
                                                      active,
                                                    ),
                                                  ),
                                            ),
                                          ),
                                        ),
                                      )
                                    : const SizedBox.shrink(
                                        key: ValueKey('strip-empty'),
                                      ),
                              ),
                              prism.NavigationDock(
                                destinations: dockItems,
                                selectedIndex: _tab,
                                onSelected: _select,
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
}

const _dockGlyphs = [
  prism.NavigationDockDestination(
    label: '',
    glyph: glyph.Glyph([
      glyph.GlyphPath(
        'M3 8 C6 8 6 5 9 5 C12 5 12 8 15 8 C18 8 18 5 21 5 M3 13 C6 13 6 10 9 10 C12 10 12 13 15 13 C18 13 18 10 21 10 M3 18 C6 18 6 15 9 15 C12 15 12 18 15 18 C18 18 18 15 21 15',
      ),
    ]),
  ),
  prism.NavigationDockDestination(
    label: '',
    glyph: glyph.Glyph([
      glyph.GlyphPath(
        'M11 3 A9 9 0 1 0 21 13 H11 Z M15 3 A8 8 0 0 1 21 9 H15 Z',
      ),
    ]),
  ),
  prism.NavigationDockDestination(
    label: '',
    glyph: glyph.Glyph([
      glyph.GlyphPath(
        'M4 6 H8 M12 6 H20 M4 12 H12 M16 12 H20 M4 18 H8 M12 18 H20',
      ),
      glyph.GlyphCircle(10, 6, 2),
      glyph.GlyphCircle(14, 12, 2),
      glyph.GlyphCircle(10, 18, 2),
    ]),
  ),
];

List<prism.NavigationDockDestination> _dockItems(AppLocalizations l10n) {
  final labels = [l10n.tabTimeFlow, l10n.tabReview, l10n.tabSettings];
  return [
    for (final (i, item) in _dockGlyphs.indexed)
      prism.NavigationDockDestination(label: labels[i], glyph: item.glyph),
  ];
}

class _Timeline extends StatefulWidget {
  const _Timeline({
    required this.store,
    required this.active,
    required this.wide,
    required this.bottom,
    required this.stopping,
    required this.onManual,
    required this.onEdit,
    required this.onRecord,
    required this.onSwitch,
  });
  final RiverStore store;
  final bool active;
  final bool wide;
  final double bottom;
  final bool stopping;
  final ValueChanged<DateTime> onManual;
  final ValueChanged<TimeEntry> onEdit;
  final VoidCallback onRecord;
  final VoidCallback onSwitch;

  @override
  State<_Timeline> createState() => _TimelineState();
}

class _TimelineState extends State<_Timeline> {
  final _scroll = ScrollController();
  Timer? _clock;
  DateTime? _selected;

  @override
  void initState() {
    super.initState();
    _updateClock();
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
    _scroll.dispose();
    _clock?.cancel();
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
    final l10n = AppLocalizations.of(context);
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
    final dayActive = dayEntries.where((e) => e.endedAt == null).firstOrNull;
    final active = store.active;
    final total = span.total(entries);
    final todayTotal = isToday
        ? total
        : TimePeriod.day.span(today).total(entries);
    final progress = waterProgress(entries, span, now);
    final reduced = MediaQuery.disableAnimationsOf(context);
    final largeText = MediaQuery.textScalerOf(context).scale(16) > 22;
    final colors = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = widget.wide;
        final gutter = riverPageGutter(context);
        final width = math.min(
          1200.0,
          math.max(1.0, constraints.maxWidth - 2 * gutter),
        );
        final height = wide
            ? math.min(440.0, width * .38)
            : math.min(
                232.0,
                math.min(
                  constraints.maxHeight * (largeText ? .22 : .30),
                  width * .72,
                ),
              );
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
        final timerCard = _TimerCard(
          store: store,
          active: active,
          todayTotal: todayTotal,
          stopping: widget.stopping,
          reduced: reduced,
          largeText: largeText,
          onRecord: widget.onRecord,
          onSwitch: widget.onSwitch,
          onEdit: widget.onEdit,
        );
        final history = RiverCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              Row(
                spacing: 8,
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        isToday ? l10n.todayRecords : l10n.dayRecords,
                        style: riverHeading(context),
                      ),
                    ),
                  ),
                  riverButton(
                    context,
                    label: l10n.backfill,
                    glass: true,
                    tonal: true,
                    onPressed: () => widget.onManual(date),
                  ),
                ],
              ),
              DecoratedBox(
                decoration: ShapeDecoration(
                  color: colors.surfaceContainerLow,
                  shape: prism.AppShape.md,
                ),
                child: Row(
                  children: [
                    prism.IconButton(
                      tooltip: l10n.previousDay,
                      onPressed: () => _select(TimePeriod.day.move(date, -1)),
                      icon: const Icon(CupertinoIcons.chevron_left, size: 16),
                    ),
                    Expanded(
                      child: prism.TextButton(
                        onPressed: () => _pickDate(date),
                        child: Text(
                          l10n.yearDate(date),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                    if (!isToday)
                      prism.TextButton(
                        onPressed: () => _select(today),
                        child: Text(l10n.today),
                      ),
                    prism.IconButton(
                      tooltip: l10n.nextDay,
                      onPressed: isToday
                          ? null
                          : () => _select(TimePeriod.day.move(date, 1)),
                      icon: const Icon(CupertinoIcons.chevron_right, size: 16),
                    ),
                  ],
                ),
              ),
              if (!isToday || active != null)
                Text(
                  l10n.recordedSummary(
                    l10n.duration(total),
                    counting: dayActive != null,
                  ),
                  style: riverMuted(context),
                ),
              if (dayEntries.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Text(
                    l10n.emptyDay,
                    textAlign: TextAlign.center,
                    style: riverMuted(context),
                  ),
                )
              else
                Column(
                  children: [
                    for (final (i, entry) in dayEntries.indexed) ...[
                      if (i != 0) const Divider(indent: 56, height: 1),
                      entryTile(
                        context,
                        store,
                        entry,
                        span,
                        () => widget.onEdit(entry),
                      ),
                    ],
                  ],
                ),
            ],
          ),
        );
        final records = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [timerCard, history],
        );
        return SingleChildScrollView(
          controller: _scroll,
          key: const PageStorageKey('timeline'),
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          padding: EdgeInsets.fromLTRB(gutter, 10, gutter, widget.bottom),
          child: Center(
            child: SizedBox(
              width: width,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      isToday ? l10n.today : l10n.shortDate(date),
                      style: riverHeading(context, page: true),
                    ),
                  ),
                  Text(
                    l10n.dayHeading(date),
                    style: riverMuted(context),
                  ),
                  const SizedBox(height: 2),
                  if (wide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 46, child: hero),
                        const SizedBox(width: 20),
                        Expanded(flex: 54, child: records),
                      ],
                    )
                  else ...[
                    hero,
                    records,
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

Widget _livePulseDot(Color color) => ExcludeSemantics(
  child: SizedBox.square(
    dimension: 12,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: .22),
        shape: BoxShape.circle,
      ),
      child: Center(
        child: SizedBox.square(
          dimension: 6,
          child: DecoratedBox(
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
        ),
      ),
    ),
  ),
);

enum _TimerTransitionKind { start, stop, switchActivity }

class _TimerCard extends StatefulWidget {
  const _TimerCard({
    required this.store,
    required this.active,
    required this.todayTotal,
    required this.stopping,
    required this.reduced,
    required this.largeText,
    required this.onRecord,
    required this.onSwitch,
    required this.onEdit,
  });

  final RiverStore store;
  final TimeEntry? active;
  final double todayTotal;
  final bool stopping;
  final bool reduced;
  final bool largeText;
  final VoidCallback onRecord;
  final VoidCallback onSwitch;
  final ValueChanged<TimeEntry> onEdit;

  @override
  State<_TimerCard> createState() => _TimerCardState();
}

class _TimerCardState extends State<_TimerCard> {
  _TimerTransitionKind _transition = _TimerTransitionKind.start;

  @override
  void didUpdateWidget(_TimerCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldId = oldWidget.active?.id;
    final newId = widget.active?.id;
    if (oldId == newId) return;
    if (oldId == null && newId != null) {
      _transition = _TimerTransitionKind.start;
    } else if (oldId != null && newId == null) {
      _transition = _TimerTransitionKind.stop;
    } else {
      _transition = _TimerTransitionKind.switchActivity;
    }
  }

  Future<void> _setGoal(TimeEntry active, String? goalId) async {
    if (active.goalId == goalId) return;
    HapticFeedback.selectionClick();
    try {
      await widget.store.updateActive(
        id: active.id,
        categoryId: active.categoryId,
        subcategoryId: active.subcategoryId,
        goalId: goalId,
        start: active.startedAt,
      );
    } catch (error) {
      if (mounted) showSaveError(context, error);
    }
  }

  Future<void> _createAndLinkGoal(TimeEntry active) async {
    final createdId = await showGoalForm(context, widget.store);
    if (createdId == null || !mounted) return;
    final current = widget.store.active;
    if (current == null || current.id != active.id) return;
    await _setGoal(current, createdId);
  }

  Widget _goalChip(
    BuildContext context,
    AppLocalizations l10n,
    TimeEntry active,
    Goal? activeGoal,
  ) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    final availableGoals = [
      ...widget.store.goalsByRecentUsage(),
      if (activeGoal != null && activeGoal.completedAt != null) activeGoal,
    ];
    final goalTint = activeGoal?.tint(context);
    final fill = goalTint != null
        ? Color.alphaBlend(
            goalTint.withValues(alpha: dark ? .18 : .10),
            colors.surface,
          )
        : colors.surfaceContainerHighest.withValues(alpha: dark ? .65 : .72);
    final border = goalTint?.withValues(alpha: dark ? .38 : .24);
    Widget pill(VoidCallback open) => prism.PressSurface(
      fill: fill,
      shape: border == null
          ? prism.AppShape.full
          : prism.AppShape.full.copyWith(
              side: BorderSide(color: border, width: 1),
            ),
      look: prism.PressLook.tint,
      minimum: const BoxConstraints(minHeight: 36),
      tapTarget: const Size(48, 44),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      onPressed: widget.stopping ? null : open,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          if (goalTint != null)
            riverColorDot(goalTint, size: 8)
          else
            ExcludeSemantics(
              child: Icon(
                Icons.add_rounded,
                size: 16,
                color: colors.onSurfaceVariant,
              ),
            ),
          Flexible(
            child: Text(
              activeGoal?.title ?? l10n.linkGoalAction,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontWeight: activeGoal == null
                    ? FontWeight.w500
                    : FontWeight.w600,
                color: activeGoal == null
                    ? colors.onSurfaceVariant
                    : colors.onSurface,
              ),
            ),
          ),
          if (activeGoal != null)
            ExcludeSemantics(
              child: Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 16,
                color: colors.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
    return prism.PopupAnchor(
      bare: true,
      targetBuilder: pill,
      popupBuilder: (_) => prism.PopupMenu(
        items: [
          prism.PopupMenuItem(
            label: l10n.noGoalOption,
            checked: active.goalId == null,
            onPressed: () => unawaited(_setGoal(active, null)),
          ),
          for (final goal in availableGoals)
            prism.PopupMenuItem(
              label: goal.completedAt == null
                  ? goal.title
                  : l10n.completedSuffix(goal.title),
              checked: active.goalId == goal.id,
              onPressed: () => unawaited(_setGoal(active, goal.id)),
            ),
          prism.PopupMenuItem(
            label: '+ ${l10n.newGoalShort}',
            checked: false,
            onPressed: () => unawaited(_createAndLinkGoal(active)),
          ),
        ],
      ),
    );
  }

  Widget _buildIdle(
    BuildContext context,
    AppLocalizations l10n,
    double maxWidth,
  ) {
    final colors = Theme.of(context).colorScheme;
    final reduced = widget.reduced;
    final totalText = l10n.duration(widget.todayTotal);
    final readout = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        Text(
          l10n.recordedToday,
          style: riverMuted(context)?.copyWith(color: colors.onSurfaceVariant),
        ),
        AnimatedSwitcher(
          duration: reduced ? Duration.zero : const Duration(milliseconds: 320),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween(
                begin: const Offset(0, 0.2),
                end: Offset.zero,
              ).animate(animation),
              child: child,
            ),
          ),
          child: Text(
            totalText,
            key: ValueKey(totalText),
            style: riverReadout(context, 24),
          ),
        ),
      ],
    );
    final button = riverButton(
      context,
      label: widget.stopping ? l10n.saving : l10n.startRecording,
      icon: CupertinoIcons.play_fill,
      glass: true,
      onPressed: widget.stopping ? null : widget.onRecord,
    );
    final narrow = maxWidth < (l10n.zh ? 308 : 340) || widget.largeText;
    return Padding(
      key: const ValueKey('idle'),
      padding: const EdgeInsets.all(16),
      child: narrow
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                readout,
                Align(alignment: AlignmentDirectional.centerEnd, child: button),
              ],
            )
          : Row(
              spacing: 12,
              children: [
                Expanded(child: readout),
                button,
              ],
            ),
    );
  }

  Widget _buildRunning(
    BuildContext context,
    AppLocalizations l10n,
    TimeEntry active,
    double maxWidth,
  ) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    final category = widget.store.categoryFor(active);
    final accent = category.color.tint(context);
    final activeGoal = widget.store.goalFor(active);
    final goalChip = _goalChip(context, l10n, active, activeGoal);
    final clock = RiverElapsed(
      key: ValueKey('clock-${active.id}'),
      seconds: (now) => now.difference(active.startedAt).inSeconds.toDouble(),
      style: riverReadout(context, 40).copyWith(height: 1.08),
    );
    final header = prism.PressSurface(
      fill: Colors.transparent,
      shape: prism.AppShape.lg,
      look: prism.PressLook.tint,
      padding: const EdgeInsets.symmetric(vertical: 2),
      onPressed: widget.stopping ? null : () => widget.onEdit(active),
      child: Row(
        spacing: 12,
        children: [
          categoryMark(context, category, running: true),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              spacing: 3,
              children: [
                Row(
                  spacing: 6,
                  children: [
                    _livePulseDot(accent),
                    Expanded(
                      child: Text(
                        l10n.runningTitle(
                          _activityLabel(l10n, widget.store, active),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: colors.onSurface,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                Text(
                  l10n.runningStartedAt(active.startedAt),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: riverMuted(context),
                ),
              ],
            ),
          ),
          Tooltip(
            message: l10n.editRunningTooltip,
            child: SizedBox.square(
              dimension: 36,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.surfaceContainerHighest.withValues(
                    alpha: dark ? .70 : .75,
                  ),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.edit_outlined,
                  size: 18,
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ],
      ),
    );
    final switchButton = riverButton(
      context,
      label: l10n.switchActivity,
      icon: CupertinoIcons.arrow_right_arrow_left,
      glass: true,
      tonal: true,
      expand: true,
      onPressed: widget.stopping ? null : widget.onSwitch,
    );
    final stopButton = riverButton(
      context,
      label: widget.stopping ? l10n.saving : l10n.stopAndSave,
      icon: CupertinoIcons.stop_fill,
      glass: true,
      expand: true,
      onPressed: widget.stopping ? null : widget.onRecord,
    );
    final stackClock = widget.largeText || maxWidth < 310;
    return Padding(
      key: ValueKey('running-${active.id}'),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          header,
          if (stackClock)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 10,
              children: [clock, goalChip],
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              spacing: 12,
              children: [
                clock,
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: goalChip,
                  ),
                ),
              ],
            ),
          if (widget.largeText)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: [stopButton, switchButton],
            )
          else
            Row(
              spacing: 10,
              children: [
                Expanded(flex: 4, child: switchButton),
                Expanded(flex: 6, child: stopButton),
              ],
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    final active = widget.active;
    final accent = active == null
        ? null
        : widget.store.categoryFor(active).color.tint(context);
    final cardFill = accent == null
        ? colors.surface
        : Color.alphaBlend(
            accent.withValues(alpha: dark ? .11 : .055),
            colors.surface,
          );
    final borderSide = accent == null
        ? BorderSide.none
        : BorderSide(
            color: accent.withValues(alpha: dark ? .28 : .18),
            width: 1,
          );
    final currentKey = active == null
        ? const ValueKey('idle')
        : ValueKey('running-${active.id}');
    final reduced = widget.reduced;
    final animateSize = !reduced && TickerMode.valuesOf(context).enabled;
    return RiverCard(
      padding: EdgeInsets.zero,
      child: AnimatedContainer(
        duration: reduced ? Duration.zero : const Duration(milliseconds: 440),
        curve: Curves.easeOutCubic,
        decoration: ShapeDecoration(
          color: cardFill,
          shape: RiverCard.shape.copyWith(side: borderSide),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final innerWidth = constraints.maxWidth - 32;
            final content = active == null
                ? _buildIdle(context, l10n, innerWidth)
                : _buildRunning(context, l10n, active, innerWidth);
            final switcher = AnimatedSwitcher(
              duration: reduced
                  ? Duration.zero
                  : const Duration(milliseconds: 380),
              reverseDuration: reduced
                  ? Duration.zero
                  : const Duration(milliseconds: 220),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              layoutBuilder: (currentChild, previousChildren) => Stack(
                alignment: AlignmentDirectional.topStart,
                children: [...previousChildren, ?currentChild],
              ),
              transitionBuilder: (child, animation) {
                if (reduced) return child;
                final incoming = child.key == currentKey;
                final offset = switch (_transition) {
                  _TimerTransitionKind.start =>
                    incoming ? const Offset(0, 0.08) : const Offset(0, -0.04),
                  _TimerTransitionKind.stop =>
                    incoming ? const Offset(0, -0.06) : const Offset(0, 0.06),
                  _TimerTransitionKind.switchActivity =>
                    incoming ? const Offset(0.06, 0) : const Offset(-0.06, 0),
                };
                final curved = CurvedAnimation(
                  parent: animation,
                  curve: incoming ? riverSpringCurve : Curves.easeInCubic,
                );
                return FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween(
                      begin: offset,
                      end: Offset.zero,
                    ).animate(curved),
                    child: ScaleTransition(
                      scale: Tween(begin: 0.985, end: 1.0).animate(curved),
                      child: child,
                    ),
                  ),
                );
              },
              child: content,
            );
            if (!animateSize) return switcher;
            return AnimatedSize(
              duration: const Duration(milliseconds: 420),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: switcher,
            );
          },
        ),
      ),
    );
  }
}
