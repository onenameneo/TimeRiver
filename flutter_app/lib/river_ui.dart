import 'dart:async';

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:prism_ui/card.dart' as prism;
import 'package:prism_ui/l10n.dart' as prism;
import 'package:prism_ui/list_row.dart' as prism;
import 'package:prism_ui/liquid_glass.dart' as prism;
import 'package:prism_ui/metrics.dart' as prism;
import 'package:prism_ui/press_surface.dart' as prism;
import 'package:prism_ui/scaffold.dart' as prism;
import 'package:prism_ui/shape.dart' as prism;
import 'package:prism_ui/surface.dart' as prism;
import 'package:prism_ui/theme_data.dart' as prism;

import 'river_model.dart';

Color riverTone(BuildContext context, int light, int dark) => Color(
  0xff000000 | (Theme.of(context).brightness == Brightness.dark ? dark : light),
);

extension RiverColorTheme on RiverColor {
  Color tint(BuildContext context) {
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
    return riverTone(context, light, dark);
  }

  Color chartTint(BuildContext context) {
    final (light, dark) = switch (this) {
      RiverColor.blue => (0x3898E0, 0x69BBF5),
      RiverColor.purple => (0x9569D5, 0xB593F0),
      RiverColor.peach => (0xEB9749, 0xF6B16E),
      RiverColor.mint => (0x24AE91, 0x58D2B5),
      RiverColor.pink => (0xDB6898, 0xF095BA),
      RiverColor.green => (0x85B845, 0xA9D56B),
      RiverColor.indigo => (0x727DDD, 0x9DAAF5),
      RiverColor.red => (0xDC6966, 0xF0938F),
      RiverColor.amber => (0xD9A22E, 0xEFBE5B),
      RiverColor.teal => (0x26A6B8, 0x62CCDA),
    };
    return riverTone(context, light, dark);
  }

  String get label =>
      const ['蓝色', '紫色', '暖橙', '薄荷', '粉色', '草绿', '靛蓝', '红色', '琥珀', '青色'][index];
}

ThemeData riverTheme(Brightness brightness) {
  final night = brightness == Brightness.dark;
  Color tone(int light, int dark) => Color(0xff000000 | (night ? dark : light));
  final page = tone(0xF5FAFC, 0x101F2B);
  final colors =
      ColorScheme.fromSeed(
        seedColor: const Color(0xff087568),
        brightness: brightness,
      ).copyWith(
        primary: tone(0x087568, 0x65DCC3),
        onPrimary: tone(0xFFFFFF, 0x092E2A),
        primaryContainer: tone(0xDCF4ED, 0x173F3A),
        onPrimaryContainer: tone(0x086457, 0x8AE8D2),
        surface: tone(0xFFFFFF, 0x192D3B),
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
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colors.surface,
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

class RiverPage extends StatelessWidget {
  const RiverPage({
    super.key,
    required this.title,
    this.actions = const [],
    required this.child,
  });

  final String title;
  final List<Widget> actions;
  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
    resizeToAvoidBottomInset: false,
    body: prism.PrismScaffold(
      bar: PreferredSize(
        preferredSize: const Size.fromHeight(prism.pageToolbarHeight),
        child: ColoredBox(
          color: Theme.of(context).scaffoldBackgroundColor,
          child: prism.AppBar(
            leading: Center(
              child: riverIconButton(
                context,
                icon: Icons.arrow_back_rounded,
                label: MaterialLocalizations.of(context).backButtonTooltip,
                onPressed: () => Navigator.maybePop(context),
              ),
            ),
            title: Text(title),
            actions: actions,
          ),
        ),
      ),
      body: SafeArea(child: child),
    ),
  );
}

Widget riverIconButton(
  BuildContext context, {
  required IconData icon,
  required String label,
  required VoidCallback onPressed,
}) {
  final colors = Theme.of(context).colorScheme;
  return Tooltip(
    message: label,
    child: prism.PressSurface(
      fill: colors.surface,
      foreground: colors.onSurface,
      shape: prism.AppShape.full,
      minimum: const BoxConstraints.tightFor(width: 48, height: 48),
      onPressed: onPressed,
      child: Icon(icon, size: 20),
    ),
  );
}

Widget riverGlass(
  BuildContext context, {
  required Widget child,
  double radius = 30,
}) {
  final rounding = prism.AppRadius.all(radius);
  if (!prism.LiquidGlassScope.of(context)) {
    return prism.Surface(
      color: Theme.of(context).colorScheme.surface,
      shape: prism.AppShape.all(radius),
      child: child,
    );
  }
  return prism.LiquidGlass(
    style: prism.LiquidGlassStyle.regular(prism.Theme.of(context).colorScheme),
    borderRadius: rounding,
    child: child,
  );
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
  final colors = Theme.of(context).colorScheme;
  final end = entry.endedAt;
  final label = subcategory == null
      ? category.title
      : '${category.title} · ${subcategory.title}';
  final time = end == null
      ? '正在计时 · ${clockTime(entry.startedAt)} 开始'
      : entryDates(entry, end);
  final duration = end == null
      ? RiverElapsed(seconds: (now) => span.seconds(entry, runningAt: now))
      : Text(
          durationLabel(span.seconds(entry)),
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        );
  final adaptive = MediaQuery.textScalerOf(context).scale(14) > 21;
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
        style: const TextStyle(fontWeight: FontWeight.w600),
        maxLines: 2,
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            time,
            style: TextStyle(
              color: end == null ? colors.primary : colors.onSurfaceVariant,
            ),
          ),
          if (goal != null)
            Text(goal.title, style: TextStyle(color: goal.color.tint(context))),
          if (adaptive) duration,
        ],
      ),
      trailing: adaptive
          ? const Icon(CupertinoIcons.chevron_right, size: 13)
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                duration,
                const SizedBox(width: 6),
                const Icon(CupertinoIcons.chevron_right, size: 13),
              ],
            ),
    ),
  );
}

/// The app's actions, on Prism's press fill and ink.
Widget riverButton(
  BuildContext context, {
  required String label,
  IconData? icon,
  required VoidCallback? onPressed,
  bool tonal = false,
  double minHeight = 48,
}) {
  final colors = Theme.of(context).colorScheme;
  final enabled = onPressed != null;
  final foreground = enabled
      ? (tonal ? colors.onPrimaryContainer : colors.onPrimary)
      : colors.onSurfaceVariant;
  return prism.PressSurface(
    fill: enabled
        ? (tonal ? colors.primaryContainer : colors.primary)
        : colors.surfaceContainerHighest,
    shape: prism.AppShape.full,
    foreground: foreground,
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
    minimum: BoxConstraints(minHeight: minHeight),
    onPressed: onPressed,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        if (icon != null) Icon(icon, size: 17),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600, height: 1.15),
        ),
      ],
    ),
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
    return Text(
      timerLabel(seconds),
      semanticsLabel: '已进行 ${durationLabel(seconds)}',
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

void showSaveError(BuildContext context, Object error) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(error is RiverInputError ? error.message : '未能保存，请重试。'),
    ),
  );
}

/// A folding section on Prism's card and press, for lists that are not slivers.
class RiverExpansion extends StatefulWidget {
  const RiverExpansion({
    super.key,
    required this.label,
    this.leading,
    this.initiallyExpanded = false,
    required this.child,
  });

  final String label;
  final Widget? leading;
  final bool initiallyExpanded;
  final Widget child;

  @override
  State<RiverExpansion> createState() => _RiverExpansionState();
}

class _RiverExpansionState extends State<RiverExpansion> {
  late bool _open = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    final motion = reduce ? Duration.zero : const Duration(milliseconds: 240);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        prism.Card(
          padding: EdgeInsets.zero,
          onPressed: () => setState(() => _open = !_open),
          child: prism.ListRow(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            leading: widget.leading,
            title: Text(
              widget.label,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            trailing: AnimatedRotation(
              turns: _open ? .5 : 0,
              duration: motion,
              curve: Curves.easeOutCubic,
              child: const Icon(CupertinoIcons.chevron_down, size: 14),
            ),
          ),
        ),
        AnimatedSize(
          duration: motion,
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: _open
              ? Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: widget.child,
                )
              : const SizedBox(width: double.infinity),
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
  // The app ships Chinese copy, and Prism needs a delegate for any locale.
  bool isSupported(Locale locale) => true;
  @override
  Future<prism.UiLocalizations> load(Locale locale) =>
      SynchronousFuture(_RiverChinese());
  @override
  bool shouldReload(RiverUiLocalizations old) => false;
}

class _RiverChinese implements prism.UiLocalizations {
  @override
  String get back => '返回';
  @override
  String get cancel => '取消';
  @override
  String get clearSearch => '清除搜索';
  @override
  String get close => '关闭';
  @override
  String get copy => '复制';
  @override
  String get cut => '剪切';
  @override
  String get dialog => '对话框';
  @override
  String get hidePassword => '隐藏密码';
  @override
  String get more => '更多';
  @override
  String get noSearchResults => '没有搜索结果';
  @override
  String get paste => '粘贴';
  @override
  String get reset => '重置';
  @override
  String get search => '搜索';
  @override
  String get select => '选择';
  @override
  String get selectAll => '全选';
  @override
  String get showLess => '收起';
  @override
  String get showMore => '展开';
  @override
  String get showPassword => '显示密码';
  @override
  String get sort => '排序';
  @override
  String get submit => '提交';
}
