import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mdd/services/mdd_region_codes.g.dart';
import 'package:mdd/services/natural_earth.dart';
import 'package:mdd/services/topojson_parser.dart';
import 'package:sqlite3/sqlite3.dart';

/// The bundled MDD region map must cover every name MDD uses, with the
/// regions MDD lists separately drawn on their own.
void main() {
  final topology =
      jsonDecode(File(mddRegionsAsset).readAsStringSync())
          as Map<String, dynamic>;
  final shapes = TopoJsonParser.parseCountryShapes(topology);
  final markers = {
    for (final geometry
        in ((topology['objects'] as Map)['regions'] as Map)['geometries']
            as List)
      if ((geometry as Map)['type'] == 'Point')
        (geometry['properties'] as Map)['mdd_code'] as String,
  };

  test('all point territories are rendered on heatmaps', () {
    final pointOnly = markers.difference(shapes.keys.toSet());
    expect(pointOnly, containsAll(['GI', 'SBA']));
    expect(pointOnly, hasLength(15));
    final map = TopoJsonParser.parseLevels(topology, {
      for (final code in pointOnly) code: 1,
    });
    expect(map.markers, hasLength(pointOnly.length));
  });

  const dbPath = 'assets/data/mdd.db';
  test('every country distribution name in the database is drawable', () {
    final db = sqlite3.open(dbPath, mode: OpenMode.readOnly);
    addTearDown(db.close);
    final names = <String>{};
    for (final row in db.select('SELECT countryDistribution FROM taxonomy')) {
      for (final value in ((row.columnAt(0) as String?) ?? '').split('|')) {
        final name = value.trim().replaceFirst(RegExp(r'\?+$'), '').trim();
        if (name.isEmpty || name == 'NA' || name == 'Domesticated') continue;
        names.add(name);
      }
    }
    bool drawable(String? code) =>
        code != null && (shapes.containsKey(code) || markers.contains(code));
    final missing = [
      for (final name in names)
        if (!drawable(TopoJsonParser.mddCode(name))) name,
    ];
    expect(missing, isEmpty);
  }, skip: File(dbPath).existsSync() ? false : '$dbPath is generated locally');

  test('every generated region code has a shape or a marker', () {
    for (final code in mddRegionCodes.values.toSet()) {
      expect(
        shapes.containsKey(code) || markers.contains(code),
        isTrue,
        reason: code,
      );
    }
  });

  test('territories and disputed areas follow MDD, not sovereignty', () {
    for (final code in [
      'AD',
      'GG',
      'IM',
      'JE',
      'MC',
      'SM',
      'VA',
      'GF',
      'AZO',
      'MAD',
      'CNY',
      'EC-GAL',
      'IN-ANI',
      'TW',
      'EH',
      'MF',
    ]) {
      expect(shapes.containsKey(code), isTrue, reason: code);
    }
    final france = TopoJsonParser.parseDistribution(topology, 'France');
    expect(france.bounds!.west, greaterThan(-10)); // no French Guiana
    final ukraine = TopoJsonParser.parseDistribution(topology, 'Ukraine');
    expect(ukraine.bounds!.south, lessThan(45)); // includes Crimea
    for (final code in ['CN-TW', '-99']) {
      expect(shapes.containsKey(code), isFalse, reason: code);
    }
  });
}
