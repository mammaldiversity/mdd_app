import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart' as flutter_map;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart' as latlong;
import 'package:maplibre/maplibre.dart';
import 'package:mdd/screens/country/country_page.dart';
import 'package:mdd/screens/shared/card.dart';
import 'package:mdd/screens/shared/maps/fullscreen_map.dart';
import 'package:mdd/screens/shared/maps/map_controls.dart';
import 'package:mdd/screens/shared/maps/maplibre_camera_readiness.dart';
import 'package:mdd/screens/shared/maps/maplibre_gesture_surface.dart';
import 'package:mdd/services/distribution_map_style.dart';
import 'package:mdd/services/natural_earth.dart';
import 'package:mdd/services/providers/map_renderer.dart';
import 'package:mdd/services/topojson_parser.dart';
import 'package:mdd/services/vector_basemap.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:vector_map_tiles/vector_map_tiles.dart' as vmt;

final Future<List<NaturalEarthPolygon>> _naturalEarthPolygons =
    loadNaturalEarthPolygons();

class DistributionMap extends ConsumerStatefulWidget {
  const DistributionMap({super.key, required this.countryDistribution});

  final String? countryDistribution;

  @override
  ConsumerState<DistributionMap> createState() => _DistributionMapState();
}

class _DistributionMapState extends ConsumerState<DistributionMap> {
  DistributionMapData? _data;
  Object? _error;
  bool _isLoading = true;

  /// MDD lists domesticated species' distribution as "Domesticated" rather
  /// than countries, so there is no range to map.
  bool get _isDomesticated =>
      widget.countryDistribution?.trim().toLowerCase() == 'domesticated';

  bool get _hasDistribution {
    final value = widget.countryDistribution;
    return value != null &&
        value.isNotEmpty &&
        value != 'NA' &&
        !_isDomesticated;
  }

  @override
  void initState() {
    super.initState();
    _loadDistribution();
  }

  @override
  void didUpdateWidget(covariant DistributionMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.countryDistribution != widget.countryDistribution) {
      _loadDistribution();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isDomesticated) return const _DomesticatedDistribution();
    if (!_hasDistribution) return const SizedBox.shrink();

    final hasPredicted = widget.countryDistribution!.contains('?');
    return CommonCard(
      title: 'Distribution Map',
      description:
          'Shading and markers identify countries and territories. They do not show exact ranges or observation sites. Select one to see its mammals.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (hasPredicted) ...[
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: _DistributionLegend(),
            ),
            const SizedBox(height: 12),
          ],
          SizedBox(
            height: 300,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: _buildViewport(hasPredicted: hasPredicted),
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: RecenterHint(),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: MddMapSource(),
          ),
        ],
      ),
    );
  }

  Widget _buildViewport({required bool hasPredicted}) {
    if (_isLoading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return const _MapMessage('Unable to load the distribution map.');
    }
    final data = _data;
    if (data == null) return const SizedBox.shrink();
    return FullscreenMap(
      legend: hasPredicted ? const _DistributionLegend() : null,
      child: DistributionMapView(
        data: data,
        onRegionTap: (code) => openCountryPage(context, code),
      ),
    );
  }

  Future<void> _loadDistribution() async {
    final requestedDistribution = widget.countryDistribution;
    if (!_hasDistribution) {
      if (!mounted) return;
      setState(() {
        _data = null;
        _error = null;
        _isLoading = false;
      });
      return;
    }
    setState(() {
      _error = null;
      _isLoading = true;
    });
    try {
      final topology = await loadMddRegionTopology();
      final data = TopoJsonParser.parseDistribution(
        topology,
        requestedDistribution!,
      );
      if (!mounted || widget.countryDistribution != requestedDistribution) {
        return;
      }
      setState(() {
        _data = data;
        _isLoading = false;
      });
    } catch (error) {
      debugPrint('Error loading distribution map: $error');
      if (!mounted || widget.countryDistribution != requestedDistribution) {
        return;
      }
      setState(() {
        _error = error;
        _isLoading = false;
      });
    }
  }
}

/// Countries drawn on whichever map renderer is in use: by known or
/// predicted status, or as a heatmap when [levelColors] is given.
class DistributionMapView extends ConsumerWidget {
  const DistributionMapView({
    super.key,
    required this.data,
    this.levelColors,
    this.worldView = false,
    this.onRegionTap,
  });

  /// Called with the MDD region code of a tapped country or territory.
  final ValueChanged<String>? onRegionTap;

  final bool worldView;

  final DistributionMapData data;

  /// A colour per [DistributionPolygon.level], fewest species first.
  final List<Color>? levelColors;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(mapRendererProvider) == MapRenderer.mapLibre
        ? _MapLibreDistributionMap(
            data: data,
            levelColors: levelColors,
            onRegionTap: onRegionTap,
          )
        : _FlutterMapDistributionMap(
            key: ObjectKey(data),
            worldView: worldView,
            onRegionTap: onRegionTap,
            data: data,
            levelColors: levelColors,
          );
  }
}

class _MapLibreDistributionMap extends ConsumerWidget {
  const _MapLibreDistributionMap({
    required this.data,
    this.levelColors,
    this.onRegionTap,
  });

  final ValueChanged<String>? onRegionTap;

  final DistributionMapData data;
  final List<Color>? levelColors;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final style = DistributionMapStyleService.build(
      isDark: Theme.of(context).brightness == Brightness.dark,
      colorScheme: Theme.of(context).colorScheme,
      data: data,
      levelColors: levelColors,
    );
    return FutureBuilder<DistributionMapStyle>(
      future: style,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const _MapMessage('Unable to prepare the distribution map.');
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final value = snapshot.data!;
        return _MapLibreViewport(
          key: ValueKey(value.json.hashCode),
          data: data,
          onRegionTap: onRegionTap,
          style: value,
        );
      },
    );
  }
}

class _MapLibreViewport extends StatefulWidget {
  const _MapLibreViewport({
    super.key,
    required this.data,
    required this.style,
    this.onRegionTap,
  });

  final ValueChanged<String>? onRegionTap;

  final DistributionMapData data;
  final DistributionMapStyle style;

  @override
  State<_MapLibreViewport> createState() => _MapLibreViewportState();
}

class _MapLibreViewportState extends State<_MapLibreViewport> {
  MapController? _controller;
  final _readiness = MapLibreCameraReadiness();
  late final MapOptions _options = MapOptions(
    initStyle: widget.style.json,
    initCenter: const Geographic(lon: 0, lat: 18),
    initZoom: 1,
    minZoom: 0,
    maxZoom: 16,
    maxPitch: 0,
    gestures: const MapGestures(
      pan: true,
      zoom: true,
      rotate: false,
      pitch: false,
    ),
  );

  bool get _isReady => mounted && _readiness.isReady;

  @override
  void dispose() {
    _controller = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Listener(
        onPointerDown: (_) => _readiness.markUserInteracted(),
        child: MapLibreMap(
          gestureRecognizers: {...mapLibreGestureRecognizers()},
          options: _options,
          onEvent: (event) {
            if (event is MapEventIdle && _readiness.claimIdleCamera()) {
              _fitDistribution();
            }
          },
          onMapCreated: (controller) {
            if (!mounted) return;
            _controller = controller;
            _readiness.markMapCreated();
            _initializeCamera();
          },
          onStyleLoaded: (_) {
            _readiness.markStyleLoaded();
            _initializeCamera();
          },
          children: [
            Positioned.fill(
              child: MapLibreGestureSurface(
                onTap: widget.onRegionTap == null ? null : _handleTap,
              ),
            ),
          ],
        ),
      ),
      Positioned(
        left: 8,
        bottom: 8,
        child: _MapAttribution(basemap: widget.style.basemap),
      ),
      Positioned(
        right: 8,
        bottom: 8,
        child: MapControls(
          onZoomIn: () => _changeZoom(1),
          onZoomOut: () => _changeZoom(-1),
          onReset: _resetCamera,
        ),
      ),
    ],
  );

  void _handleTap(Geographic location, double zoom) {
    final code = widget.data.regionAt(
      location.lon,
      location.lat,
      // MapLibre's zoom levels are for 512 px tiles.
      tolerance: _tapTolerance(zoom, tileSize: 512),
    );
    if (code != null) widget.onRegionTap?.call(code);
  }

  Future<void> _initializeCamera() async {
    if (!_readiness.claimInitialCamera()) return;
    if (_readiness.takePendingReset()) {
      await _resetCamera();
      return;
    }
    await _fitDistribution();
  }

  Future<void> _fitDistribution() async {
    final controller = _controller;
    final bounds = widget.data.bounds;
    if (!_isReady || controller == null) return;
    if (bounds == null) {
      await controller.moveCamera(
        center: const Geographic(lon: 0, lat: 18),
        zoom: 1,
      );
      return;
    }
    await controller.fitBounds(
      bounds: LngLatBounds.fromPoints([
        Geographic(lon: bounds.west, lat: bounds.south),
        Geographic(lon: bounds.east, lat: bounds.north),
      ]),
      padding: const EdgeInsets.all(24),
      webMaxZoom: 8,
    );
  }

  Future<void> _resetCamera() async {
    final controller = _controller;
    if (!_isReady || controller == null) {
      _readiness.requestReset();
      return;
    }
    await _fitDistribution();
  }

  Future<void> _changeZoom(double amount) async {
    final controller = _controller;
    if (!_isReady || controller == null) return;
    await controller.animateCamera(
      zoom: (controller.getCamera().zoom + amount).clamp(1, 16).toDouble(),
      nativeDuration: const Duration(milliseconds: 200),
    );
  }
}

/// How far from a territory's marker a tap still counts, in degrees: about a
/// fingertip on screen at any zoom.
double _tapTolerance(double zoom, {required int tileSize}) =>
    12 * 360 / (tileSize * math.pow(2, zoom));

/// The distribution drawn with `flutter_map`: the only renderer on desktop,
/// and the stand-in for a MapLibre map that failed on mobile.
///
/// On desktop the basemap is OpenFreeMap vector tiles, with the bundled
/// Natural Earth countries drawn while the style loads or when it fails.
/// As a mobile fallback it draws only Natural Earth, because the failure is
/// usually a missing network.
class _FlutterMapDistributionMap extends ConsumerStatefulWidget {
  const _FlutterMapDistributionMap({
    super.key,
    required this.data,
    this.levelColors,
    required this.worldView,
    this.onRegionTap,
  });
  final ValueChanged<String>? onRegionTap;
  final bool worldView;

  final DistributionMapData data;
  final List<Color>? levelColors;

  @override
  ConsumerState<_FlutterMapDistributionMap> createState() =>
      _FlutterMapDistributionMapState();
}

class _FlutterMapDistributionMapState
    extends ConsumerState<_FlutterMapDistributionMap> {
  final _controller = flutter_map.MapController();

  /// Whether the mouse is over a region that opens on click.
  final _isOverRegion = ValueNotifier(false);

  @override
  void dispose() {
    _isOverRegion.dispose();
    super.dispose();
  }

  String? _regionAt(latlong.LatLng point) => widget.data.regionAt(
    point.longitude,
    point.latitude,
    tolerance: _tapTolerance(_controller.camera.zoom, tileSize: 256),
  );

  void _handleTap(latlong.LatLng point) {
    final code = _regionAt(point);
    if (code != null) widget.onRegionTap?.call(code);
  }

  @override
  Widget build(
    BuildContext context,
  ) => FutureBuilder<List<NaturalEarthPolygon>>(
    future: _naturalEarthPolygons,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return const _MapMessage('Unable to load the offline map.');
      }
      if (!snapshot.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final colorScheme = Theme.of(context).colorScheme;
      // Keep a single world across the statistics map, independent of which
      // regions have data. Species views still fit their own distribution.
      final bounds = widget.worldView
          ? flutter_map.LatLngBounds(
              const latlong.LatLng(-56, -180),
              const latlong.LatLng(75, 180),
            )
          : _flutterBounds(widget.data.bounds);
      final fit = bounds == null
          ? null
          : flutter_map.CameraFit.bounds(
              bounds: bounds,
              padding: widget.worldView
                  ? EdgeInsets.zero
                  : const EdgeInsets.all(24),
            );
      final isDark = Theme.of(context).brightness == Brightness.dark;
      final vectorStyle = mapLibreIsExpected
          ? null
          : ref.watch(vectorBasemapStyleProvider(isDark));
      final loadedStyle = vectorStyle?.value;
      return Stack(
        children: [
          ValueListenableBuilder(
            valueListenable: _isOverRegion,
            builder: (context, isOverRegion, map) => MouseRegion(
              cursor: isOverRegion
                  ? SystemMouseCursors.click
                  : MouseCursor.defer,
              child: map,
            ),
            child: flutter_map.FlutterMap(
              mapController: _controller,
              options: flutter_map.MapOptions(
                initialCenter: const latlong.LatLng(18, 0),
                initialZoom: 1,
                // The default is a light grey, which shows as the sea on the
                // dark offline map.
                backgroundColor: colorScheme.surface,
                minZoom: 0,
                maxZoom: 16,
                interactionOptions: const flutter_map.InteractionOptions(
                  flags:
                      flutter_map.InteractiveFlag.all &
                      ~flutter_map.InteractiveFlag.rotate,
                ),
                initialCameraFit: fit,
                onTap: widget.onRegionTap == null
                    ? null
                    : (_, point) => _handleTap(point),
                onPointerHover: widget.onRegionTap == null
                    ? null
                    : (_, point) =>
                          _isOverRegion.value = _regionAt(point) != null,
              ),
              children: [
                ColoredBox(color: colorScheme.surface),
                if (loadedStyle != null)
                  vmt.VectorTileLayer(
                    theme: loadedStyle.theme,
                    sprites: loadedStyle.sprites,
                    tileProviders: loadedStyle.providers,
                  )
                else
                  flutter_map.PolygonLayer(
                    polygons: [
                      for (final polygon in snapshot.data!)
                        flutter_map.Polygon(
                          points: polygon.points,
                          holePointsList: polygon.holes,
                          color: colorScheme.surfaceContainerHighest,
                          borderColor: colorScheme.outlineVariant,
                          borderStrokeWidth: 0.6,
                        ),
                    ],
                  ),
                flutter_map.PolygonLayer(
                  polygons: [
                    for (final polygon in widget.data.polygons)
                      flutter_map.Polygon(
                        points: [
                          for (final point in polygon.rings.first)
                            latlong.LatLng(point.latitude, point.longitude),
                        ],
                        holePointsList: [
                          for (final ring in polygon.rings.skip(1))
                            [
                              for (final point in ring)
                                latlong.LatLng(point.latitude, point.longitude),
                            ],
                        ],
                        color: _fillColor(polygon),
                        borderColor: _outlineColor(polygon.status),
                        borderStrokeWidth: widget.levelColors == null ? 1 : 0.5,
                      ),
                  ],
                ),
                if (widget.data.markers.isNotEmpty)
                  flutter_map.CircleLayer(
                    circles: [
                      for (final marker in widget.data.markers)
                        flutter_map.CircleMarker(
                          point: latlong.LatLng(
                            marker.location.latitude,
                            marker.location.longitude,
                          ),
                          radius: widget.levelColors == null ? 5 : 3,
                          borderColor: Colors.white,
                          borderStrokeWidth: 1,
                          color:
                              widget.levelColors?[marker.level ?? 0] ??
                              _statusOutlineColor(marker.status),
                        ),
                    ],
                  ),
              ],
            ),
          ),
          Positioned(
            left: 8,
            bottom: 8,
            child: switch (vectorStyle) {
              null => _OfflineMapNotice(
                onRetry: () =>
                    ref.read(mapRendererProvider.notifier).retryMapLibre(),
              ),
              AsyncValue(hasValue: true) => const _MapAttribution(
                basemap: DistributionBasemap.openFreeMap,
              ),
              AsyncValue(hasError: true) => _OfflineMapNotice(
                onRetry: () =>
                    ref.invalidate(vectorBasemapStyleProvider(isDark)),
              ),
              _ => const _MapAttribution(
                basemap: DistributionBasemap.naturalEarth,
              ),
            },
          ),
          Positioned(
            right: 8,
            bottom: 8,
            child: MapControls(
              onZoomIn: () => _controller.move(
                _controller.camera.center,
                (_controller.camera.zoom + 1).clamp(1, 16).toDouble(),
              ),
              onZoomOut: () => _controller.move(
                _controller.camera.center,
                (_controller.camera.zoom - 1).clamp(1, 16).toDouble(),
              ),
              onReset: () {
                if (fit == null) {
                  _controller.move(const latlong.LatLng(18, 0), 1);
                } else {
                  _controller.fitCamera(fit);
                }
              },
            ),
          ),
        ],
      );
    },
  );

  flutter_map.LatLngBounds? _flutterBounds(DistributionBounds? bounds) {
    if (bounds == null) return null;
    return flutter_map.LatLngBounds(
      latlong.LatLng(bounds.south, bounds.west),
      latlong.LatLng(bounds.north, bounds.east),
    );
  }

  Color _fillColor(DistributionPolygon polygon) {
    final levelColors = widget.levelColors;
    if (levelColors != null) {
      return levelColors[(polygon.level ?? 0).clamp(0, levelColors.length - 1)]
          .withValues(alpha: DistributionMapStyleService.heatOpacity);
    }
    return switch (polygon.status) {
      DistributionStatus.known =>
        DistributionMapStyleService.knownColor.withValues(alpha: 0.5),
      DistributionStatus.predicted =>
        DistributionMapStyleService.predictedColor.withValues(alpha: 0.5),
    };
  }

  Color _outlineColor(DistributionStatus status) {
    final levelColors = widget.levelColors;
    if (levelColors != null) return levelColors.last;
    return _statusOutlineColor(status);
  }

  Color _statusOutlineColor(DistributionStatus status) => switch (status) {
    DistributionStatus.known => DistributionMapStyleService.knownColor,
    DistributionStatus.predicted =>
      DistributionMapStyleService.predictedOutlineColor,
  };
}

class _MapAttribution extends StatelessWidget {
  const _MapAttribution({required this.basemap});

  final DistributionBasemap basemap;

  @override
  Widget build(BuildContext context) {
    final isNaturalEarth = basemap == DistributionBasemap.naturalEarth;
    return Material(
      color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.9),
      borderRadius: BorderRadius.circular(4),
      child: InkWell(
        onTap: () => launchUrl(
          Uri.parse(
            isNaturalEarth
                ? 'https://www.naturalearthdata.com/'
                : 'https://openfreemap.org/',
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: Text(
            isNaturalEarth
                ? 'Natural Earth (modified)'
                : '© OpenStreetMap contributors · OpenFreeMap',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ),
    );
  }
}

class _OfflineMapNotice extends StatelessWidget {
  const _OfflineMapNotice({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.9),
    borderRadius: BorderRadius.circular(4),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(width: 6),
        const Icon(Icons.cloud_off_outlined, size: 18),
        const SizedBox(width: 6),
        Text(
          'Natural Earth (modified) · offline',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        IconButton(
          tooltip: 'Try the detailed map again',
          visualDensity: VisualDensity.compact,
          onPressed: onRetry,
          icon: const Icon(Icons.refresh, size: 18),
        ),
      ],
    ),
  );
}

/// The distribution panel for a domesticated species, which has no native
/// range to map.
class _DomesticatedDistribution extends StatelessWidget {
  const _DomesticatedDistribution();

  @override
  Widget build(BuildContext context) {
    return CommonCard(
      title: 'Distribution Map',
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        child: Center(
          child: Text(
            'Domesticated',
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
      ),
    );
  }
}

class _MapMessage extends StatelessWidget {
  const _MapMessage(this.message);

  final String message;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Theme.of(context).colorScheme.surfaceContainerLow,
    child: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(message, textAlign: TextAlign.center),
      ),
    ),
  );
}

class _DistributionLegend extends StatelessWidget {
  const _DistributionLegend();

  @override
  Widget build(BuildContext context) => const Wrap(
    spacing: 16,
    runSpacing: 8,
    children: [
      _LegendItem(color: DistributionMapStyleService.knownColor, text: 'Known'),
      _LegendItem(
        color: DistributionMapStyleService.predictedColor,
        text: 'Predicted distribution',
        borderColor: DistributionMapStyleService.predictedOutlineColor,
      ),
    ],
  );
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({
    required this.color,
    required this.text,
    this.borderColor,
  });

  final Color color;
  final String text;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 12,
        height: 12,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: borderColor == null
              ? null
              : Border.all(color: borderColor!, width: 1),
        ),
      ),
      const SizedBox(width: 6),
      Text(text, style: Theme.of(context).textTheme.bodySmall),
    ],
  );
}
