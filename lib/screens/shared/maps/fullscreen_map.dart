import 'package:material_ui/material_ui.dart';

/// A map with a button in its top-right corner that opens the same map on a
/// screen of its own, and closes it again from there.
///
/// The fullscreen map is built afresh from [child], so it starts from the
/// map's initial view rather than where the reader left the small one.
class FullscreenMap extends StatelessWidget {
  const FullscreenMap({super.key, required this.child, this.legend});

  /// The map, which fills the space it is given.
  final Widget child;

  /// Shown over the top-left of the fullscreen map, since the legend that
  /// sits above the small map is left behind.
  final Widget? legend;

  @override
  Widget build(BuildContext context) {
    final isFullscreen = _FullscreenMapScope.of(context);
    return Stack(
      children: [
        Positioned.fill(child: child),
        Positioned(
          top: 8,
          right: 8,
          child: _FullscreenButton(
            isFullscreen: isFullscreen,
            onPressed: isFullscreen
                ? () => Navigator.of(context).maybePop()
                : () => _open(context),
          ),
        ),
      ],
    );
  }

  void _open(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (context) => _FullscreenMapPage(legend: legend, child: child),
      ),
    );
  }
}

class _FullscreenMapPage extends StatelessWidget {
  const _FullscreenMapPage({required this.child, this.legend});

  final Widget child;
  final Widget? legend;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: colorScheme.surface,
      body: SafeArea(
        child: _FullscreenMapScope(
          child: Stack(
            children: [
              Positioned.fill(child: FullscreenMap(child: child)),
              if (legend != null)
                Positioned(
                  top: 8,
                  left: 8,
                  // Leave room for the exit button in the other corner.
                  right: 64,
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: Material(
                      color: colorScheme.surface.withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: legend,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FullscreenButton extends StatelessWidget {
  const _FullscreenButton({
    required this.isFullscreen,
    required this.onPressed,
  });

  final bool isFullscreen;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.92),
    borderRadius: BorderRadius.circular(8),
    child: IconButton(
      tooltip: isFullscreen ? 'Exit full screen' : 'Full screen',
      visualDensity: VisualDensity.compact,
      onPressed: onPressed,
      icon: Icon(isFullscreen ? Icons.fullscreen_exit : Icons.fullscreen),
    ),
  );
}

/// Marks the map inside the fullscreen page, so its button closes the page
/// instead of opening another.
class _FullscreenMapScope extends InheritedWidget {
  const _FullscreenMapScope({required super.child});

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_FullscreenMapScope>() != null;

  @override
  bool updateShouldNotify(_FullscreenMapScope oldWidget) => false;
}
