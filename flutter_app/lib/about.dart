import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prism_ui/card_surface.dart' as prism show PressLook;
import 'package:prism_ui/list_row.dart' as prism;
import 'package:prism_ui/press_surface.dart' as prism;

import 'app_localizations.dart';
import 'goals.dart' show pushSecondaryPage;
import 'river_ui.dart';

/// Semantic version shown in Settings and About.
///
/// Kept in sync with `pubspec.yaml` (checked by unit tests) and overridable at
/// release build time via `--dart-define=APP_VERSION=...`.
const appVersion = String.fromEnvironment('APP_VERSION', defaultValue: '0.1.2');

const appRepositoryDisplay = 'github.com/onenameneo/TimeRiver';
const appRepositoryUrl = 'https://$appRepositoryDisplay';

bool _licensesRegistered = false;

/// Registers the app's own MIT license and `prism_ui`'s NOTICE attributions so
/// they appear alongside Flutter's bundled package licenses.
void registerAppLicenses() {
  if (_licensesRegistered) return;
  _licensesRegistered = true;
  LicenseRegistry.addLicense(() async* {
    yield const LicenseEntryWithLineBreaks(['time_river'], _mitLicenseText);
    yield const LicenseEntryWithLineBreaks(['prism_ui'], _prismUiNoticeText);
  });
}

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  Future<void> _copyRepository(BuildContext context) async {
    final message = AppLocalizations.of(context).linkCopied;
    await Clipboard.setData(const ClipboardData(text: appRepositoryUrl));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    registerAppLicenses();
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return RiverPage(
      title: l10n.aboutApp,
      builder: (context) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              riverPageGutter(context),
              riverPageTopInset(context),
              riverPageGutter(context),
              24,
            ),
            children: [
              RiverCard(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Image.asset(
                      'assets/branding/time_river_logo.png',
                      width: 64,
                      height: 64,
                      semanticLabel: 'Time River',
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Time River',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.versionLabel(appVersion),
                      style: riverMuted(context),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      l10n.appTagline,
                      textAlign: TextAlign.center,
                      style: riverMuted(context),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              RiverGroup(
                dividerIndent: 60,
                children: [
                  _AboutRow(
                    title: l10n.sourceRepository,
                    subtitle: appRepositoryDisplay,
                    leading: const Icon(Icons.code_rounded),
                    trailing: Icon(
                      Icons.copy_rounded,
                      size: 18,
                      color: colors.onSurfaceVariant,
                    ),
                    onPressed: () => _copyRepository(context),
                  ),
                  _AboutRow(
                    title: l10n.openSourceLicenses,
                    leading: const Icon(Icons.description_outlined),
                    trailing: Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: colors.onSurfaceVariant,
                    ),
                    onPressed: () => pushSecondaryPage(
                      context,
                      const OpenSourceLicensesPage(),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              RiverCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 6,
                  children: [
                    Text(
                      '${l10n.sourceLicense} · ${l10n.sourceLicenseValue}',
                      style: riverListTitle(
                        context,
                      ).copyWith(fontWeight: FontWeight.w600),
                    ),
                    Text(l10n.sourceLicenseNote, style: riverMuted(context)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class OpenSourceLicensesPage extends StatefulWidget {
  const OpenSourceLicensesPage({super.key});

  @override
  State<OpenSourceLicensesPage> createState() => _OpenSourceLicensesPageState();
}

class _OpenSourceLicensesPageState extends State<OpenSourceLicensesPage> {
  late final Future<List<_PackageLicenses>> _future = _load();

  Future<List<_PackageLicenses>> _load() async {
    registerAppLicenses();
    final byPackage = <String, List<LicenseEntry>>{};
    await for (final entry in LicenseRegistry.licenses) {
      for (final package in entry.packages) {
        byPackage.putIfAbsent(package, () => []).add(entry);
      }
    }
    final names = byPackage.keys.toList()
      ..sort((a, b) {
        int rank(String name) => switch (name) {
          'time_river' => 0,
          'prism_ui' => 1,
          _ => 2,
        };
        final order = rank(a).compareTo(rank(b));
        return order != 0 ? order : a.toLowerCase().compareTo(b.toLowerCase());
      });
    return [for (final name in names) _PackageLicenses(name, byPackage[name]!)];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return RiverPage(
      title: l10n.openSourceLicenses,
      child: FutureBuilder<List<_PackageLicenses>>(
        future: _future,
        builder: (context, snapshot) {
          final packages = snapshot.data;
          if (packages == null) {
            return Center(
              child: Text(l10n.loadingLicenses, style: riverMuted(context)),
            );
          }
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  riverPageGutter(context),
                  riverPageTopInset(context),
                  riverPageGutter(context),
                  24,
                ),
                children: [
                  RiverGroup(
                    dividerIndent: 16,
                    children: [
                      for (final item in packages)
                        _AboutRow(
                          title: item.package,
                          subtitle: l10n.licenseCount(item.entries.length),
                          trailing: Icon(
                            Icons.chevron_right_rounded,
                            size: 18,
                            color: colors.onSurfaceVariant,
                          ),
                          onPressed: () => pushSecondaryPage(
                            context,
                            _PackageLicenseDetailPage(item: item),
                          ),
                        ),
                    ],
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

class _PackageLicenseDetailPage extends StatelessWidget {
  const _PackageLicenseDetailPage({required this.item});

  final _PackageLicenses item;

  @override
  Widget build(BuildContext context) {
    final bodyStyle = Theme.of(context).textTheme.bodySmall?.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
      height: 1.5,
    );
    return RiverPage(
      title: item.package,
      builder: (context) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView.separated(
            padding: EdgeInsets.fromLTRB(
              riverPageGutter(context),
              riverPageTopInset(context),
              riverPageGutter(context),
              24,
            ),
            itemCount: item.entries.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final paragraphs = item.entries[index].paragraphs.toList();
              return RiverCard(
                padding: const EdgeInsets.all(16),
                child: SelectionArea(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 10,
                    children: [
                      for (final paragraph in paragraphs)
                        Padding(
                          padding: EdgeInsetsDirectional.only(
                            start: paragraph.indent > 0
                                ? paragraph.indent * 12.0
                                : 0,
                          ),
                          child: Text(
                            paragraph.text,
                            textAlign:
                                paragraph.indent == LicenseParagraph.centeredIndent
                                ? TextAlign.center
                                : TextAlign.start,
                            style: bodyStyle,
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _AboutRow extends StatelessWidget {
  const _AboutRow({
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onPressed,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => prism.PressSurface(
    fill: riverCurrentSurfaceColor(context),
    shape: riverGroupRowShape(context),
    look: prism.PressLook.tint,
    onPressed: onPressed,
    child: prism.ListRow(
      minHeight: riverRowHeight,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      horizontalTitleGap: 12,
      leading: leading == null
          ? null
          : ExcludeSemantics(
              child: SizedBox(width: 32, child: Center(child: leading)),
            ),
      title: Text(title, style: riverListTitle(context)),
      subtitle: subtitle == null
          ? null
          : Text(subtitle!, style: riverMuted(context)),
      trailing: trailing == null ? null : ExcludeSemantics(child: trailing),
    ),
  );
}

class _PackageLicenses {
  const _PackageLicenses(this.package, this.entries);

  final String package;
  final List<LicenseEntry> entries;
}

const _mitLicenseText = '''MIT License

Copyright (c) 2026 Neo

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.''';

const _prismUiNoticeText = '''prism_ui 0.1.3 — Third-party notices (NOTICE)

prism_ui is licensed under GPL-3.0 and contains code adapted from these projects,
each under its own license as stated in the file headers:

- lib/hct/: material_color_utilities, Copyright 2021 Google LLC, Apache License 2.0
- lib/shapes/: material_new_shapes, Copyright (c) 2025 Agbama Gifted, MIT License
- lib/sliver_list/: super_sliver_list, Copyright (c) 2024 Matej Knopp, Superlist and the contributors, MIT License
- lib/navigator_resizable.dart: navigator_resizable, Copyright (c) 2024 Daichi Fujita, MIT License
- shaders/ink_sparkle.frag: Flutter, Copyright 2013 The Flutter Authors, BSD 3-Clause License''';
