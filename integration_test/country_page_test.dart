import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mdd/screens/country/country_page.dart';
import 'package:mdd/screens/explore/explore_page.dart';
import 'package:mdd/screens/taxon/distribution_map.dart';
import 'package:mdd/services/database/database.dart';
import 'package:mdd/services/database/mdd_query.dart';
import 'package:mdd/services/providers/database.dart';
import 'package:mdd/styles/themes.dart';

/// Where to write screenshots, if anywhere:
/// `--dart-define=SCREENSHOT_DIR=/some/dir`.
const _screenshotDir = String.fromEnvironment('SCREENSHOT_DIR');

final _boundary = GlobalKey();

Future<void> _screenshot(String name) async {
  if (_screenshotDir.isEmpty) return;
  final render =
      _boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await render.toImage();
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  await File(
    '$_screenshotDir/$name.png',
  ).writeAsBytes(bytes!.buffer.asUint8List());
}

/// Lets database reads and map tiles finish; the map never fully settles.
Future<void> _pumpFor(WidgetTester tester, Duration duration) async {
  final end = DateTime.now().add(duration);
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Widget _app(Widget home, {bool isDark = false}) => ProviderScope(
  child: RepaintBoundary(
    key: _boundary,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: isDark ? MddTheme.darkTheme() : MddTheme.lightTheme(),
      home: home,
    ),
  ),
);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the bundled database answers image queries', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final AppDatabase db = container.read(databaseProvider);
    final parent = await db
        .customSelect('SELECT mddId FROM milHybridParent LIMIT 1')
        .getSingle();
    final images = await MddQuery(db).retrieveMilData(parent.read('mddId'));
    expect(images, isNotEmpty);
  });

  testWidgets('a country page shows statistics, species and classification', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const CountryPage(code: 'ID')));
    await _pumpFor(tester, const Duration(seconds: 6));
    expect(find.text('Living species'), findsOneWidget);
    expect(find.text('801'), findsOneWidget);
    expect(find.text('343'), findsOneWidget);
    expect(find.text('17 orders · 58 families · 243 genera'), findsOneWidget);
    await _screenshot('overview');
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
    await _pumpFor(tester, const Duration(seconds: 1));
    await _screenshot('overview-scrolled');
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 1000));
    await _pumpFor(tester, const Duration(seconds: 1));

    await tester.tap(find.text('Endemic species'));
    await _pumpFor(tester, const Duration(seconds: 2));
    expect(find.byType(SpeciesTile).hitTestable(), findsWidgets);
    await _screenshot('species');

    // Wide screens label the button; phones show an icon and a sheet.
    if (find.text('Rules').evaluate().isNotEmpty) {
      await tester.tap(find.text('Rules'));
      await _pumpFor(tester, const Duration(milliseconds: 500));
      await tester.tap(find.text('Add rule'));
      await _pumpFor(tester, const Duration(milliseconds: 500));
      await tester.enterText(find.byType(TextField).last, 'Rattus');
      await _pumpFor(tester, const Duration(seconds: 2));
      expect(find.textContaining(' of 343 species'), findsOneWidget);
      await _screenshot('species-rules');
    }

    await tester.tap(_tab('Classification'));
    await _pumpFor(tester, const Duration(seconds: 1));
    expect(find.text('Full classification'), findsOneWidget);
    await _screenshot('classification');
  });

  testWidgets('tapping a country on a map opens its page', (tester) async {
    await tester.pumpWidget(
      _app(
        isDark: true,
        const Scaffold(body: DistributionMap(countryDistribution: 'Brazil')),
      ),
    );
    await _pumpFor(tester, const Duration(seconds: 8));
    // The map is fitted to Brazil, so its center is inland.
    await tester.tapAt(tester.getCenter(find.byType(DistributionMapView)));
    await _pumpFor(tester, kDoubleTapTimeout + const Duration(seconds: 5));
    expect(tester.widget<CountryPage>(find.byType(CountryPage)).code, 'BR');
    await _screenshot('brazil-dark');
  });
}

/// A section tab: text on wide screens, an icon with a tooltip on phones.
Finder _tab(String label) {
  final text = find.widgetWithText(Tab, label);
  return text.evaluate().isNotEmpty ? text : find.byTooltip(label);
}
