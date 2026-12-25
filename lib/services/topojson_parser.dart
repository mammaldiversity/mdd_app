import 'dart:math' as math;

import 'package:mdd/services/regions.dart';
import 'package:mdd/services/mdd_region_codes.g.dart';

enum DistributionStatus { known, predicted }

class MapCoordinate {
  const MapCoordinate(this.longitude, this.latitude);

  final double longitude;
  final double latitude;

  List<double> toGeoJson() => [longitude, latitude];
}

class DistributionPolygon {
  const DistributionPolygon({
    required this.rings,
    required this.status,
    this.level,
    this.code,
  });

  /// The MDD region code, for finding the region at a tapped point.
  final String? code;

  final List<List<MapCoordinate>> rings;
  final DistributionStatus status;

  /// The heatmap class of a country, 0 for the fewest species; null on a
  /// species map.
  final int? level;
}

typedef DistributionPoint = ({
  MapCoordinate location,
  DistributionStatus status,
  int? level,
  String code,
});

class DistributionBounds {
  const DistributionBounds({
    required this.west,
    required this.south,
    required this.east,
    required this.north,
  });

  final double west;
  final double south;
  final double east;
  final double north;
}

class DistributionMapData {
  const DistributionMapData({
    required this.polygons,
    required this.bounds,
    this.markers = const [],
  });

  final List<DistributionPolygon> polygons;
  final DistributionBounds? bounds;
  final List<DistributionPoint> markers;

  /// The MDD region code drawn at a point, or null over open sea and
  /// unshaded land. Markers within [tolerance] degrees win over polygons, as
  /// they are drawn on top and are hard to hit exactly.
  String? regionAt(double longitude, double latitude, {double tolerance = 0}) {
    // Maps that repeat the world report longitudes past 180.
    final lon = (longitude + 180) % 360 - 180;
    final shrink = math.cos(latitude * math.pi / 180);
    String? nearest;
    var nearestDistance = tolerance;
    for (final marker in markers) {
      var dx = (marker.location.longitude - lon).abs();
      if (dx > 180) dx = 360 - dx;
      final dy = marker.location.latitude - latitude;
      final distance = math.sqrt(dx * dx * shrink * shrink + dy * dy);
      if (distance <= nearestDistance) {
        nearest = marker.code;
        nearestDistance = distance;
      }
    }
    if (nearest != null) return nearest;
    for (final polygon in polygons) {
      if (polygon.code == null || polygon.rings.isEmpty) continue;
      if (_isInside(polygon.rings.first, lon, latitude) &&
          !polygon.rings
              .skip(1)
              .any((hole) => _isInside(hole, lon, latitude))) {
        return polygon.code;
      }
    }
    return null;
  }

  /// Whether a ring encloses a point, by counting the edges to its east.
  static bool _isInside(List<MapCoordinate> ring, double lon, double lat) {
    var inside = false;
    for (var i = 0, j = ring.length - 1; i < ring.length; j = i++) {
      final a = ring[i];
      final b = ring[j];
      if ((a.latitude > lat) != (b.latitude > lat) &&
          lon <
              (b.longitude - a.longitude) *
                      (lat - a.latitude) /
                      (b.latitude - a.latitude) +
                  a.longitude) {
        inside = !inside;
      }
    }
    return inside;
  }

  Map<String, dynamic> get featureCollection => {
    'type': 'FeatureCollection',
    'features': [
      for (final marker in markers)
        {
          'type': 'Feature',
          'properties': {
            'distributionStatus': marker.status.name,
            'level': ?marker.level,
          },
          'geometry': {
            'type': 'Point',
            'coordinates': marker.location.toGeoJson(),
          },
        },
      for (var index = 0; index < polygons.length; index++)
        {
          'type': 'Feature',
          'id': index,
          'properties': {
            'distributionStatus': polygons[index].status.name,
            'level': ?polygons[index].level,
          },
          'geometry': {
            'type': 'Polygon',
            'coordinates': [
              for (final ring in polygons[index].rings)
                [for (final point in ring) point.toGeoJson()],
            ],
          },
        },
    ],
  };
}

/// Reads the MDD region map (assets/maps/mdd-regions.topo.json).
///
/// Every region carries `mdd_code`, the MDD region code that
/// [mddRegionCodes] gives for an MDD country distribution name, so overseas
/// territories and island groups listed separately in MDD (French Guiana,
/// the Azores, the Canary Islands...) are shaded on their own.
class TopoJsonParser {
  /// The TopoJSON object that holds the MDD regions.
  static const regionsObject = 'regions';

  /// The MDD region code for an MDD country distribution name.
  static String? mddCode(String mddName) => mddRegionCodes[mddName.trim()];

  static DistributionMapData parseDistribution(
    Map<String, dynamic> json,
    String countryDistribution,
  ) {
    final records = regionRecords(countryDistribution);
    final knownCountries = records.keys.where((c) => !records[c]!).toSet();
    final predictedCountries = records.keys.where((c) => records[c]!).toSet();

    final loadedPolygons = <DistributionPolygon>[
      for (final MapEntry(key: code, value: shapes) in parseCountryShapes(
        json,
        {...knownCountries, ...predictedCountries},
      ).entries)
        for (final rings in shapes)
          DistributionPolygon(
            code: code,
            rings: rings,
            status: knownCountries.contains(code)
                ? DistributionStatus.known
                : DistributionStatus.predicted,
          ),
    ];
    return _assemble(json, loadedPolygons, records, const {});
  }

  static DistributionMapData _assemble(
    Map<String, dynamic> json,
    List<DistributionPolygon> polygons,
    Map<String, bool> records,
    Map<String, int> levels,
  ) {
    final markers = <DistributionPoint>[];
    final objects = json['objects'];
    final regions = objects is Map ? objects[regionsObject] : null;
    final features = regions is Map ? regions['geometries'] : null;
    if (features is List) {
      for (final feature in features) {
        if (feature is! Map || feature['type'] != 'Point') continue;
        final props = feature['properties'];
        final code = props is Map ? props['mdd_code'] : null;
        final xy = feature['coordinates'];
        if (code is! String) continue;
        if (!records.containsKey(code) && !levels.containsKey(code)) continue;
        if (xy is! List || xy.length < 2 || xy[0] is! num || xy[1] is! num) {
          continue;
        }
        markers.add((
          location: _applyTransform(
            (xy[0] as num).toDouble(),
            (xy[1] as num).toDouble(),
            json['transform'] as Map<String, dynamic>?,
          ),
          status: records[code] == true
              ? DistributionStatus.predicted
              : DistributionStatus.known,
          level: levels[code],
          code: code,
        ));
      }
    }
    return DistributionMapData(
      polygons: polygons,
      markers: markers,
      bounds: _boundsFor(polygons, markers),
    );
  }

  /// Regions shaded by heatmap class, from MDD region code to class.
  static DistributionMapData parseLevels(
    Map<String, dynamic> json,
    Map<String, int> levels,
  ) {
    final loadedPolygons = <DistributionPolygon>[
      for (final MapEntry(key: code, value: shapes) in parseCountryShapes(
        json,
        levels.keys.toSet(),
      ).entries)
        for (final rings in shapes)
          DistributionPolygon(
            code: code,
            rings: rings,
            status: DistributionStatus.known,
            level: levels[code],
          ),
    ];
    return _assemble(json, loadedPolygons, const {}, levels);
  }

  /// Every region polygon as a GeoJSON FeatureCollection, for drawing the
  /// regions as a basemap.
  static Map<String, dynamic> regionsFeatureCollection(
    Map<String, dynamic> json,
  ) => {
    'type': 'FeatureCollection',
    'features': [
      for (final MapEntry(key: code, value: shapes) in parseCountryShapes(
        json,
      ).entries)
        for (final rings in shapes)
          {
            'type': 'Feature',
            'properties': {'mdd_code': code},
            'geometry': {
              'type': 'Polygon',
              'coordinates': [
                for (final ring in rings)
                  [for (final point in ring) point.toGeoJson()],
              ],
            },
          },
    ],
  };

  /// The polygons, each a list of rings, of every region in [codes] (every
  /// region when null) that the topology has, keyed by MDD region code.
  /// Point markers for small islands are skipped.
  static Map<String, List<List<List<MapCoordinate>>>> parseCountryShapes(
    Map<String, dynamic> json, [
    Set<String>? codes,
  ]) {
    final shapes = <String, List<List<List<MapCoordinate>>>>{};
    if (json['type'] != 'Topology') return shapes;

    final objects = json['objects'];
    if (objects is! Map || objects[regionsObject] is! Map) return shapes;

    final topologyObject = objects[regionsObject] as Map;
    final geometries = topologyObject['geometries'];
    final topoArcs = json['arcs'];
    if (geometries is! List || topoArcs is! List) return shapes;
    final transformValue = json['transform'];
    final transform = transformValue is Map
        ? Map<String, dynamic>.from(transformValue)
        : null;

    List<MapCoordinate> decodeArc(int arcIndex) {
      final isReversed = arcIndex < 0;
      final actualIndex = isReversed ? ~arcIndex : arcIndex;
      if (actualIndex < 0 || actualIndex >= topoArcs.length) return const [];
      final arc = topoArcs[actualIndex];
      if (arc is! List) return const [];
      final points = <MapCoordinate>[];
      var x = 0.0;
      var y = 0.0;
      for (var coord in arc) {
        if (coord is! List ||
            coord.length < 2 ||
            coord[0] is! num ||
            coord[1] is! num) {
          continue;
        }
        if (transform == null) {
          x = (coord[0] as num).toDouble();
          y = (coord[1] as num).toDouble();
        } else {
          x += (coord[0] as num).toDouble();
          y += (coord[1] as num).toDouble();
        }
        final point = _applyTransform(x, y, transform);
        // Antarctica closes along the pole from +180 to -180. Subdivide
        // that edge so shortest-path projections don't wrap it to zero.
        if (point.latitude < -89 && points.isNotEmpty) {
          final previous = points.last;
          final delta = point.longitude - previous.longitude;
          if (previous.latitude < -89 && delta.abs() > 359) {
            for (var i = 1; i < 4; i++) {
              points.add(
                MapCoordinate(
                  previous.longitude + delta * i / 4,
                  previous.latitude +
                      (point.latitude - previous.latitude) * i / 4,
                ),
              );
            }
          }
        }
        points.add(point);
      }
      return isReversed ? points.reversed.toList() : points;
    }

    List<MapCoordinate> decodeRing(Object? arcIndexes) {
      if (arcIndexes is! List) return const [];
      final ring = <MapCoordinate>[];
      for (final value in arcIndexes) {
        if (value is! int) continue;
        final arc = decodeArc(value);
        if (arc.isEmpty) continue;
        final startsAtPreviousEnd =
            ring.isNotEmpty && _samePoint(ring.last, arc.first);
        ring.addAll(startsAtPreviousEnd ? arc.skip(1) : arc);
      }
      if (ring.length >= 3 && !_samePoint(ring.first, ring.last)) {
        ring.add(ring.first);
      }
      return ring;
    }

    List<List<MapCoordinate>>? decodePolygon(Object? polygonArcs) {
      if (polygonArcs is! List) return null;
      final rings = polygonArcs
          .map(decodeRing)
          .where((ring) => ring.length >= 4)
          .toList(growable: false);
      return rings.isEmpty ? null : rings;
    }

    for (var feature in geometries) {
      if (feature is! Map) continue;
      final properties = feature['properties'] as Map? ?? const {};
      final code = properties['mdd_code'];
      if (code is! String) continue;
      if (codes != null && !codes.contains(code)) continue;
      if (feature['type'] != 'Polygon' && feature['type'] != 'MultiPolygon') {
        continue;
      }

      final arcs = feature['arcs'];
      final countryShapes = shapes.putIfAbsent(code, () => []);
      if (feature['type'] == 'Polygon') {
        final polygon = decodePolygon(arcs);
        if (polygon != null) countryShapes.add(polygon);
      } else if (feature['type'] == 'MultiPolygon' && arcs is List) {
        for (final polygonArcs in arcs) {
          final polygon = decodePolygon(polygonArcs);
          if (polygon != null) countryShapes.add(polygon);
        }
      }
    }
    return shapes;
  }

  static MapCoordinate _applyTransform(
    double x,
    double y,
    Map<String, dynamic>? transform,
  ) {
    if (transform == null) return MapCoordinate(x, y);
    final scale = transform['scale'];
    final translate = transform['translate'];
    if (scale is! List ||
        scale.length < 2 ||
        scale[0] is! num ||
        scale[1] is! num ||
        translate is! List ||
        translate.length < 2 ||
        translate[0] is! num ||
        translate[1] is! num) {
      return MapCoordinate(x, y);
    }
    return MapCoordinate(
      x * (scale[0] as num).toDouble() + (translate[0] as num).toDouble(),
      y * (scale[1] as num).toDouble() + (translate[1] as num).toDouble(),
    );
  }

  static bool _samePoint(MapCoordinate first, MapCoordinate second) =>
      first.longitude == second.longitude && first.latitude == second.latitude;

  static DistributionBounds? _boundsFor(
    List<DistributionPolygon> polygons,
    List<DistributionPoint> markers,
  ) {
    final points = polygons
        .expand((polygon) => polygon.rings.expand((e) => e))
        .followedBy(markers.map((m) => m.location));
    final iterator = points.iterator;
    if (!iterator.moveNext()) return null;
    var west = iterator.current.longitude;
    var east = west;
    var south = iterator.current.latitude;
    var north = south;
    while (iterator.moveNext()) {
      final point = iterator.current;
      if (point.longitude < west) west = point.longitude;
      if (point.longitude > east) east = point.longitude;
      if (point.latitude < south) south = point.latitude;
      if (point.latitude > north) north = point.latitude;
    }
    if (west == east) {
      west -= 0.5;
      east += 0.5;
    }
    if (north == south) {
      north += 0.5;
      south -= 0.5;
    }
    return DistributionBounds(
      west: west,
      south: south,
      east: east,
      north: north,
    );
  }
}
