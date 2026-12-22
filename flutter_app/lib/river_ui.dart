import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:prism_ui/card_surface.dart' as prism show PressLook;
import 'package:prism_ui/hct/hct.dart' as prism;
import 'package:prism_ui/l10n.dart' as prism;
import 'package:prism_ui/inherited.dart' as prism;
import 'package:prism_ui/item_position.dart' as prism;
import 'package:prism_ui/list_row.dart' as prism;
import 'package:prism_ui/liquid_glass.dart' as prism;
import 'package:prism_ui/metrics.dart' as prism;
import 'package:prism_ui/motion.dart' as prism;
import 'package:prism_ui/navigation_dock.dart' as prism show ElasticPress;
import 'package:prism_ui/popup.dart' as prism;
import 'package:prism_ui/press_surface.dart' as prism;
import 'package:prism_ui/scaffold.dart' as prism;
import 'package:prism_ui/segmented_control.dart' as prism;
import 'package:prism_ui/shape.dart' as prism;
import 'package:prism_ui/sheet_header.dart' as prism;
import 'package:prism_ui/surface.dart' as prism;
import 'package:prism_ui/theme_data.dart' as prism;
import 'package:prism_ui/typography.dart' as prism;

import 'app_localizations.dart';
import 'river_model.dart';

/// Shared smooth spring curve for state transitions across the app.
final Curve riverSpringCurve = prism.SpringCurve(
  SpringDescription.withDurationAndBounce(
    duration: const Duration(milliseconds: 480),
    bounce: 0.08,
  ),
  seconds: 0.48,
);

/// Grouped list and form rows share one row height.
const riverRowHeight = 48.0;

Color riverTone(BuildContext context, int light, int dark) =>
    riverToneOf(Theme.of(context).brightness, light, dark);

Color riverToneOf(Brightness brightness, int light, int dark) =>
    Color(0xff000000 | (brightness == Brightness.dark ? dark : light));

extension RiverColorTheme on RiverColor {
  Color tint(BuildContext context) => tintOf(Theme.of(context).brightness);

  Color tintOf(Brightness brightness) {
    final (light, dark) = switch (this) {
      RiverColor.blue => (0x2166AD, 0x8DCBFF),
      RiverColor.purple => (0x7951B0, 0xCBB0FF),
      RiverColor.peach => (0xA0521D, 0xFFBD88),
      RiverColor.mint => (0x087568, 0x65DCC3),
      RiverColor.pink => (0xAD416A, 0xFFABCE),
      RiverColor.green => (0x457322, 0xB9DE85),
      RiverColor.indigo => (0x4F59B8, 0xB1C1FF),
      RiverColor.red => (0xB33E43, 0xFFAAA9),
      RiverColor.amber => (0x8B6010, 0xF8CF78),
      RiverColor.teal => (0x0B7184, 0x7CDCE8),
    };
    return riverToneOf(brightness, light, dark);
  }
}

extension GoalColor on Goal {
  Color tint(BuildContext context) => customRgb == null
      ? color.tint(context)
      : Color(0xff000000 | (customRgb! & 0xffffff));
}

Widget riverColorDot(Color color, {double size = 8}) => ExcludeSemantics(
  child: SizedBox.square(
    dimension: size,
    child: DecoratedBox(
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    ),
  ),
);

class RiverColorSwatch extends StatelessWidget {
  const RiverColorSwatch({
    super.key,
    required this.tint,
    required this.label,
    required this.selected,
    required this.onPressed,
  });
  static const double size = 44, dot = 32;
  final Color tint;
  final String label;
  final bool selected;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final check = tint.computeLuminance() > .5
        ? const Color(0xFF000000)
        : const Color(0xFFFFFFFF);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: SizedBox.square(
        dimension: size,
        child: prism.PressSurface(
          fill: Colors.transparent,
          shape: prism.AppShape.circle,
          ringStandsOff: selected,
          selected: selected,
          childFills: true,
          tapTarget: const Size(48, 48),
          onPressed: onPressed,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (selected)
                DecoratedBox(
                  decoration: ShapeDecoration(
                    shape: prism.AppShape.circle.copyWith(
                      side: BorderSide(color: tint, width: 2.5),
                    ),
                  ),
                  child: const SizedBox.expand(),
                ),
              SizedBox.square(
                dimension: dot,
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    color: tint,
                    shape: prism.AppShape.circle,
                  ),
                ),
              ),
              if (selected) Icon(Icons.check_rounded, size: 18, color: check),
            ],
          ),
        ),
      ),
    );
  }
}

ThemeData riverTheme(
  Brightness brightness, [
  RiverColor themeColor = RiverColor.mint,
]) {
  final night = brightness == Brightness.dark;
  Color tone(int light, int dark) => riverToneOf(brightness, light, dark);
  final page = tone(0xF5FAFC, 0x101F2B);
  final surface = tone(0xFFFFFF, 0x192D3B);
  final primary = themeColor.tintOf(brightness);
  final colors =
      ColorScheme.fromSeed(seedColor: primary, brightness: brightness).copyWith(
        primary: primary,
        // A quiet tint of the chosen color, so container roles follow the theme.
        primaryContainer: Color.alphaBlend(
          primary.withValues(alpha: .14),
          surface,
        ),
        onPrimaryContainer: Color.lerp(
          primary,
          night ? const Color(0xFFFFFFFF) : const Color(0xFF000000),
          .15,
        ),
        surface: surface,
        onSurface: tone(0x193448, 0xEEF7FB),
        onSurfaceVariant: tone(0x536B7C, 0xB7CBD7),
        surfaceContainerLow: page,
        surfaceContainerHighest: tone(0xE8F1F5, 0x243E4D),
        outlineVariant: tone(0xD6E5EC, 0x3B586B),
        error: tone(0xB33E43, 0xFFAAA9),
      );
  return ThemeData(
    colorScheme: colors,
    scaffoldBackgroundColor: page,
    appBarTheme: AppBarTheme(
      backgroundColor: page,
      foregroundColor: colors.onSurface,
      scrolledUnderElevation: 0,
      systemOverlayStyle: night
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
    ),
    dividerTheme: DividerThemeData(color: colors.outlineVariant),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colors.surfaceContainerLow,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
    ),
  );
}

IconData categoryIcon(String symbol) => switch (symbol) {
  'laptopcomputer' => CupertinoIcons.device_laptop,
  'book.closed' || 'book' => CupertinoIcons.book,
  'leaf' => Icons.eco_outlined,
  'moon.zzz' => CupertinoIcons.moon_zzz,
  'gamecontroller' => CupertinoIcons.game_controller,
  'figure.run' => Icons.directions_run,
  'person.2' => CupertinoIcons.person_2,
  'fork.knife' => Icons.restaurant,
  'tram.fill' => Icons.tram_outlined,
  'house' => CupertinoIcons.house,
  'briefcase' => CupertinoIcons.briefcase,
  'heart' => CupertinoIcons.heart,
  'paintbrush' => CupertinoIcons.paintbrush,
  'figure.walk' => Icons.directions_walk,
  'music.note' => CupertinoIcons.music_note,
  _ => CupertinoIcons.square_grid_2x2,
};

Widget categoryMark(
  BuildContext context,
  ActivityCategory category, {
  bool running = false,
}) {
  final tint = category.color.tint(context);
  return ExcludeSemantics(
    child: Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: tint.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(15),
        border: running
            ? Border.all(
                color: Theme.of(context).colorScheme.primary
                    .withValues(alpha: .55),
                width: 1.5,
              )
            : null,
      ),
      child: Icon(categoryIcon(category.symbol), color: tint, size: 22),
    ),
  );
}

TextStyle? riverHeading(BuildContext context, {bool page = false}) {
  final theme = Theme.of(context);
  return (page ? theme.textTheme.headlineLarge : theme.textTheme.titleMedium)
      ?.copyWith(
        color: theme.colorScheme.onSurface,
        fontWeight: FontWeight.w700,
      );
}

TextStyle riverReadout(BuildContext context, double size) => TextStyle(
  color: Theme.of(context).colorScheme.onSurface,
  fontSize: size,
  fontWeight: FontWeight.w700,
  fontFeatures: const [FontFeature.tabularFigures()],
  height: 1.15,
);

TextStyle? riverMuted(BuildContext context) =>
    Theme.of(context).textTheme.bodyMedium
        ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);

Widget riverPopupButton(
  BuildContext context, {
  required String label,
  required List<prism.PopupMenuItem> items,
}) => prism.PopupAnchor(
  bare: true,
  targetBuilder: (open) => prism.PressSurface(
    fill: Colors.transparent,
    shape: prism.AppShape.full,
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
    minimum: const BoxConstraints(minHeight: 48),
    onPressed: open,
    child: Text('$label ▾', style: riverMuted(context)),
  ),
  popupBuilder: (_) => prism.PopupMenu(items: items),
);

/// Prism's own list roles: 17 regular for the title, 15 for its subtitle.
TextStyle riverListTitle(BuildContext context) => prism.AppTextStyle.body
    .of(context)
    .copyWith(color: Theme.of(context).colorScheme.onSurface);

TextStyle riverListSubtitle(BuildContext context) => prism
    .AppTextStyle
    .subheadline
    .of(context)
    .copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);

class RiverPage extends StatelessWidget {
  const RiverPage({
    super.key,
    required this.title,
    this.showBack = true,
    this.actions = const [],
    this.child,
    this.builder,
  }) : assert((child == null) != (builder == null));

  final String title;
  final bool showBack;
  final List<Widget> actions;
  final Widget? child;
  final WidgetBuilder? builder;

  @override
  Widget build(BuildContext context) => Scaffold(
    resizeToAvoidBottomInset: false,
    body: prism.PrismScaffold(
      // The title and its round controls float over the page on a fading
      // scrim, so content scrolls under them instead of stopping at a bar.
      bar: PreferredSize(
        preferredSize: const Size.fromHeight(prism.pageToolbarHeight),
        child: prism.FloatingHeader(
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          child: prism.AppBar(
            leading: showBack
                ? Center(
                    child: riverRoundButton(
                      context,
                      icon: Icons.arrow_back_rounded,
                      label: MaterialLocalizations.of(context)
                          .backButtonTooltip,
                      onPressed: () => Navigator.maybePop(context),
                    ),
                  )
                : null,
            title: Text(title),
            titleTextStyle: riverHeading(context, page: true),
            actions: actions,
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: builder != null ? Builder(builder: builder!) : child!,
      ),
    ),
  );
}

/// Where a page's scroll starts, clear of the floating title bar.
double riverPageTopInset(BuildContext context) =>
    MediaQuery.paddingOf(context).top + 12;

class RiverCard extends StatelessWidget {
  const RiverCard({
    super.key,
    this.padding = EdgeInsets.zero,
    required this.child,
  });

  final EdgeInsetsGeometry padding;
  final Widget child;

  static const radius = prism.AppCorner.xxl;
  static const shape = prism.AppShape.xxl;

  @override
  Widget build(BuildContext context) {
    final level = prism.SurfaceScope.of(context).next;
    // A sheet starts at the page surface, so its cards take the form step.
    final inSheet = prism.SheetProvider.of(context) != null;
    // Cards stay flat, as Prism's are: the surface step and the gaps between
    // cards carry the hierarchy. Shadows belong to floating layers only.
    return prism.Surface(
      color: inSheet
          ? riverSheetCardColor(context)
          : riverSurfaceColor(context, level),
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: prism.SurfaceScope(
        level: level,
        child: Material(
          type: MaterialType.transparency,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// The app's three surface roles, independent of Prism's seeded defaults.
Color riverSurfaceColor(BuildContext context, prism.SurfaceLevel level) {
  final colors = Theme.of(context).colorScheme;
  return switch (level) {
    prism.SurfaceLevel.page => Theme.of(context).scaffoldBackgroundColor,
    prism.SurfaceLevel.card => colors.surface,
    prism.SurfaceLevel.block ||
    prism.SurfaceLevel.inset => colors.surfaceContainerHighest,
  };
}

Color riverCurrentSurfaceColor(BuildContext context) =>
    riverSurfaceColor(context, prism.SurfaceScope.of(context));

/// A card in a sheet sits one step above the sheet's page surface: white on
/// the light page, the block tone on the dark sheet, which starts at card level.
Color riverSheetCardColor(BuildContext context) {
  final colors = Theme.of(context).colorScheme;
  return colors.brightness == Brightness.dark
      ? colors.surfaceContainerHighest
      : colors.surface;
}

class RiverGroup extends StatelessWidget {
  const RiverGroup({
    super.key,
    required this.children,
    this.dividerIndent = 16,
  });

  final List<Widget> children;
  final double dividerIndent;

  @override
  Widget build(BuildContext context) => RiverCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, child) in children.indexed) ...[
          if (index != 0)
            Divider(
              height: 1,
              indent: dividerIndent,
              endIndent: 16,
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
          prism.ItemPositionProvider(
            position: prism.ItemPosition.get(index, children.length),
            child: child,
          ),
        ],
      ],
    ),
  );
}

/// The row's fill and press follow the group card: only the first and last
/// rows round the outer corners.
OutlinedBorder riverGroupRowShape(
  BuildContext context, {
  bool hasFollowingContent = false,
}) {
  final position = prism.ItemPositionProvider.of(context)?.position;
  if (position == null) return RiverCard.shape;
  final top =
      position == prism.ItemPosition.start ||
          position == prism.ItemPosition.startAndEnd
      ? RiverCard.radius
      : 0.0;
  final bottom =
      !hasFollowingContent &&
          (position == prism.ItemPosition.end ||
              position == prism.ItemPosition.startAndEnd)
      ? RiverCard.radius
      : 0.0;
  return prism.AppShape.vertical(top: top, bottom: bottom);
}

/// A 48 round control on Prism's glass, or a solid circle without it.
Widget riverRoundButton(
  BuildContext context, {
  IconData? icon,
  Widget? child,
  required String label,
  required VoidCallback? onPressed,
  bool prominent = false,
}) {
  final colors = prism.Theme.of(context).colorScheme;
  final enabled = onPressed != null;
  final foreground = prominent && enabled
      ? colors.onPrimary
      : (enabled ? colors.onSurface : colors.onSurfaceVariant);
  final control = RiverGlassButton(
    glassStyle: prominent && enabled
        ? prism.LiquidGlassStyle.tinted(colors, colors.primary)
        : prism.LiquidGlassStyle.regular(colors),
    fill: prominent && enabled ? colors.primary : colors.surface,
    foreground: foreground,
    minimum: const BoxConstraints.tightFor(width: 48, height: 48),
    onPressed: onPressed,
    child: child ?? Icon(icon, size: 24),
  );
  return Tooltip(
    message: label,
    child: Semantics(
      button: true,
      label: label,
      enabled: enabled,
      child: control,
    ),
  );
}

class RiverGlassButton extends StatefulWidget {
  const RiverGlassButton({
    super.key,
    required this.glassStyle,
    required this.fill,
    this.foreground,
    this.radius = prism.AppCorner.full,
    this.padding = EdgeInsets.zero,
    required this.minimum,
    required this.onPressed,
    required this.child,
  });

  final prism.LiquidGlassStyle? glassStyle;
  final Color fill;
  final Color? foreground;
  final double radius;
  final EdgeInsets padding;
  final BoxConstraints minimum;
  final VoidCallback? onPressed;
  final Widget child;

  @override
  State<RiverGlassButton> createState() => _RiverGlassButtonState();
}

class _RiverGlassButtonState extends State<RiverGlassButton> {
  final _states = WidgetStatesController();
  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    _states.addListener(_syncPress);
  }

  void _syncPress() {
    final pressed = _states.value.contains(WidgetState.pressed);
    if (pressed == _pressed) return;
    // PressSurface can clear its pressed state while rebuilding.
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _syncPress();
      });
      return;
    }
    setState(() => _pressed = pressed);
  }

  @override
  void dispose() {
    _states.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = prism.LiquidGlassScope.of(context) ? widget.glassStyle : null;
    final elastic = style != null && !MediaQuery.disableAnimationsOf(context);
    final button = prism.PressSurface(
      fill: style == null ? widget.fill : Colors.transparent,
      foreground: widget.foreground,
      shape: prism.AppShape.all(widget.radius),
      look: elastic ? prism.PressLook.none : prism.PressLook.tint,
      minimum: widget.minimum,
      padding: widget.padding,
      statesController: _states,
      onPressed: widget.onPressed,
      child: widget.child,
    );
    if (style == null) return button;
    final animate = elastic && widget.onPressed != null;
    return prism.ElasticPress(
      enabled: animate,
      child: prism.LiquidGlass(
        style: style,
        borderRadius: prism.AppRadius.all(widget.radius),
        pressed: animate && _pressed,
        child: button,
      ),
    );
  }
}

/// Prism's segmented control, laid on a glass pill when glass is on.
class RiverSegmentedControl<T> extends StatelessWidget {
  const RiverSegmentedControl({
    super.key,
    required this.segments,
    required this.value,
    required this.onChanged,
  });

  final List<(T, String)> segments;
  final T value;
  final ValueChanged<T> onChanged;

  static const _height = 44.0;
  static const _inset = 4.0;
  static const _travelMs = 400;
  static final _travel = prism.SpringCurve(
    SpringDescription.withDurationAndBounce(
      duration: const Duration(milliseconds: _travelMs),
      bounce: 0.15,
    ),
    seconds: _travelMs / 1000,
  );

  @override
  Widget build(BuildContext context) {
    if (!prism.LiquidGlassScope.of(context)) {
      return prism.SegmentedControl(
        segments: segments,
        value: value,
        onChanged: onChanged,
      );
    }
    final colors = prism.Theme.of(context).colorScheme;
    final index = segments.indexWhere((segment) => segment.$1 == value);
    final animate = !MediaQuery.disableAnimationsOf(context);
    final duration = Duration(milliseconds: animate ? _travelMs : 0);
    // The dock's selected platter, so a selection reads the same everywhere.
    final secondary = prism.Hct.fromInt(colors.secondary.toARGB32());
    final platter = Color(
      prism.Hct.from(
        secondary.hue,
        secondary.chroma,
        colors.brightness == Brightness.dark ? 4.0 : 90.0,
      ).toInt(),
    ).withValues(alpha: 0.85);
    return prism.ElasticPress(
      enabled: animate,
      child: prism.LiquidGlass(
        style: prism.LiquidGlassStyle.pill(colors),
        borderRadius: prism.AppRadius.full,
        child: SizedBox(
          height: _height,
          child: Padding(
            padding: const EdgeInsets.all(_inset),
            child: ClipRRect(
              borderRadius: prism.AppRadius.full,
              child: Stack(
                children: [
                  if (index >= 0)
                    AnimatedAlign(
                      duration: duration,
                      curve: _travel,
                      alignment: AlignmentDirectional(
                        segments.length == 1
                            ? 0
                            : index * 2 / (segments.length - 1) - 1,
                        0,
                      ),
                      child: FractionallySizedBox(
                        widthFactor: 1 / segments.length,
                        heightFactor: 1,
                        child: DecoratedBox(
                          decoration: ShapeDecoration(
                            color: platter,
                            shape: prism.AppShape.full,
                          ),
                        ),
                      ),
                    ),
                  Row(
                    children: [
                      for (final (option, label) in segments)
                        Expanded(
                          child: prism.PressSurface(
                            fill: const Color(0x00000000),
                            shape: prism.AppShape.full,
                            look: option == value
                                ? prism.PressLook.none
                                : prism.PressLook.ink,
                            ringStandsOff: option == value,
                            selected: option == value,
                            childFills: true,
                            // A null onPressed would unfocus the selected one.
                            onPressed: option == value
                                ? () {}
                                : () => onChanged(option),
                            child: Center(
                              child: AnimatedDefaultTextStyle(
                                duration: duration,
                                style: prism.AppTextStyle.subheadline
                                    .of(context, emphasized: option == value)
                                    .copyWith(
                                      color: option == value
                                          ? colors.primary
                                          : colors.onSurfaceVariant,
                                    ),
                                child: Text(
                                  label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Widget entryTile(
  BuildContext context,
  RiverStore store,
  TimeEntry entry,
  TimeSpan span,
  VoidCallback onTap,
) {
  final category = store.categoryFor(entry);
  final subcategory = store.subcategories
      .where((s) => s.id == entry.subcategoryId)
      .firstOrNull;
  final goal = store.goalFor(entry);
  final l10n = AppLocalizations.of(context);
  final colors = Theme.of(context).colorScheme;
  final end = entry.endedAt;
  final label = subcategory == null
      ? l10n.category(category)
      : '${l10n.category(category)} · ${l10n.subcategory(subcategory)}';
  final time = end == null
      ? l10n.runningStartedAt(entry.startedAt)
      : l10n.entryDates(entry.startedAt, end);
  final duration = end == null
      ? RiverElapsed(seconds: (now) => span.seconds(entry, runningAt: now))
      : Text(
          l10n.duration(span.seconds(entry)),
          style: riverListSubtitle(context).copyWith(
            fontWeight: FontWeight.w600,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        );
  final adaptive = MediaQuery.textScalerOf(context).scale(15) > 22;
  return prism.PressSurface(
    fill: const Color(0x00000000),
    shape: prism.AppShape.lg,
    padding: EdgeInsets.zero,
    onPressed: onTap,
    child: prism.ListRow(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      leading: categoryMark(context, category, running: end == null),
      title: Text(
        label,
        style: riverListTitle(context),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            time,
            style: riverListSubtitle(context).copyWith(
              color: end == null ? colors.primary : colors.onSurfaceVariant,
            ),
          ),
          if (goal != null)
            Row(
              spacing: 6,
              children: [
                riverColorDot(goal.tint(context)),
                Flexible(
                  child: Text(
                    goal.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: riverListSubtitle(context),
                  ),
                ),
              ],
            ),
          if (adaptive) duration,
        ],
      ),
      trailing: adaptive
          ? const Icon(CupertinoIcons.chevron_right, size: 13)
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // A long category title leaves the duration little room.
                Flexible(
                  child: DefaultTextStyle.merge(
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    child: duration,
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(CupertinoIcons.chevron_right, size: 13),
              ],
            ),
    ),
  );
}

Widget riverRecordSliver(
  BuildContext context, {
  required RiverStore store,
  required List<TimeEntry> entries,
  required TimeSpan? span,
  required ValueChanged<TimeEntry> onEdit,
}) => DecoratedSliver(
  decoration: ShapeDecoration(
    shape: RiverCard.shape,
    color: Theme.of(context).colorScheme.surface,
  ),
  sliver: SliverPadding(
    padding: const EdgeInsets.all(12),
    sliver: SliverList.separated(
      itemCount: entries.length,
      separatorBuilder: (_, _) => const Divider(height: 1, indent: 56),
      itemBuilder: (context, index) {
        final entry = entries[index];
        return entryTile(
          context,
          store,
          entry,
          span ?? TimeSpan(entry.startedAt, entry.endedAt!),
          () => onEdit(entry),
        );
      },
    ),
  ),
);

/// The app's actions, on Prism's press fill and ink.
Widget riverButton(
  BuildContext context, {
  required String label,
  IconData? icon,
  required VoidCallback? onPressed,
  bool tonal = false,
  bool glass = false,
  bool expand = false,
  double minHeight = 48,
}) {
  final colors = Theme.of(context).colorScheme;
  final enabled = onPressed != null;
  final useGlass = glass && enabled && prism.LiquidGlassScope.of(context);
  final foreground = enabled
      ? (tonal
            ? (useGlass ? colors.onSurface : colors.onPrimaryContainer)
            : colors.onPrimary)
      : colors.onSurfaceVariant;
  final fill = enabled
      ? (tonal ? colors.primaryContainer : colors.primary)
      : colors.surfaceContainerHighest;
  final padding = const EdgeInsets.symmetric(horizontal: 18, vertical: 10);
  final minimum = BoxConstraints(
    minWidth: expand ? double.infinity : 0,
    minHeight: minHeight,
  );
  final content = Row(
    mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
    mainAxisAlignment: MainAxisAlignment.center,
    spacing: 8,
    children: [
      if (icon != null) ExcludeSemantics(child: Icon(icon, size: 17)),
      Flexible(
        child: Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: foreground,
            fontSize: 16,
            fontWeight: FontWeight.w600,
            height: 1.15,
          ),
        ),
      ),
    ],
  );
  if (!useGlass) {
    return prism.PressSurface(
      fill: fill,
      shape: prism.AppShape.full,
      foreground: foreground,
      padding: padding,
      minimum: minimum,
      onPressed: onPressed,
      child: content,
    );
  }
  final scheme = prism.Theme.of(context).colorScheme;
  final tint = colors.brightness == Brightness.light
      ? Color.lerp(colors.primary, Colors.black, .20)!
      : colors.primary;
  return RiverGlassButton(
    glassStyle: tonal
        ? prism.LiquidGlassStyle.regular(scheme)
        : prism.LiquidGlassStyle.tinted(scheme, tint),
    fill: fill,
    foreground: foreground,
    padding: padding,
    minimum: minimum,
    onPressed: onPressed,
    child: content,
  );
}

/// Ticks a clock that is still running, only while it is on screen.
class RiverElapsed extends StatefulWidget {
  const RiverElapsed({super.key, required this.seconds, this.style});

  final double Function(DateTime now) seconds;
  final TextStyle? style;

  @override
  State<RiverElapsed> createState() => _RiverElapsedState();
}

class _RiverElapsedState extends State<RiverElapsed> {
  Timer? _ticker;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (TickerMode.valuesOf(context).enabled) {
      _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    } else {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final seconds = widget.seconds(DateTime.now());
    final l10n = AppLocalizations.of(context);
    return Text(
      timerLabel(seconds),
      semanticsLabel: l10n.elapsed(duration: l10n.duration(seconds)),
      style:
          widget.style ??
          TextStyle(
            color: Theme.of(context).colorScheme.primary,
            fontFeatures: const [FontFeature.tabularFigures()],
            fontWeight: FontWeight.w600,
          ),
    );
  }
}

bool wideLayout(BuildContext context, double width) =>
    width >= 700 && MediaQuery.textScalerOf(context).scale(16) <= 24;

double riverPageGutter(BuildContext context) =>
    wideLayout(context, MediaQuery.sizeOf(context).width) ? 24 : 16;

void showSaveError(BuildContext context, Object error) {
  final l10n = AppLocalizations.of(context);
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        error is RiverInputError
            ? l10n.riverError(error)
            : l10n.riverError(
                const RiverInputError(RiverErrorCode.saveFailed),
              ),
      ),
    ),
  );
}

class RiverExpansion extends StatefulWidget {
  const RiverExpansion({super.key, required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  State<RiverExpansion> createState() => _RiverExpansionState();
}

class _RiverExpansionState extends State<RiverExpansion> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    const motion = Duration(milliseconds: 240);
    final content = _open
        ? Padding(padding: const EdgeInsets.only(top: 4), child: widget.child)
        : const SizedBox(width: double.infinity);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          expanded: _open,
          child: prism.PressSurface(
            fill: Theme.of(context).colorScheme.surfaceContainerHighest,
            shape: prism.AppShape.md,
            onPressed: () => setState(() => _open = !_open),
            child: prism.ListRow(
              minHeight: 48,
              title: Text(widget.label, style: riverHeading(context)),
              trailing: AnimatedRotation(
                turns: _open ? .5 : 0,
                duration: reduce ? Duration.zero : motion,
                curve: Curves.easeOutCubic,
                child: const Icon(CupertinoIcons.chevron_down, size: 14),
              ),
            ),
          ),
        ),
        if (reduce)
          content
        else
          AnimatedSize(
            duration: motion,
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: content,
          ),
      ],
    );
  }
}

class RiverUiLocalizations
    extends LocalizationsDelegate<prism.UiLocalizations> {
  const RiverUiLocalizations();

  static const delegate = RiverUiLocalizations();
  @override
  // Prism needs a delegate for any locale; English and Chinese are translated.
  bool isSupported(Locale locale) => true;
  @override
  Future<prism.UiLocalizations> load(Locale locale) =>
      SynchronousFuture(_RiverUi(locale.languageCode == 'zh'));
  @override
  bool shouldReload(RiverUiLocalizations old) => false;
}

class _RiverUi implements prism.UiLocalizations {
  const _RiverUi(this.zh);
  final bool zh;

  @override
  String get back => zh ? '返回' : 'Back';
  @override
  String get cancel => zh ? '取消' : 'Cancel';
  @override
  String get clearSearch => zh ? '清除搜索' : 'Clear search';
  @override
  String get close => zh ? '关闭' : 'Close';
  @override
  String get copy => zh ? '复制' : 'Copy';
  @override
  String get cut => zh ? '剪切' : 'Cut';
  @override
  String get dialog => zh ? '对话框' : 'Dialog';
  @override
  String get hidePassword => zh ? '隐藏密码' : 'Hide password';
  @override
  String get more => zh ? '更多' : 'More';
  @override
  String get noSearchResults => zh ? '没有搜索结果' : 'No results';
  @override
  String get paste => zh ? '粘贴' : 'Paste';
  @override
  String get reset => zh ? '重置' : 'Reset';
  @override
  String get search => zh ? '搜索' : 'Search';
  @override
  String get select => zh ? '选择' : 'Select';
  @override
  String get selectAll => zh ? '全选' : 'Select all';
  @override
  String get showLess => zh ? '收起' : 'Show less';
  @override
  String get showMore => zh ? '展开' : 'Show more';
  @override
  String get showPassword => zh ? '显示密码' : 'Show password';
  @override
  String get sort => zh ? '排序' : 'Sort';
  @override
  String get submit => zh ? '提交' : 'Submit';
}
