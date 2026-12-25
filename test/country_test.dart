import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mdd/screens/country/country_distribution_text.dart';
import 'package:mdd/screens/country/country_page.dart';
import 'package:mdd/screens/explore/explore_page.dart';
import 'package:mdd/screens/shared/card.dart';
import 'package:mdd/screens/taxon/distribution_map.dart';
import 'package:mdd/services/country.dart';
import 'package:mdd/services/database/database.dart';
import 'package:mdd/services/providers/species.dart';
import 'package:mdd/services/rule_filter.dart';
import 'package:mdd/services/topojson_parser.dart';
import 'package:mdd/services/vector_basemap.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite3;

TaxonomyData species(
  int id,
  String epithet,
  String countries, {
  String order = 'Rodentia',
  String family = 'Muridae',
  String genus = 'Rattus',
  String status = 'LC',
  int extinct = 0,
}) => TaxonomyData(
  id: id,
  taxonOrder: order,
  family: family,
  genus: genus,
  specificEpithet: epithet,
  countryDistribution: countries,
  biogeographicRealm: 'Indomalaya|Australasia?',
  iucnStatus: status,
  extinct: extinct,
);

final rows = [
  species(1, 'endemicus', 'Indonesia', status: 'EN (as Rattus oldus)'),
  species(2, 'communis', 'Indonesia|Malaysia|Brunei'),
  species(3, 'praedictus', 'Indonesia?|Malaysia', status: 'VU'),
  species(4, 'extinctus', 'Indonesia', status: 'CR', extinct: 1),
  species(5, 'solus', 'Indonesia?', status: 'NE'),
  species(6, 'alienus', 'Malaysia', status: 'CR'),
  species(
    7,
    'volans',
    'Indonesia|Malaysia',
    order: 'Chiroptera',
    family: 'Pteropodidae',
    genus: 'Pteropus',
  ),
];
final indonesia = CountryData.fromRows('ID', rows);

Future<void> pumpPage(
  WidgetTester tester, {
  required Size size,
  CountrySpeciesFilter? filter,
  CountryData? data,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        countryProvider('ID').overrideWith((ref) async => data ?? indonesia),
        countryMapProvider('ID').overrideWith((ref) async => null),
        milDataFamilyProvider.overrideWith((ref, id) async => []),
      ],
      child: MaterialApp(
        home: CountryPage(code: 'ID', filter: filter),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('CountryData', () {
    test('counts the species of one country', () {
      expect(indonesia.name, 'Indonesia');
      expect(indonesia.rows.map((r) => r.id), [1, 2, 3, 4, 5, 7]);
      expect((indonesia.livingCount, indonesia.extinctCount), (5, 1));
      expect(indonesia.generaCount, 2);
      expect(indonesia.orders.first.key, 'Rodentia');
      expect(indonesia.orders.first.value, 5);
      expect(indonesia.families, hasLength(2));
      expect(indonesia.predictedIds, {3, 5});
      expect(
        {for (final e in indonesia.realms) e.key: e.value},
        {'Indomalaya': 6, 'Australasia': 6},
      );
    });

    test('endemic and threatened count living species only', () {
      expect(indonesia.endemicIds, {1, 5});
      expect(indonesia.threatenedIds, {1, 3});
      final iucn = {for (final e in indonesia.iucnCounts) e.key: e.value};
      expect(iucn, {'LC': 2, 'EN': 1, 'VU': 1, 'NE': 1});
    });

    test('ranks the regions sharing the most species', () {
      expect(
        [for (final e in indonesia.sharedRegions) (e.key, e.value)],
        [('MY', 3), ('BN', 1)],
      );
    });

    test('searches a column and applies rules', () {
      List<int> ids({
        String query = '',
        CountrySpeciesField? column,
        List<(CountrySpeciesField, RuleOperator, String)> rules = const [],
        RuleMatch match = RuleMatch.all,
        CountrySpeciesFilter filter = CountrySpeciesFilter.all,
      }) => [
        for (final row in indonesia.search(
          filter,
          query: query,
          column: column?.index,
          rules: RuleFilter(
            match: match,
            rules: [
              for (final (field, operator, value) in rules)
                FilterRule(
                  field: field.index,
                  operator: operator,
                  value: value,
                ),
            ],
          ),
        ))
          row.id,
      ];
      expect(ids(query: 'pter'), [7]);
      expect(ids(query: 'pter', column: CountrySpeciesField.commonName), []);
      // The country itself is not listed under "Also found in".
      expect(ids(query: 'indonesia'), []);
      const others = CountrySpeciesField.otherCountries;
      expect(ids(rules: [(others, RuleOperator.equals, 'malaysia')]), [
        2,
        3,
        7,
      ]);
      expect(ids(rules: [(others, RuleOperator.doesNotContain, 'Malaysia')]), [
        1,
        4,
        5,
      ]);
      const iucn = CountrySpeciesField.iucn;
      final either = [
        (iucn, RuleOperator.equals, 'EN'),
        (others, RuleOperator.equals, 'Brunei'),
      ];
      expect(ids(rules: either), []);
      expect(ids(rules: either, match: RuleMatch.any), [1, 2]);
      expect(
        ids(
          rules: either,
          match: RuleMatch.any,
          filter: CountrySpeciesFilter.endemic,
        ),
        [1],
      );
    });

    test('the tree starts at orders', () {
      expect(indonesia.tree.map((n) => n.name), ['Rodentia', 'Chiroptera']);
      expect(indonesia.tree.first.speciesCount, 5);
    });
  });

  test('fits a country on both sides of the 180° meridian to one side', () {
    List<List<num>> box(num west, num east) => [
      [west, 50],
      [east, 50],
      [east, 70],
      [west, 70],
      [west, 50],
    ];
    final data = countryMapData({
      'type': 'Topology',
      'arcs': [
        box(30, 180),
        [
          [-180, 60],
          [-170, 60],
          [-170, 65],
          [-180, 60],
        ],
      ],
      'objects': {
        'regions': {
          'geometries': [
            {
              'type': 'MultiPolygon',
              'arcs': [
                [
                  [0],
                ],
                [
                  [1],
                ],
              ],
              'properties': {'mdd_code': 'RU'},
            },
          ],
        },
      },
    }, 'RU')!;
    expect(data.polygons, hasLength(2));
    expect((data.bounds!.west, data.bounds!.east), (30, 180));
    expect(countryMapData(const {'type': 'Topology'}, 'RU'), isNull);
  });

  group('CountryPage', () {
    for (final (name, size) in [
      ('wide', const Size(1280, 1400)),
      ('phone', const Size(390, 2200)),
    ]) {
      testWidgets('shows statistics first on $name screens', (tester) async {
        await pumpPage(tester, size: size);
        expect(find.text('Living species'), findsOneWidget);
        expect(find.text('Endemic species'), findsOneWidget);
        expect(find.text('2 orders · 2 families · 2 genera'), findsOneWidget);
        expect(
          find.text('Includes 2 species predicted to occur here.'),
          findsOneWidget,
        );
        expect(find.text('Species by order'), findsOneWidget);
        expect(find.text('Shares most species with'), findsOneWidget);
        expect(find.text('Malaysia'), findsOneWidget);
        expect(find.byType(SpeciesTile), findsNothing);
      });
    }

    testWidgets('ranking cards line up on wide screens', (tester) async {
      await pumpPage(tester, size: const Size(1280, 1400));
      Rect card(String title) =>
          tester.getRect(find.widgetWithText(CommonCard, title));
      final orders = card('Species by order');
      for (final title in ['Species by family', 'Shares most species with']) {
        expect(card(title).top, orders.top);
        expect(card(title).size, orders.size);
      }
    });

    testWidgets('lists every family in a dialog', (tester) async {
      await pumpPage(
        tester,
        size: const Size(1280, 1400),
        data: CountryData.fromRows('ID', [
          for (var i = 0; i < 12; i++)
            species(i, 'species$i', 'Indonesia', family: 'Family$i'),
        ]),
      );
      expect(find.text('Family9'), findsNothing);
      await tester.tap(find.text('Show all 12'));
      await tester.pumpAndSettle();
      expect(find.text('Family9'), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(find.text('Family9'), findsNothing);
    });

    testWidgets('filters and searches species', (tester) async {
      await pumpPage(tester, size: const Size(1280, 1400));
      await tester.tap(find.text('Species'));
      await tester.pumpAndSettle();
      expect(find.byType(SpeciesTile), findsNWidgets(6));

      await tester.tap(find.text('Predicted 2'));
      await tester.pumpAndSettle();
      expect(find.byType(SpeciesTile), findsNWidgets(2));

      await tester.enterText(find.byType(TextField), 'solus');
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('1 of 2 species'), findsOneWidget);
      expect(find.text('Rattus solus'), findsOneWidget);
      expect(find.byType(SpeciesTile), findsOneWidget);
    });

    testWidgets('a tapped number clears the search and rules', (tester) async {
      await pumpPage(
        tester,
        size: const Size(1280, 1400),
        filter: CountrySpeciesFilter.all,
      );
      await tester.tap(find.text('Rules'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add rule'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'volans');
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(SpeciesTile), findsOneWidget);
      expect(find.text('Rules (1)'), findsOneWidget);

      await tester.tap(find.text('Threatened').first);
      await tester.pumpAndSettle();
      expect(find.byType(SpeciesTile), findsNWidgets(2));
      expect(find.text('Rules'), findsOneWidget);
    });

    testWidgets('lists 20 species until asked for all', (tester) async {
      await pumpPage(
        tester,
        size: const Size(1280, 4000),
        filter: CountrySpeciesFilter.all,
        data: CountryData.fromRows('ID', [
          for (var i = 0; i < 25; i++)
            species(i, 'species$i', 'Indonesia', status: i < 22 ? 'EN' : 'LC'),
        ]),
      );
      expect(find.byType(SpeciesTile), findsNWidgets(20));
      await tester.tap(find.text('Show all 25 species'));
      await tester.pumpAndSettle();
      expect(find.byType(SpeciesTile), findsNWidgets(25));
      expect(find.textContaining('Show all'), findsNothing);

      await tester.tap(find.text('Threatened 22'));
      await tester.pumpAndSettle();
      expect(find.byType(SpeciesTile), findsNWidgets(20));
      expect(find.text('Show all 22 species'), findsOneWidget);
    });

    testWidgets('a number opens the species it counts', (tester) async {
      await pumpPage(tester, size: const Size(1280, 1400));
      await tester.tap(find.text('Threatened'));
      await tester.pumpAndSettle();
      expect(find.byType(SpeciesTile), findsNWidgets(2));
    });

    testWidgets('a number scrolls phones to the species', (tester) async {
      await pumpPage(tester, size: const Size(390, 700));
      expect(find.byType(SpeciesTile), findsNothing);
      await tester.tap(find.text('Extinct species'));
      await tester.pumpAndSettle();
      expect(find.text('Rattus extinctus').hitTestable(), findsOneWidget);
    });

    testWidgets('opens on a filter and shows the classification', (
      tester,
    ) async {
      await pumpPage(
        tester,
        size: const Size(390, 1600),
        filter: CountrySpeciesFilter.known,
      );
      expect(find.byType(SpeciesTile), findsNWidgets(4));
      await tester.tap(find.byTooltip('Classification'));
      await tester.pumpAndSettle();
      expect(find.text('Full classification'), findsOneWidget);
      expect(find.textContaining('Chiroptera'), findsOneWidget);
    });
  });

  testWidgets('species countries open their page', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          countryProvider('ID').overrideWith((ref) async => indonesia),
          countryMapProvider('ID').overrideWith((ref) async => null),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: CountryDistributionText(
              distribution: 'Malaysia|Indonesia?|Domesticated',
            ),
          ),
        ),
      ),
    );
    await tester.tapOnText(find.textRange.ofSubstring('Indonesia?'));
    await tester.pumpAndSettle();
    expect(tester.widget<CountryPage>(find.byType(CountryPage)).code, 'ID');
  });

  testWidgets('tapping the map reports the region under it', (tester) async {
    final tapped = <String>[];
    await tester.runAsync(() async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            vectorBasemapStyleProvider.overrideWith(
              (ref, isDark) => throw StateError('offline'),
            ),
          ],
          child: MaterialApp(
            home: DistributionMapView(
              onRegionTap: tapped.add,
              data: const DistributionMapData(
                bounds: DistributionBounds(
                  west: -20,
                  south: -20,
                  east: 20,
                  north: 20,
                ),
                polygons: [
                  DistributionPolygon(
                    code: 'GA',
                    status: DistributionStatus.known,
                    rings: [
                      [
                        MapCoordinate(-10, -10),
                        MapCoordinate(10, -10),
                        MapCoordinate(10, 10),
                        MapCoordinate(-10, 10),
                        MapCoordinate(-10, -10),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await Future<void>.delayed(const Duration(seconds: 1));
    });
    await tester.pump();
    final center = tester.getCenter(find.byType(DistributionMapView));
    await tester.tapAt(center + const Offset(280, 0));
    await tester.pump(kDoubleTapTimeout * 2);
    expect(tapped, isEmpty);
    await tester.tapAt(center);
    await tester.pump(kDoubleTapTimeout * 2);
    expect(tapped, ['GA']);
  });

  test('a database from before the hybrid tables is replaced', () async {
    final dir = await Directory.systemTemp.createTemp('mdd_schema_test');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/mdd.db');
    final db = sqlite3.sqlite3.open(file.path)
      ..execute('CREATE TABLE mddInfo (version TEXT)')
      ..execute('CREATE TABLE milData (milId TEXT, mddId INT)');
    expect(isDatabaseCurrent(file), isFalse);
    db
      ..execute('ALTER TABLE milData ADD COLUMN milSciName TEXT')
      ..execute('ALTER TABLE milData ADD COLUMN hybridStatus TEXT')
      ..execute('CREATE TABLE milHybridParent (milId TEXT, mddId INT)')
      ..close();
    expect(isDatabaseCurrent(file), isTrue);
  });
}
