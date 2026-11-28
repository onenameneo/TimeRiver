import 'package:flutter/material.dart';
import 'package:prism_ui/card.dart' as prism;
import 'package:prism_ui/list_row.dart' as prism;
import 'package:prism_ui/press_surface.dart' as prism;
import 'package:prism_ui/shape.dart' as prism;
import 'package:prism_ui/theme_cross_fade.dart' as prism;
import 'package:prism_ui/typography.dart' as prism;

import 'goals.dart';
import 'record_forms.dart';
import 'river_model.dart';
import 'river_ui.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.store});

  final RiverStore store;

  @override
  Widget build(BuildContext context) => RiverPage(
    title: '设置',
    child: ListenableBuilder(
      listenable: store,
      builder: (context, _) => _SettingsList(
        children: [
          const _GroupTitle(title: '偏好'),
          _Group(
            children: [
              _Row(
                title: '语言',
                leading: const Icon(Icons.language_rounded),
                value: _languageLabel(store.language),
                onPressed: () => pushSecondaryPage(context, _Language(store)),
              ),
              _Row(
                title: '外观',
                leading: const Icon(Icons.contrast_rounded),
                value: _appearanceLabel(store.appearance),
                onPressed: () => pushSecondaryPage(context, _Appearance(store)),
              ),
            ],
          ),
          const SizedBox(height: 24),
          const _GroupTitle(title: '记录管理'),
          _Group(
            children: [
              _Row(
                title: '分类管理',
                leading: const Icon(Icons.grid_view_rounded),
                onPressed: () =>
                    pushSecondaryPage(context, CategoryManager(store: store)),
              ),
              _Row(
                title: '目标管理',
                leading: const Icon(Icons.outlined_flag_rounded),
                onPressed: () => pushSecondaryPage(
                  context,
                  RiverPage(
                    title: '目标管理',
                    child: Builder(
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
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

String _languageLabel(RiverLanguage mode) => switch (mode) {
  RiverLanguage.system => '跟随系统',
  RiverLanguage.simplifiedChinese => '简体中文',
};

String _appearanceLabel(RiverAppearance mode) => switch (mode) {
  RiverAppearance.system => '跟随系统',
  RiverAppearance.light => '浅色',
  RiverAppearance.dark => '深色',
};

Future<void> _save(BuildContext context, Future<void> change) async {
  try {
    await change;
  } catch (error) {
    if (context.mounted) showSaveError(context, error);
  }
}

class _Language extends StatelessWidget {
  const _Language(this.store);
  final RiverStore store;

  @override
  Widget build(BuildContext context) => RiverPage(
    title: '语言',
    child: ListenableBuilder(
      listenable: store,
      builder: (context, _) => _SettingsList(
        children: [
          _Group(
            children: [
              for (final mode in RiverLanguage.values)
                _Row(
                  title: _languageLabel(mode),
                  selected: mode == store.language,
                  onPressed: () => _save(context, store.setLanguage(mode)),
                ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(12, 10, 12, 0),
            child: Text('当前支持简体中文。系统语言不受支持时使用简体中文。'),
          ),
        ],
      ),
    ),
  );
}

class _Appearance extends StatelessWidget {
  const _Appearance(this.store);
  final RiverStore store;

  @override
  Widget build(BuildContext context) => RiverPage(
    title: '外观',
    child: ListenableBuilder(
      listenable: store,
      builder: (context, _) => _SettingsList(
        children: [
          prism.Card(
            inert: true,
            shape: prism.AppShape.xxl,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Semantics(
                image: true,
                label:
                    '时间流预览 · ${Theme.of(context).brightness == Brightness.dark ? '深色' : '浅色'}',
                child: ExcludeSemantics(
                  child: Center(
                    child: SizedBox(
                      width: 152,
                      height: 224,
                      child: prism.ThemeCrossFade(
                        child: _MiniScene(
                          brightness: Theme.of(context).brightness,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),
          const _GroupTitle(title: '主题模式'),
          _Group(
            children: [
              for (final mode in RiverAppearance.values)
                _Row(
                  title: _appearanceLabel(mode),
                  leading: _Thumbnail(mode),
                  selected: mode == store.appearance,
                  onPressed: () => _save(context, store.setAppearance(mode)),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _SettingsList extends StatelessWidget {
  const _SettingsList({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 560),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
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
        style: prism.AppTextStyle.headline
            .of(context)
            .copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
    ),
  );
}

class _Group extends StatelessWidget {
  const _Group({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => prism.Card(
    inert: true,
    shape: prism.AppShape.xl,
    padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, row) in children.indexed) ...[
          if (index != 0) const Divider(height: 1, indent: 56, endIndent: 12),
          row,
        ],
      ],
    ),
  );
}

class _Row extends StatelessWidget {
  const _Row({
    required this.title,
    this.leading,
    this.value,
    this.selected,
    required this.onPressed,
  });
  final String title;
  final Widget? leading;
  final String? value;
  final bool? selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final compact = MediaQuery.textScalerOf(context).scale(16) > 22;
    final current = value == null
        ? null
        : Text(value!, style: TextStyle(color: colors.onSurfaceVariant));
    return Semantics(
      selected: selected,
      child: prism.PressSurface(
        fill: Colors.transparent,
        shape: prism.AppShape.lg,
        minimum: const BoxConstraints(minHeight: 52),
        onPressed: onPressed,
        child: prism.ListRow(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          leading: leading == null
              ? null
              : ExcludeSemantics(
                  child: SizedBox(width: 32, child: Center(child: leading)),
                ),
          title: Text(title, style: TextStyle(color: colors.onSurface)),
          subtitle: compact ? current : null,
          trailing: ExcludeSemantics(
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
  const _Thumbnail(this.mode);
  final RiverAppearance mode;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 32,
    height: 28,
    child: switch (mode) {
      RiverAppearance.system => const Row(
        children: [
          Expanded(child: _MiniScene(brightness: Brightness.light)),
          SizedBox(width: 2),
          Expanded(child: _MiniScene(brightness: Brightness.dark)),
        ],
      ),
      RiverAppearance.light => const _MiniScene(brightness: Brightness.light),
      RiverAppearance.dark => const _MiniScene(brightness: Brightness.dark),
    },
  );
}

class _MiniScene extends StatelessWidget {
  const _MiniScene({required this.brightness});
  final Brightness brightness;

  @override
  Widget build(BuildContext context) {
    final theme = riverTheme(brightness);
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
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      line(30, c.onSurface, 7),
                      Icon(
                        Icons.settings_outlined,
                        color: c.onSurface,
                        size: 10,
                      ),
                    ],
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
                  c.primary,
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.all(3),
                      child: Icon(
                        Icons.play_arrow_rounded,
                        color: c.onPrimary,
                        size: 13,
                      ),
                    ),
                  ),
                  shape: prism.AppShape.full,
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
