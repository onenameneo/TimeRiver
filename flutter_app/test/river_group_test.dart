import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/press_surface.dart' as prism;
import 'package:time_river/river_ui.dart';

void main() {
  testWidgets('group rows share the outer card corners', (tester) async {
    Widget row(String label) => Builder(
      builder: (context) => prism.PressSurface(
        fill: Colors.transparent,
        shape: riverGroupRowShape(context),
        onPressed: () {},
        child: Text(label),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: riverTheme(Brightness.light),
        home: Scaffold(
          body: RiverGroup(
            children: [row('first'), row('middle'), row('last')],
          ),
        ),
      ),
    );

    final surfaces = tester.widgetList<prism.PressSurface>(
      find.byType(prism.PressSurface),
    );
    expect(surfaces, hasLength(3));
    final first =
        (surfaces.elementAt(0).shape as RoundedSuperellipseBorder).borderRadius
            as BorderRadius;
    final middle =
        (surfaces.elementAt(1).shape as RoundedSuperellipseBorder).borderRadius
            as BorderRadius;
    final last =
        (surfaces.elementAt(2).shape as RoundedSuperellipseBorder).borderRadius
            as BorderRadius;
    expect(first.topLeft.x, RiverCard.radius);
    expect(first.bottomLeft.x, 0);
    expect(middle.topLeft.x, 0);
    expect(middle.bottomLeft.x, 0);
    expect(last.topLeft.x, 0);
    expect(last.bottomLeft.x, RiverCard.radius);
  });
}
