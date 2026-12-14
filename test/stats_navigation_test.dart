import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mdd/screens/statistics/stats_navigation.dart';

Widget _app({double textScale = 1}) => MaterialApp(
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(textScaler: TextScaler.linear(textScale)),
    child: child!,
  ),
  home: DefaultTabController(
    length: StatsNavigation.titles.length,
    child: Scaffold(
      body: Column(
        children: [
          const StatsNavigation(version: 'v2.5'),
          Expanded(
            child: TabBarView(
              children: [
                for (final title in StatsNavigation.titles)
                  Center(child: Text('$title content')),
              ],
            ),
          ),
        ],
      ),
    ),
  ),
);

void main() {
  testWidgets(
    'phone More opens every secondary topic and preserves selection on resize',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      tester.view.physicalSize = const Size(360, 740);
      await tester.pumpWidget(_app());
      expect(find.text('Overview content'), findsOneWidget);
      expect(find.text('History'), findsNothing);
      expect(
        find.descendant(
          of: find.byType(StatsNavigation),
          matching: find.byType(Scrollable),
        ),
        findsNothing,
      );

      for (final title in [
        'Taxonomy',
        'Conservation',
        'Images',
        'Names',
        'History',
      ]) {
        await tester.tap(find.text('More'));
        await tester.pumpAndSettle();
        expect(find.byType(BottomSheet), findsOneWidget);
        await tester.tap(find.widgetWithText(ListTile, title));
        await tester.pumpAndSettle();
        expect(find.byType(BottomSheet), findsNothing);
        expect(find.text('$title content'), findsOneWidget);
        expect(find.text(title), findsOneWidget);
      }
      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<ListTile>(find.widgetWithText(ListTile, 'History'))
            .selected,
        isTrue,
      );
      await tester.tapAt(const Offset(12, 12));
      await tester.pumpAndSettle();
      expect(find.text('History content'), findsOneWidget);
      tester.view.physicalSize = const Size(1024, 700);
      await tester.pumpAndSettle();
      expect(find.byType(Tab), findsNWidgets(7));
      expect(find.text('More'), findsNothing);
      expect(find.text('History content'), findsOneWidget);
      await tester.tap(find.text('Spatial'));
      await tester.pumpAndSettle();
      tester.view.physicalSize = const Size(320, 600);
      await tester.pumpAndSettle();
      expect(find.text('Spatial content'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('short screens can reach the last option with large text', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    tester.view.physicalSize = const Size(320, 400);
    await tester.pumpWidget(_app(textScale: 1.5));
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.widgetWithText(ListTile, 'History'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'History'));
    await tester.pumpAndSettle();
    expect(find.text('History content'), findsOneWidget);
    await tester.tap(find.text('Overview'));
    await tester.pumpAndSettle();
    expect(find.text('Overview content'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
