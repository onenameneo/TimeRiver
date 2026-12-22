import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prism_ui/card_surface.dart' as prism show PressLook;
import 'package:prism_ui/list_row.dart' as prism;
import 'package:prism_ui/popup.dart' as prism;
import 'package:prism_ui/press_surface.dart' as prism;
import 'package:prism_ui/shape.dart' as prism;

import 'about.dart';
import 'app_localizations.dart';
import 'goals.dart';
import 'record_forms.dart';
import 'river_model.dart';
import 'river_ui.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.store, required this.bottom});

  final RiverStore store;
  final double bottom;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage>
    with WidgetsBindingObserver {
  static const _timerChannel = MethodChannel('timeriver/timer');

  // Null means the current platform does not support Android Live Updates.
  bool? _liveUpdatesEnabled;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_refreshLiveUpdatesStatus());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshLiveUpdatesStatus());
    }
  }

  Future<void> _refreshLiveUpdatesStatus() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final result = await _timerChannel.invokeMapMethod<String, Object?>(
        'liveUpdatesStatus',
      );
      final enabled = switch (result) {
        {'supported': true, 'enabled': final bool value} => value,
        _ => null,
      };
      if (mounted && _liveUpdatesEnabled != enabled) {
        setState(() => _liveUpdatesEnabled = enabled);
      }
    } on MissingPluginException {
      if (mounted && _liveUpdatesEnabled != null) {
        setState(() => _liveUpdatesEnabled = null);
      }
    } on PlatformException {
      // Live Updates status is optional; keep the rest of Settings usable.
    }
  }

  Future<void> _openLiveUpdatesSettings() async {
    try {
      await _timerChannel.invokeMethod<bool>('openLiveUpdatesSettings');
    } on MissingPluginException {
      return;
    } on PlatformException {
      return;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final store = widget.store;
    final liveUpdatesEnabled = _liveUpdatesEnabled;
    return RiverPage(
      title: l10n.settings,
      showBack: false,
      child: ListenableBuilder(
        listenable: store,
        builder: (context, _) => _SettingsList(
          bottom: widget.bottom,
          children: [
            _GroupTitle(title: l10n.preferences),
            _Group(
              children: [
                _Row(
                  title: l10n.language,
                  leading: const Icon(Icons.language_rounded),
                  trailing: riverPopupButton(
                    context,
                    label: _languageLabel(l10n, store.language),
                    items: [
                      for (final mode in RiverLanguage.values)
                        prism.PopupMenuItem(
                          label: _languageLabel(l10n, mode),
                          checked: mode == store.language,
                          onPressed: () =>
                              _save(context, store.setLanguage(mode)),
                        ),
                    ],
                  ),
                ),
                _Row(
                  title: l10n.appearance,
                  leading: const Icon(Icons.contrast_rounded),
                  value: _appearanceLabel(l10n, store.appearance),
                  onPressed: () =>
                      pushSecondaryPage(context, _Appearance(store)),
                ),
                if (liveUpdatesEnabled != null)
                  _Row(
                    title: l10n.liveUpdates,
                    leading: const Icon(Icons.notifications_active_outlined),
                    value: liveUpdatesEnabled
                        ? l10n.liveUpdatesOn
                        : l10n.liveUpdatesOff,
                    onPressed: () => unawaited(_openLiveUpdatesSettings()),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            _GroupTitle(title: l10n.recordsSection),
            _Group(
              children: [
                _Row(
                  title: l10n.categories,
                  leading: const Icon(Icons.grid_view_rounded),
                  onPressed: () =>
                      pushSecondaryPage(context, CategoryManager(store: store)),
                ),
                _Row(
                  title: l10n.goals,
                  leading: const Icon(Icons.outlined_flag_rounded),
                  onPressed: () => pushSecondaryPage(
                    context,
                    RiverPage(
                      title: l10n.goals,
                      builder: (context) => GoalsPage(
                        store: store,
                        onEditEntry: (entry) => showRiverForm(
                          context,
                          EntryForm(
                            store: store,
                            date: entry.startedAt,
                            entry: entry,
                          ),
                        ),
                        bottom: 24,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            _GroupTitle(title: l10n.aboutSection),
            _Group(
              children: [
                _Row(
                  title: l10n.aboutApp,
                  leading: const Icon(Icons.info_outline_rounded),
                  value: 'v$appVersion',
                  onPressed: () =>
                      pushSecondaryPage(context, const AboutPage()),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

String _languageLabel(AppLocalizations l10n, RiverLanguage mode) =>
    switch (mode) {
      RiverLanguage.system => l10n.followSystem,
      RiverLanguage.simplifiedChinese => l10n.simplifiedChinese,
      RiverLanguage.english => l10n.english,
    };

String _appearanceLabel(AppLocalizations l10n, RiverAppearance mode) =>
    switch (mode) {
      RiverAppearance.system => l10n.followSystem,
      RiverAppearance.light => l10n.light,
      RiverAppearance.dark => l10n.dark,
    };

Future<void> _save(BuildContext context, Future<void> change) async {
  try {
    await change;
  } catch (error) {
    if (context.mounted) showSaveError(context, error);
  }
}

class _Appearance extends StatelessWidget {
  const _Appearance(this.store);
  final RiverStore store;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return RiverPage(
      title: l10n.appearance,
      child: ListenableBuilder(
        listenable: store,
        builder: (context, _) => _SettingsList(
          children: [
            RiverCard(
              padding: const EdgeInsets.all(20),
              child: Semantics(
                image: true,
                label: l10n.previewBrightness(Theme.of(context).brightness),
                child: ExcludeSemantics(
                  child: Center(
                    child: SizedBox(
                      width: 152,
                      height: 224,
                      child: ClipRSuperellipse(
                        key: const ValueKey('appearance-preview'),
                        borderRadius: prism.AppRadius.xl,
                        child: _MiniScene(
                          brightness: Theme.of(context).brightness,
                          color: store.themeColor,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),
            _GroupTitle(title: l10n.themeMode),
            _Group(
              children: [
                for (final mode in RiverAppearance.values)
                  _Row(
                    title: _appearanceLabel(l10n, mode),
                    leading: _Thumbnail(mode, store.themeColor),
                    selected: mode == store.appearance,
                    onPressed: () => _save(context, store.setAppearance(mode)),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            _GroupTitle(title: l10n.accentColor),
            RiverCard(
              padding: const EdgeInsets.all(10),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  const cell = RiverColorSwatch.size, minGap = 6.0;
                  final columns = math.max(
                    1,
                    ((constraints.maxWidth + minGap) / (cell + minGap)).floor(),
                  );
                  final gap = columns > 1
                      ? ((constraints.maxWidth - columns * cell) /
                                (columns - 1))
                            .floorToDouble()
                      : 0.0;
                  return Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      for (final color in RiverColor.values)
                        RiverColorSwatch(
                          key: ValueKey('theme-color-${color.name}'),
                          tint: color.tint(context),
                          label: l10n.accentColorLabel(l10n.colorName(color)),
                          selected: color == store.themeColor,
                          onPressed: () =>
                              _save(context, store.setThemeColor(color)),
                        ),
                    ],
                  );
                },
              ),
            ),
            const SizedBox(height: 24),
            _GroupTitle(title: l10n.liquidGlass),
            _Group(
              children: [
                for (final mode in RiverGlass.values)
                  _Row(
                    title: _glassLabel(l10n, mode),
                    selected: mode == store.glass,
                    onPressed: () => _save(context, store.setGlass(mode)),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

String _glassLabel(AppLocalizations l10n, RiverGlass mode) => switch (mode) {
  RiverGlass.none => l10n.glassOff,
  RiverGlass.standard => l10n.glassStandard,
  RiverGlass.ultra => l10n.glassUltra,
};

class _SettingsList extends StatelessWidget {
  const _SettingsList({required this.children, this.bottom = 24});
  final List<Widget> children;
  final double bottom;

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 560),
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          riverPageGutter(context),
          riverPageTopInset(context),
          riverPageGutter(context),
          bottom,
        ),
        children: children,
      ),
    ),
  );
}

class _GroupTitle extends StatelessWidget {
  const _GroupTitle({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
    child: Semantics(
      header: true,
      child: Text(
        title,
        style: riverHeading(context)
            ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
    ),
  );
}

class _Group extends StatelessWidget {
  const _Group({required this.children});
  final List<_Row> children;

  @override
  Widget build(BuildContext context) => RiverGroup(
    dividerIndent: children.first.leading == null ? 16 : 60,
    children: children,
  );
}

class _Row extends StatelessWidget {
  const _Row({
    required this.title,
    this.leading,
    this.value,
    this.selected,
    this.trailing,
    this.onPressed,
  });
  final String title;
  final Widget? leading;
  final String? value;
  final bool? selected;
  final Widget? trailing;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final compact = MediaQuery.textScalerOf(context).scale(16) > 22;
    final current = value == null
        ? null
        : Text(value!, style: riverMuted(context));
    return Semantics(
      selected: selected,
      child: prism.PressSurface(
        fill: riverCurrentSurfaceColor(context),
        shape: riverGroupRowShape(context),
        look: prism.PressLook.tint,
        onPressed: onPressed,
        child: prism.ListRow(
          minHeight: riverRowHeight,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          horizontalTitleGap: 12,
          leading: leading == null
              ? null
              : ExcludeSemantics(
                  child: SizedBox(width: 32, child: Center(child: leading)),
                ),
          title: Text(title, style: riverListTitle(context)),
          subtitle: compact ? current : null,
          trailing:
              trailing ??
              ExcludeSemantics(
                excluding: current == null || compact,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 8,
                  children: [
                    if (!compact && current != null) current,
                    if (selected == null)
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: colors.onSurfaceVariant,
                      )
                    else if (selected!)
                      Icon(Icons.check_rounded, size: 20, color: colors.primary)
                    else
                      const SizedBox(width: 20),
                  ],
                ),
              ),
        ),
      ),
    );
  }
}

class _Thumbnail extends StatelessWidget {
  const _Thumbnail(this.mode, this.color);
  final RiverAppearance mode;
  final RiverColor color;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 32,
    height: 28,
    child: switch (mode) {
      RiverAppearance.system => Row(
        children: [
          Expanded(
            child: _MiniScene(brightness: Brightness.light, color: color),
          ),
          const SizedBox(width: 2),
          Expanded(
            child: _MiniScene(brightness: Brightness.dark, color: color),
          ),
        ],
      ),
      RiverAppearance.light => _MiniScene(
        brightness: Brightness.light,
        color: color,
      ),
      RiverAppearance.dark => _MiniScene(
        brightness: Brightness.dark,
        color: color,
      ),
    },
  );
}

class _MiniScene extends StatelessWidget {
  const _MiniScene({required this.brightness, this.color = RiverColor.mint});
  final Brightness brightness;
  final RiverColor color;

  @override
  Widget build(BuildContext context) {
    final theme = riverTheme(brightness, color);
    final c = theme.colorScheme;
    Widget block(
      Color color,
      Widget child, {
      OutlinedBorder shape = prism.AppShape.md,
    }) => DecoratedBox(
      decoration: ShapeDecoration(color: color, shape: shape),
      child: child,
    );
    Widget line(double width, Color color, [double height = 5]) => block(
      color,
      SizedBox(width: width, height: height),
      shape: prism.AppShape.full,
    );
    return FittedBox(
      child: block(
        theme.scaffoldBackgroundColor,
        Padding(
          padding: const EdgeInsets.all(10),
          child: SizedBox(
            width: 132,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 7,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 3,
                    vertical: 3,
                  ),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: line(30, c.onSurface, 7),
                  ),
                ),
                block(
                  c.primaryContainer,
                  SizedBox(
                    height: 74,
                    child: Stack(
                      children: [
                        Positioned(
                          top: 13,
                          right: 17,
                          child: Icon(
                            Icons.terrain_rounded,
                            color: c.onPrimaryContainer.withValues(alpha: .35),
                            size: 44,
                          ),
                        ),
                        Positioned(
                          bottom: 10,
                          left: 18,
                          child: Icon(
                            Icons.waves_rounded,
                            color: c.primary,
                            size: 30,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                block(
                  c.surface,
                  Padding(
                    padding: const EdgeInsets.all(10),
                    child: Row(
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 5,
                          children: [
                            line(26, c.onSurfaceVariant, 3),
                            line(40, c.onSurface, 6),
                          ],
                        ),
                        const Spacer(),
                        block(
                          c.primary,
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            child: Icon(
                              Icons.play_arrow_rounded,
                              color: c.onPrimary,
                              size: 13,
                            ),
                          ),
                          shape: prism.AppShape.full,
                        ),
                      ],
                    ),
                  ),
                ),
                block(
                  c.surface,
                  Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 7,
                      children: [
                        line(36, c.onSurfaceVariant),
                        Row(
                          spacing: 5,
                          children: [
                            Icon(Icons.circle, color: c.primary, size: 8),
                            line(25, c.outlineVariant),
                            const Spacer(),
                            line(18, c.onSurfaceVariant),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                block(
                  c.surfaceContainerHighest,
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        Icon(Icons.waves_rounded, color: c.primary, size: 13),
                        Icon(
                          Icons.pie_chart_outline_rounded,
                          color: c.onSurfaceVariant,
                          size: 13,
                        ),
                        Icon(
                          Icons.tune_rounded,
                          color: c.onSurfaceVariant,
                          size: 13,
                        ),
                      ],
                    ),
                  ),
                  shape: prism.AppShape.full,
                ),
              ],
            ),
          ),
        ),
        shape: prism.AppShape.xl,
      ),
    );
  }
}
