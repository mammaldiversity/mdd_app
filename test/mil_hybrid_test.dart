import 'dart:io';

import 'package:drift/drift.dart' hide isNull;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mdd/screens/gallery/mil_full_screen_view.dart';
import 'package:mdd/screens/gallery/mil_gallery_page.dart';
import 'package:mdd/screens/shared/hybrid_badge.dart';
import 'package:mdd/screens/taxon/mil_images.dart';
import 'package:mdd/services/database/database.dart'
    hide RandomMilImagesWithTaxonomyResult;
import 'package:mdd/services/database/mdd_query.dart';
import 'package:mdd/services/providers/database.dart';

const int arctos = 1;
const int maritimus = 2;
const int zibellina = 3;
const int taurus = 4;

void main() {
  late Directory dir;
  late AppDatabase db;
  late MddQuery query;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('mdd_mil_hybrid_test');
    db = AppDatabase.forFile(File('${dir.path}/test.db'));
    query = MddQuery(db);
    await db.createMigrator().createAll();
    await db.batch((b) {
      b.insertAll(db.taxonomy, [
        _species(arctos, 'Ursus', 'arctos', 'Brown Bear'),
        _species(maritimus, 'Ursus', 'maritimus', 'Polar Bear'),
        _species(zibellina, 'Martes', 'zibellina', 'Sable'),
        _species(taurus, 'Bos', 'taurus', 'Domestic Cattle', domestic: 1),
      ]);
      b.insertAll(db.milData, [
        _mil('100', maritimus),
        _mil('200', 0, sciName: 'Ursus arctos × maritimus', status: 'hybrid'),
        _mil('300', zibellina, status: 'possible'),
        // Breed ancestry on a domestic species: not labelled.
        _mil('400', taurus, status: 'possible'),
        // An unmatched record that is not a hybrid stays hidden.
        _mil('500', 0, sciName: 'Unknownia sp.'),
      ]);
      b.insertAll(db.milHybridParent, [
        MilHybridParentCompanion.insert(milId: '200', mddId: arctos),
        MilHybridParentCompanion.insert(milId: '200', mddId: maritimus),
      ]);
    });
  });

  tearDown(() async {
    await db.close();
    await dir.delete(recursive: true);
  });

  group('queries', () {
    test(
      'a species lists its own images, then crosses it is a parent of',
      () async {
        final images = await query.getMilImagesForSpecies(maritimus);
        expect(images.map((i) => i.milId), ['100', '200']);
        expect(images[0].hybridKind, isNull);
        expect(images[1].hybridKind, HybridKind.hybrid);
        expect(images[1].displayName, 'Ursus arctos × maritimus');
      },
    );

    test('a possible hybrid on a domestic species is not labelled', () async {
      final sable = await query.getMilImagesForSpecies(zibellina);
      expect(sable.single.hybridKind, HybridKind.possible);
      final cattle = await query.getMilImagesForSpecies(taurus);
      expect(cattle.single.hybridKind, isNull);
    });

    test('unmatched records are not returned for mddId 0', () async {
      expect(await query.getMilImagesForSpecies(0), isEmpty);
    });

    test('hybrid parents are listed in phylogenetic order', () async {
      final parents = await query.getHybridParents('200');
      expect(parents.map((p) => p.id), [arctos, maritimus]);
    });

    test('the gallery includes crosses and filters to hybrids', () async {
      expect(await query.getMilImagesCount(), 4);
      expect(await query.getMilImagesCount(hybridOnly: true), 2);
      final hybrids = await query.getMilImagesPaginated(
        limit: 10,
        offset: 0,
        hybridOnly: true,
      );
      expect(hybrids.map((i) => i.milId), unorderedEquals(['200', '300']));
    });

    test('searching "hybrid" or a cross name finds hybrids', () async {
      final byWord = await query.getMilImagesPaginated(
        limit: 10,
        offset: 0,
        searchQuery: 'hybrid',
      );
      expect(byWord.map((i) => i.milId), unorderedEquals(['200', '300']));
      final byName = await query.getMilImagesPaginated(
        limit: 10,
        offset: 0,
        searchQuery: 'arctos ×',
      );
      expect(byName.map((i) => i.milId), ['200']);
    });
  });

  group('widgets', () {
    Widget wrap(Widget child) => ProviderScope(
      overrides: [databaseProvider.overrideWithBuild((ref, notifier) => db)],
      child: MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: child)),
      ),
    );

    testWidgets('the species carousel labels a hybrid image', (tester) async {
      final images = await tester.runAsync(
        () => query.getMilImagesForSpecies(maritimus),
      );
      await tester.pumpWidget(
        wrap(MilImagesViewer(data: images!, mddId: maritimus)),
      );
      await settle(tester);

      expect(find.byType(HybridBadge), findsNothing);
      expect(find.text('Includes 1 hybrid image.'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.chevron_right));
      await settle(tester);

      expect(find.byType(HybridBadge), findsOneWidget);
      expect(find.text('Hybrid'), findsOneWidget);
      expect(find.text('Hybrid: '), findsOneWidget);
      // The other parent links to its page; this page's species does not.
      expect(find.widgetWithText(InkWell, 'Ursus arctos'), findsOneWidget);
      expect(find.text('U. maritimus'), findsOneWidget);
      expect(find.widgetWithText(InkWell, 'U. maritimus'), findsNothing);
    });

    testWidgets('a possible hybrid shows a concise note', (tester) async {
      final images = await tester.runAsync(
        () => query.getMilImagesForSpecies(zibellina),
      );
      await tester.pumpWidget(
        wrap(MilImagesViewer(data: images!, mddId: zibellina)),
      );
      await settle(tester);

      // Once as the badge on the image, once as the note in the metadata.
      expect(find.text('Possible hybrid'), findsNWidgets(2));
    });

    testWidgets('full screen opens each parent of a cross', (tester) async {
      final hybrid = (await tester.runAsync(
        () => query.getMilImagesForSpecies(arctos),
      ))!.single;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithBuild((ref, notifier) => db),
          ],
          child: MaterialApp(
            home: MilFullScreenView(milItem: hybrid, initialImages: [hybrid]),
          ),
        ),
      );
      await settle(tester);

      expect(find.text('Ursus arctos × maritimus'), findsWidgets);
      expect(find.byType(HybridBadge), findsOneWidget);
      expect(find.text('View Species'), findsNothing);
      expect(find.text('Ursus arctos'), findsOneWidget);
      expect(find.text('Ursus maritimus'), findsOneWidget);
    });

    testWidgets('the gallery filters to hybrids', (tester) async {
      tester.view.physicalSize = const Size(1200, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithBuild((ref, notifier) => db),
          ],
          child: const MaterialApp(home: Scaffold(body: MilGalleryPage())),
        ),
      );
      await settle(tester);

      expect(find.text('Showing 4 MIL Images'), findsOneWidget);
      expect(find.text('Hybrids (2)'), findsOneWidget);

      await tester.tap(find.text('Hybrids (2)'));
      await settle(tester);

      expect(find.text('Showing 2 MIL Images'), findsOneWidget);
      expect(find.text('Hybrid'), findsOneWidget);
      expect(find.text('Possible hybrid'), findsOneWidget);
    });
  });
}

/// Lets work outside the fake clock finish (the database isolate, image
/// asset errors), then rebuilds.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
}

TaxonomyCompanion _species(
  int id,
  String genus,
  String epithet,
  String commonName, {
  int domestic = 0,
}) => TaxonomyCompanion.insert(
  id: Value(id),
  genus: Value(genus),
  specificEpithet: Value(epithet),
  sciName: Value('${genus}_$epithet'),
  mainCommonName: Value(commonName),
  phylosort: Value(id),
  domestic: Value(domestic),
);

MilDataCompanion _mil(
  String milId,
  int mddId, {
  String? sciName,
  String? status,
}) => MilDataCompanion.insert(
  milId: milId,
  mddId: mddId,
  description: Value('Image $milId'),
  orientation: const Value('landscape'),
  isUncertainIdentification: const Value(0),
  milSciName: Value(sciName),
  hybridStatus: Value(status),
);
