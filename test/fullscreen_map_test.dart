import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mdd/screens/shared/maps/fullscreen_map.dart';

void main() {
  testWidgets('opens the map full screen and closes it again', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 300,
            child: FullscreenMap(
              legend: Text('Legend'),
              child: ColoredBox(color: Colors.blue, child: Text('Map')),
            ),
          ),
        ),
      ),
    );

    expect(find.byTooltip('Full screen'), findsOneWidget);
    expect(find.text('Legend'), findsNothing);

    await tester.tap(find.byTooltip('Full screen'));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Exit full screen'), findsOneWidget);
    expect(find.text('Legend'), findsOneWidget);
    expect(find.text('Map', skipOffstage: false), findsNWidgets(2));

    await tester.tap(find.byTooltip('Exit full screen'));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Exit full screen'), findsNothing);
    expect(find.byTooltip('Full screen'), findsOneWidget);
    expect(find.text('Map'), findsOneWidget);
  });
}
