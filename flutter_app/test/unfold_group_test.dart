import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/card_surface.dart' as prism show PressLook;
import 'package:prism_ui/press_surface.dart' as prism;
import 'package:time_river/river_ui.dart';
import 'package:time_river/unfold_group.dart';

void main() {
  testWidgets('a group unfolds under a pinned header and folds back', (
    tester,
  ) async {
    var expanded = false;
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) => MaterialApp(
          theme: riverTheme(Brightness.light),
          home: Scaffold(
            body: CustomScrollView(
              slivers: [
                UnfoldGroupSliver(
                  expanded: expanded,
                  onToggle: () => setState(() => expanded = !expanded),
                  headerHeight: 68,
                  itemExtent: 72,
                  itemCount: 21,
                  columns: 2,
                  headerBuilder: (context, header) =>
                      const Center(child: Text('组')),
                  itemBuilder: (context, index) => Text('项 $index'),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 1200)),
              ],
            ),
          ),
        ),
      ),
    );

    expect(find.text('项 0'), findsNothing);
    final headerSurface = tester.widget<prism.PressSurface>(
      find.ancestor(
        of: find.text('组'),
        matching: find.byType(prism.PressSurface),
      ),
    );
    expect(headerSurface.look, prism.PressLook.tint);
    await tester.tap(find.text('组'));
    await tester.pumpAndSettle();
    expect(find.text('项 0'), findsOneWidget);

    // The group's own rows scroll under the header, which stays pinned.
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(find.text('组'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('组'));
    await tester.pumpAndSettle();
    expect(find.text('项 0'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
