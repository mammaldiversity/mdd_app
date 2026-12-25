import 'package:flutter_test/flutter_test.dart';
import 'package:mdd/services/topojson_parser.dart';

void main() {
  group('TopoJsonParser', () {
    test('mddCode maps MDD names to MDD region codes', () {
      expect(TopoJsonParser.mddCode('Bolivia'), 'BO');
      expect(TopoJsonParser.mddCode('United States'), 'US');
      expect(TopoJsonParser.mddCode('Somalia'), 'SO');
      expect(TopoJsonParser.mddCode('Ascension'), 'AC');
      expect(TopoJsonParser.mddCode('Taiwan'), 'TW');
      // Territories listed separately in MDD keep their own region.
      expect(TopoJsonParser.mddCode('French Guiana'), 'GF');
      expect(TopoJsonParser.mddCode('Canary Islands'), 'CNY');
      expect(TopoJsonParser.mddCode('Galápagos Islands'), 'EC-GAL');
      expect(TopoJsonParser.mddCode('Andaman and Nicobar Islands'), 'IN-ANI');
      expect(TopoJsonParser.mddCode('Unknown Country'), isNull);
    });

    test('separates point markers from polygon basemap features', () {
      final topology = _topology();
      ((topology['objects'] as Map)['regions'] as Map)['geometries'].add({
        'type': 'Point',
        'coordinates': [0, 0],
        'properties': {'mdd_code': 'US', 'marker': true},
      });
      expect(
        TopoJsonParser.parseDistribution(topology, 'United States').polygons,
        hasLength(1),
      );
      expect(
        TopoJsonParser.parseDistribution(topology, 'United States').markers,
        hasLength(1),
      );
      final collection = TopoJsonParser.regionsFeatureCollection(topology);
      expect(
        [
          for (final feature in collection['features'] as List)
            ((feature as Map)['properties'] as Map)['mdd_code'],
        ],
        ['US', 'MX'],
      );
    });

    test('parses known and predicted countries with known precedence', () {
      final data = TopoJsonParser.parseDistribution(
        _topology(),
        'United States?, Mexico? | United States',
      );

      expect(data.polygons, hasLength(2));
      expect(data.polygons[0].status, DistributionStatus.known);
      expect(data.polygons[1].status, DistributionStatus.predicted);
      expect(data.bounds?.west, 1);
      expect(data.bounds?.south, 1);
      expect(data.bounds?.east, 4);
      expect(data.bounds?.north, 4);

      final features = data.featureCollection['features'] as List<dynamic>;
      expect(features, hasLength(2));
      expect((features.first as Map)['properties'], {
        'distributionStatus': 'known',
      });
    });

    test('shades countries by heatmap level', () {
      final data = TopoJsonParser.parseLevels(_topology(), {'US': 3, 'MX': 0});
      expect(data.polygons.map((p) => p.level), [3, 0]);
      final features = data.featureCollection['features'] as List<dynamic>;
      expect(((features.first as Map)['properties'] as Map)['level'], 3);
    });

    test('finds the region at a point', () {
      List<MapCoordinate> square(double from, double to) => [
        MapCoordinate(from, from),
        MapCoordinate(to, from),
        MapCoordinate(to, to),
        MapCoordinate(from, to),
        MapCoordinate(from, from),
      ];
      final data = DistributionMapData(
        bounds: null,
        polygons: [
          DistributionPolygon(
            code: 'ZA',
            status: DistributionStatus.known,
            rings: [square(0, 10), square(4, 6)],
          ),
        ],
        markers: const [
          (
            location: MapCoordinate(179.5, 0),
            status: DistributionStatus.known,
            level: null,
            code: 'FJ',
          ),
          (
            location: MapCoordinate(9, 9),
            status: DistributionStatus.known,
            level: null,
            code: 'SZ',
          ),
        ],
      );
      expect(data.regionAt(2, 2), 'ZA');
      // A repeated world, one turn east.
      expect(data.regionAt(362, 2), 'ZA');
      expect(data.regionAt(5, 5), isNull, reason: 'in the hole');
      expect(data.regionAt(30, 2), isNull, reason: 'open sea');
      expect(data.regionAt(9.2, 9, tolerance: 0.5), 'SZ');
      expect(data.regionAt(8, 8, tolerance: 0.5), 'ZA');
      // Across the 180° meridian.
      expect(data.regionAt(-179.8, 0, tolerance: 1), 'FJ');
      expect(data.regionAt(-179.8, 0), isNull);
    });

    test('preserves holes and closes rings', () {
      final topology = _topology(
        geometries: [
          {
            'type': 'Polygon',
            'arcs': [
              [0],
              [1],
            ],
            'properties': {'mdd_code': 'US'},
          },
        ],
        arcs: [
          [
            [0, 0],
            [4, 0],
            [4, 4],
            [0, 4],
          ],
          [
            [1, 1],
            [2, 1],
            [2, 2],
            [1, 2],
          ],
        ],
      );

      final polygon = TopoJsonParser.parseDistribution(
        topology,
        'United States',
      ).polygons.single;

      expect(polygon.rings, hasLength(2));
      expect(polygon.rings.first, hasLength(5));
      expect(polygon.rings.last, hasLength(5));
      expect(
        polygon.rings.first.first.toGeoJson(),
        polygon.rings.first.last.toGeoJson(),
      );
    });

    test('expands every polygon in a multipolygon', () {
      final topology = _topology(
        geometries: [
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
            'properties': {'mdd_code': 'US'},
          },
        ],
      );

      final data = TopoJsonParser.parseDistribution(topology, 'United States');

      expect(data.polygons, hasLength(2));
      expect(
        data.polygons.every((polygon) => polygon.rings.length == 1),
        isTrue,
      );
    });

    test('decodes reversed arcs and a TopoJSON transform', () {
      final topology = _topology(
        geometries: [
          {
            'type': 'Polygon',
            'arcs': [
              [-1],
            ],
            'properties': {'mdd_code': 'US'},
          },
        ],
        arcs: [
          [
            [0, 0],
            [1, 0],
            [0, 1],
          ],
        ],
      );
      topology['transform'] = {
        'scale': [2, 3],
        'translate': [10, 20],
      };

      final ring = TopoJsonParser.parseDistribution(
        topology,
        'United States',
      ).polygons.single.rings.single;

      expect(ring.first.toGeoJson(), [12, 23]);
      expect(ring[1].toGeoJson(), [12, 20]);
      expect(ring[2].toGeoJson(), [10, 20]);
    });

    test('returns empty data for invalid topology and unknown countries', () {
      expect(
        TopoJsonParser.parseDistribution({}, 'United States').polygons,
        isEmpty,
      );
      expect(
        TopoJsonParser.parseDistribution(_topology(), 'Atlantis').polygons,
        isEmpty,
      );
      final malformed = _topology()
        ..['transform'] = {
          'scale': ['invalid'],
          'translate': const [],
        };
      expect(
        () => TopoJsonParser.parseDistribution(malformed, 'United States'),
        returnsNormally,
      );
    });
  });
}

Map<String, dynamic> _topology({
  List<Map<String, dynamic>>? geometries,
  List<List<List<num>>>? arcs,
}) => {
  'type': 'Topology',
  'objects': {
    'regions': {
      'type': 'GeometryCollection',
      'geometries':
          geometries ??
          [
            {
              'type': 'Polygon',
              'arcs': [
                [0],
              ],
              'properties': {'mdd_code': 'US'},
            },
            {
              'type': 'Polygon',
              'arcs': [
                [1],
              ],
              'properties': {'mdd_code': 'MX'},
            },
          ],
    },
  },
  'arcs':
      arcs ??
      [
        [
          [1, 1],
          [2, 1],
          [2, 2],
        ],
        [
          [3, 3],
          [4, 3],
          [4, 4],
        ],
      ],
};
