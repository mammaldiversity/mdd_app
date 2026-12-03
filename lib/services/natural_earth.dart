import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';
import 'package:mdd/services/topojson_parser.dart';

/// The MDD region map: Natural Earth 1:50m map units regrouped to MDD's
/// country distribution regions. Synced from the website with
/// tools/sync_map.dart.
const mddRegionsAsset = 'assets/maps/mdd-regions.topo.json';

/// Attribution for every map drawn from [mddRegionsAsset].
const mddMapAttribution =
    'Natural Earth, modified to match MDD country distribution and '
    'biogeographic boundaries';

class NaturalEarthPolygon {
  const NaturalEarthPolygon({required this.points, required this.holes});

  final List<LatLng> points;
  final List<List<LatLng>> holes;
}

Future<Map<String, dynamic>>? _topology;

/// The decoded MDD region topology, loaded once.
Future<Map<String, dynamic>> loadMddRegionTopology() => _topology ??= rootBundle
    .loadString(mddRegionsAsset)
    .then((source) => Map<String, dynamic>.from(jsonDecode(source) as Map))
    .catchError((Object error) {
      _topology = null;
      throw error;
    });

/// Every MDD region as GeoJSON, the offline basemap.
Future<Map<String, dynamic>> loadNaturalEarthGeoJson() async =>
    TopoJsonParser.regionsFeatureCollection(await loadMddRegionTopology());

Future<List<NaturalEarthPolygon>> loadNaturalEarthPolygons() async {
  final collection = await loadNaturalEarthGeoJson();
  final polygons = <NaturalEarthPolygon>[];
  for (final feature in collection['features'] as List<dynamic>) {
    final geometry =
        (feature as Map<String, dynamic>)['geometry'] as Map<String, dynamic>?;
    if (geometry == null || geometry['type'] != 'Polygon') continue;
    final polygon = _parsePolygon(geometry['coordinates']);
    if (polygon != null) polygons.add(polygon);
  }
  return polygons;
}

NaturalEarthPolygon? _parsePolygon(Object? coordinates) {
  if (coordinates is! List<dynamic>) return null;
  final rings = coordinates
      .map(_parseRing)
      .where((ring) => ring.length >= 3)
      .toList(growable: false);
  if (rings.isEmpty) return null;
  return NaturalEarthPolygon(
    points: rings.first,
    holes: rings.skip(1).toList(growable: false),
  );
}

List<LatLng> _parseRing(Object? coordinates) {
  if (coordinates is! List<dynamic>) return const [];
  return coordinates
      .whereType<List<dynamic>>()
      .where((pair) => pair.length >= 2 && pair[0] is num && pair[1] is num)
      .map(
        (pair) =>
            LatLng((pair[1] as num).toDouble(), (pair[0] as num).toDouble()),
      )
      .toList(growable: false);
}
