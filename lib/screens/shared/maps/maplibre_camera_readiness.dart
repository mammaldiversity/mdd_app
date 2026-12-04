class MapLibreCameraReadiness {
  bool _mapCreated = false;
  bool _styleLoaded = false;
  bool _initialCameraPending = true;
  bool _resetPending = false;
  bool _idleCameraPending = true;

  bool get isReady => _mapCreated && _styleLoaded;

  void markMapCreated() => _mapCreated = true;

  void markStyleLoaded() => _styleLoaded = true;

  bool claimInitialCamera() {
    if (!isReady || !_initialCameraPending) return false;
    _initialCameraPending = false;
    return true;
  }

  /// The reader has touched the map, so the camera is theirs and the fit
  /// on the first idle must not move it.
  void markUserInteracted() => _idleCameraPending = false;

  /// Whether to fit the camera again when the map first becomes idle.
  ///
  /// On iOS an inline style loads while the native view has no size yet,
  /// so the first fit has nothing to fit into and the map stays at its
  /// initial zoom. By the first idle the view is laid out.
  bool claimIdleCamera() {
    if (!isReady || !_idleCameraPending) return false;
    _idleCameraPending = false;
    return true;
  }

  bool requestReset() {
    if (!isReady) {
      _resetPending = true;
      return false;
    }
    return true;
  }

  bool takePendingReset() {
    if (!_resetPending) return false;
    _resetPending = false;
    return true;
  }
}
