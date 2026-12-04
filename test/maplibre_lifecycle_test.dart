import 'package:flutter_test/flutter_test.dart';
import 'package:mdd/screens/shared/maps/maplibre_camera_readiness.dart';

void main() {
  test('camera becomes ready regardless of callback order', () {
    final mapFirst = MapLibreCameraReadiness()
      ..markMapCreated()
      ..markStyleLoaded();
    final styleFirst = MapLibreCameraReadiness()
      ..markStyleLoaded()
      ..markMapCreated();

    expect(mapFirst.claimInitialCamera(), isTrue);
    expect(styleFirst.claimInitialCamera(), isTrue);
    expect(mapFirst.claimInitialCamera(), isFalse);
  });

  test('camera keeps reset requests made before readiness', () {
    final readiness = MapLibreCameraReadiness()..markMapCreated();

    expect(readiness.requestReset(), isFalse);
    readiness.markStyleLoaded();
    expect(readiness.claimInitialCamera(), isTrue);
    expect(readiness.takePendingReset(), isTrue);
  });

  test('camera fits again once on the first idle', () {
    final readiness = MapLibreCameraReadiness();

    expect(readiness.claimIdleCamera(), isFalse);
    readiness
      ..markMapCreated()
      ..markStyleLoaded();
    expect(readiness.claimIdleCamera(), isTrue);
    expect(readiness.claimIdleCamera(), isFalse);
  });

  test('camera stays where the reader moved it', () {
    final readiness = MapLibreCameraReadiness()
      ..markMapCreated()
      ..markStyleLoaded()
      ..markUserInteracted();

    expect(readiness.claimIdleCamera(), isFalse);
  });
}
