import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mdd/screens/statistics/page.dart';
import 'package:mdd/screens/statistics/panel.dart';
import 'package:mdd/screens/statistics/stat_table_page.dart';
import 'package:mdd/screens/statistics/topics.dart';
import 'package:mdd/services/database/database.dart';
import 'package:mdd/services/database/mdd_query.dart';
import 'package:mdd/services/database/release_import.dart';
import 'package:mdd/services/natural_earth.dart';
import 'package:mdd/services/providers/database.dart';
import 'package:mdd/services/regions.dart';
import 'package:mdd/services/spatial_statistics.dart';
import 'package:mdd/services/topojson_parser.dart';

class _Database extends DatabaseNotifier {
  _Database(this.db);
  final AppDatabase db;
  @override
  AppDatabase build() => db;
}

SpatialFilter filter({
  Occurrence occurrence = Occurrence.both,
  SpatialMetric metric = SpatialMetric.species,
  bool all = false,
}) => (
  metric: metric,
  occurrence: occurrence,
  rank: RankCount.families,
  allLiving: all,
  includeExtinct: false,
);

RegionRecord record(int id, String status, {bool predicted = false}) => (
  id: id,
  status: status,
  predicted: predicted,
  extinct: false,
  order: 'Rodentia',
  family: 'Muridae',
  genus: 'Mus',
);

void main() {
  final bundle = File('assets/data/mdd.db');
  test(
    'bundled spatial summaries agree with the release and topic totals',
    () async {
      final dir = await Directory.systemTemp.createTemp('mdd_bundle');
      final db = AppDatabase.forFile(
        await bundle.copy('${dir.path}/snapshot.db'),
      );
      final container = ProviderContainer(
        overrides: [databaseProvider.overrideWith(() => _Database(db))],
      );
      addTearDown(() async {
        container.dispose();
        await db.close();
        await dir.delete(recursive: true);
      });
      final info = await db.select(db.mddInfo).getSingle();
      container.listen(regionIndexProvider, (_, _) {});
      final index = await container.read(regionIndexProvider.future);
      final rows = filter().summarize(index);
      expect(rows, isNotEmpty);
      for (final row in rows) {
        expect(
          row.rows.map((r) => r.id).toSet(),
          hasLength(row.total),
          reason: row.name,
        );
        expect(row.assessed, lessThanOrEqualTo(row.living));
        expect(row.threatened, lessThanOrEqualTo(row.assessed));
      }
      if (info.version != 'v2.5') return;
      final indonesia = rows.singleWhere((r) => r.code == 'ID');
      expect(
        [
          indonesia.known,
          indonesia.predicted,
          indonesia.threatened,
          indonesia.assessed,
        ],
        [783, 18, 233, 660],
      );
      expect(percentage(indonesia.threatened, indonesia.assessed), '35.3%');
      expect(percentage(indonesia.threatened, indonesia.living), '29.1%');
      Future<List<List<Object>>> read(Topic t) {
        container.listen(topicProvider(t), (_, _) {});
        return container.read(topicProvider(t).future);
      }

      expect(await read(Topic.single), hasLength(540));
      expect((await read(Topic.timeline)).last.last, 6904);
      final validity = await read(Topic.validity);
      expect(validity.fold<int>(0, (n, r) => n + (r[1] as int)), 66608);
      expect(validity.singleWhere((r) => r.first == 'synonym').last, 58736);
      if (info.milVersion == 'mil-v2026-11-30') {
        expect(
          (await read(
            Topic.orderPhotos,
          )).fold<int>(0, (n, r) => n + (r[2] as int)),
          2632,
        );
      }
    },
    skip: bundle.existsSync() ? false : 'Generated database is unavailable',
  );

  test('canonical records resolve aliases and uncertainty before filtering', () {
    expect(
      regionRecords(
        'Iran?|Iran|Galapagos?|Galápagos Islands|NA|Domesticated|Congo, Democratic Republic of the',
      ),
      {'IR': false, 'EC-GAL': false, 'CD': false},
    );
    expect(matchingRegions(' Niger '), {'NE'});
    expect(matchingRegions('Nig'), {'NE', 'NG'});
  });
  test('known, predicted, distinct taxa and both threatened denominators', () {
    final index = {
      'ID': [
        record(1, 'EN'),
        record(2, 'LC'),
        record(3, 'DD', predicted: true),
      ],
    };
    final region = filter().summarize(index).single;
    expect(region.known, 2);
    expect(
      filter(
        occurrence: Occurrence.predicted,
      ).summarize(index).single.rows.map((r) => r.id),
      [3],
    );
    expect(filter(metric: SpatialMetric.taxa).value(region), 1);
    expect(
      filter(metric: SpatialMetric.records).value(region),
      closeTo(33.33, 0.01),
    );
    final threat = filter(metric: SpatialMetric.threat);
    expect(threat.value(region), 50);
    expect(
      filter(metric: SpatialMetric.threat, all: true).value(region),
      closeTo(33.33, 0.01),
    );
    expect(threat.value(RegionSummary('ID', [record(4, 'DD')])), isNull);
    expect(threat.value(RegionSummary('ID', [record(5, 'LC')])), 0);
  });
  test('Antarctic mainland closes along the pole without wrapping', () {
    final topology =
        jsonDecode(File(mddRegionsAsset).readAsStringSync())
            as Map<String, dynamic>;
    final antarctica = TopoJsonParser.parseLevels(topology, {'AQ': 2});
    final mainland = antarctica.polygons.singleWhere(
      (p) => p.rings.first.any((point) => point.latitude < -89),
    );
    expect(mainland.level, 2);
    final ring = mainland.rings.first;
    for (var i = 1; i < ring.length; i++) {
      expect((ring[i].longitude - ring[i - 1].longitude).abs(), lessThan(180));
    }
  });
  test('point territories have transformed coordinates, bounds and levels', () {
    final topology =
        jsonDecode(File(mddRegionsAsset).readAsStringSync())
            as Map<String, dynamic>;
    final points = TopoJsonParser.parseDistribution(topology, 'Wake Island?');
    expect(points.polygons, isEmpty);
    expect(points.markers.single.status, DistributionStatus.predicted);
    expect(points.markers.single.location.longitude, closeTo(166.6, 1));
    expect(points.bounds!.north, greaterThan(points.bounds!.south));
    expect(
      points.featureCollection['features'].single['geometry']['type'],
      'Point',
    );
    final mixed = TopoJsonParser.parseLevels(topology, {'UM-79': 3, 'EH': 1});
    expect(mixed.markers.single.level, 3);
    expect(mixed.polygons, isNotEmpty);
    expect(mixed.bounds!.east, greaterThan(165));
  });
  test(
    'country searches and topic summaries use records from the same database',
    () async {
      final dir = await Directory.systemTemp.createTemp('mdd_stats');
      final db = AppDatabase.forFile(File('${dir.path}/stats.db'));
      final container = ProviderContainer(
        overrides: [databaseProvider.overrideWith(() => _Database(db))],
      );
      addTearDown(() async {
        container.dispose();
        await db.close();
        await dir.delete(recursive: true);
      });
      await db.createMigrator().createAll();
      await db.customStatement(
        """INSERT INTO taxonomy(id,taxonOrder,family,genus,authoritySpeciesYear,countryDistribution,iucnStatus,extinct) VALUES
 (1,'Rodentia','Muridae','Mus',1900,'Niger?|Niger|Galapagos','VU (as Mus)',0),
 (2,'Rodentia','Muridae','Mus',1800,'Nigeria','DD',0),
 (3,'Rodentia','Muridae','Rattus',NULL,'Galápagos Islands','NE',0)""",
      );
      await db.customStatement(
        "INSERT INTO milData(milId,mddId) VALUES ('a',1),('b',1)",
      );
      await db.customStatement(
        "INSERT INTO synonym(validity,nomenclatureStatus) VALUES ('name_combination','available|variant')",
      );
      final search = MDDSearch(db);
      Future<List<int>> findIds(String text) async => (await search.searchTable(
        text,
        filterBy: SearchFilter.countryDistribution,
      )).map((r) => r.id).toList();
      expect(await findIds('Niger'), [1]);
      expect(await findIds('Nig'), unorderedEquals([1, 2]));
      expect(await findIds('Galapagos'), unorderedEquals([1, 3]));
      expect(await findIds('Galápagos Islands'), unorderedEquals([1, 3]));
      container.listen(regionIndexProvider, (_, _) {});
      final index = await container.read(regionIndexProvider.future);
      expect(index['NE']!.single.status, 'VU');
      expect(index['NE']!.single.predicted, false);
      Future<List<List<Object>>> read(Topic topic) {
        container.listen(topicProvider(topic), (_, _) {});
        return container.read(topicProvider(topic).future);
      }

      expect((await read(Topic.single)).single, ['Muridae', 'Rattus']);
      expect((await read(Topic.orderPhotos)).single, [
        'Rodentia',
        3,
        1,
        '33.3%',
      ]);
      expect((await read(Topic.familyPhotos)).single, [
        'Muridae',
        3,
        1,
        '33.3%',
      ]);
      expect((await read(Topic.assessment)).single, [
        'Rodentia',
        3,
        1,
        '33.3%',
        1,
        '33.3%',
      ]);
      expect((await read(Topic.validity)).single, ['name combination', 1]);
      expect(
        await read(Topic.nomenclature),
        unorderedEquals([
          ['available', 1],
          ['variant', 1],
        ]),
      );
      expect(await read(Topic.timeline), [
        ['1800', 1, 1],
        ['1900', 1, 2],
        ['Undated', 1, '—'],
      ]);
    },
  );
  test(
    'release replacement is atomic and does not accumulate old records',
    () async {
      final dir = await Directory.systemTemp.createTemp('mdd_refresh');
      final db = AppDatabase.forFile(File('${dir.path}/stats.db'));
      addTearDown(() async {
        await db.close();
        await dir.delete(recursive: true);
      });
      await db.createMigrator().createAll();
      Future<void> load(String version, List<int> ids) =>
          replaceTaxonomyRelease(
            db,
            species: [for (final id in ids) TaxonomyData(id: id)],
            names: [const SynonymData(synId: 1)],
            version: version,
            releaseDate: '2026',
          );
      await load('v1', [1, 2]);
      await replaceImageRelease(
        db,
        images: [MilDataCompanion.insert(milId: 'img', mddId: 1)],
        parents: [],
        version: 'mil-v1',
      );
      await load('v2', [1]);
      expect((await db.select(db.synonym).get()).length, 1);
      expect((await db.select(db.taxonomy).get()).single.id, 1);
      await expectLater(load('v3', [2, 2]), throwsA(anything));
      expect((await db.select(db.taxonomy).get()).single.id, 1);
      final info = await db.select(db.mddInfo).getSingle();
      expect(info.version, 'v2');
      expect(info.milVersion, 'mil-v1');
      await expectLater(load('v4', []), throwsFormatException);
      await replaceImageRelease(
        db,
        images: [MilDataCompanion.insert(milId: 'new', mddId: 1)],
        parents: [],
        version: 'mil-v2',
      );
      expect((await db.select(db.milData).get()).single.milId, 'new');
    },
  );
  testWidgets('paired summaries resize and align after unequal results load', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          mddInfoProvider.overrideWith(
            (_) async => const MddInfoData(version: 'v2.5'),
          ),
          topicProvider(Topic.validity).overrideWith(
            (_) => Stream.value([
              <Object>['species', 10],
            ]),
          ),
          topicProvider(Topic.nomenclature).overrideWith(
            (_) => Stream.value([
              for (var i = 0; i < 4; i++) <Object>['status $i', i],
            ]),
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: StatsPanelRow(
                isWide: true,
                chart1: TopicSummary(Topic.validity),
                chart2: TopicSummary(Topic.nomenclature),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Species'), findsOneWidget);
    expect(find.text('Status 3'), findsOneWidget);
    expect(find.text('Scientific names grouped by validity.'), findsNothing);
    expect(
      find.text('A scientific name can have more than one status.'),
      findsNothing,
    );
    final panels = find.byType(StatsPanel);
    expect(
      tester.getSize(panels.first).height,
      tester.getSize(panels.last).height,
    );
    final buttons = find.byType(StatsTableButton);
    expect(find.text('View table'), findsNWidgets(2));
    expect(
      tester.getCenter(buttons.first).dx,
      tester.getCenter(panels.first).dx,
    );
    expect(tester.getCenter(buttons.last).dx, tester.getCenter(panels.last).dx);
    expect(
      tester.getCenter(buttons.first).dy,
      tester.getCenter(buttons.last).dy,
    );
    await tester.tap(buttons.last);
    await tester.pumpAndSettle();
    expect(find.text('Status 3'), findsOneWidget);
    final table = tester.widget<StatTablePage>(find.byType(StatTablePage));
    expect(table.rows.last.values.first, 'status 3');
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Stats opens to Overview, then combined Spatial on phone and desktop',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      tester.view.physicalSize = const Size(360, 780);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            mddInfoProvider.overrideWith(
              (_) async => const MddInfoData(version: 'v2.5'),
            ),
            regionIndexProvider.overrideWith(
              (_) => Stream.value({
                'ID': [record(1, 'LC'), record(2, 'EN', predicted: true)],
              }),
            ),
          ],
          child: MaterialApp(
            darkTheme: ThemeData.dark(),
            themeMode: ThemeMode.dark,
            home: const MddStats(),
          ),
        ),
      );
      await tester.pump();
      expect(
        DefaultTabController.of(tester.element(find.byType(TabBarView))).index,
        0,
      );
      expect(
        tester.getCenter(find.text('Overview')).dx,
        lessThan(tester.getCenter(find.text('Spatial')).dx),
      );
      expect(find.byType(TabBar), findsNothing);
      expect(find.text('More'), findsOneWidget);
      await tester.tap(find.text('Spatial'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      expect(find.text('Known + Predicted'), findsOneWidget);
      expect(find.text('1 known'), findsOneWidget);
      expect(find.text('1 predicted'), findsOneWidget);
      expect(
        tester.getCenter(find.text('View region table')).dy,
        greaterThan(700),
      );
      await tester.tap(find.text('Known + Predicted'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.tap(find.text('Known only'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      tester.view.physicalSize = const Size(1200, 860);
      await tester.pump();
      expect(find.byType(TabBar), findsOneWidget);
      expect(find.text('More'), findsNothing);
      final panels = find.byType(StatsPanel);
      expect(panels, findsNWidgets(2));
      expect(
        tester.getSize(panels.first).height,
        tester.getSize(panels.last).height,
      );
      expect(
        tester.getCenter(find.text('View region table')).dy,
        greaterThan(tester.getCenter(find.text('1 known')).dy),
      );
      expect(find.text('1 predicted'), findsNothing);
      expect(find.text('1 known'), findsOneWidget);
      await tester.tap(find.text('View region table'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      final table = tester.widget<StatTablePage>(find.byType(StatTablePage));
      expect(table.columns.map((column) => column.title), [
        'Country / territory',
        'Species',
      ]);
      expect(table.infoText, isEmpty);
      expect(table.exportMetadata['Scope'], 'Living');
      expect(table.rows.single.values, ['Indonesia', 1]);
      expect(table.exportMetadata['MDD release'], 'v2.5');
      expect(table.exportMetadata['Distribution'], 'Known only');
      expect(tester.takeException(), isNull);
    },
  );
}
