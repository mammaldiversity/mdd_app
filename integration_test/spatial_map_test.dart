import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mdd/screens/statistics/page.dart';
import 'package:mdd/screens/taxon/distribution_map.dart';
import 'package:mdd/services/database/database.dart';
import 'package:mdd/services/providers/database.dart';
import 'package:mdd/services/spatial_statistics.dart';
import 'package:mdd/styles/themes.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'Spatial map loads bundled territories and responds to a filter change',
    (tester) async {
      const record = (
        id: 1,
        order: 'Rodentia',
        family: 'Muridae',
        genus: 'Mus',
        status: 'LC',
        extinct: false,
        predicted: false,
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            mddInfoProvider.overrideWith(
              (_) async => const MddInfoData(version: 'test'),
            ),
            regionIndexProvider.overrideWith(
              (_) => Stream.value({
                'UM-79': [record],
                'EH': [record],
              }),
            ),
          ],
          child: MaterialApp(
            theme: MddTheme.lightTheme(),
            builder: (_, child) {
              // ignore: deprecated_member_use
              return MaterialUiCompatibilityBridge(child: child!);
            },
            home: const MddStats(),
          ),
        ),
      );
      await tester.tap(find.text('Spatial'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      for (
        var i = 0;
        i < 60 && find.byType(DistributionMapView).evaluate().isEmpty;
        i++
      ) {
        await tester.pump(const Duration(milliseconds: 250));
      }
      final map = tester.widget<DistributionMapView>(
        find.byType(DistributionMapView),
      );
      expect(map.data.markers, hasLength(1));
      expect(map.data.polygons, isNotEmpty);
      for (var i = 0; i < 45; i++) {
        await tester.pump(const Duration(milliseconds: 250));
      }
      expect(find.textContaining('Unable to'), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Known + Predicted'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Predicted only').last);
      await tester.pumpAndSettle();
      expect(find.text('No records match these filters.'), findsOneWidget);
    },
  );
}
