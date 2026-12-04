import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mdd/screens/gallery/mil_full_screen_view.dart';
import 'package:mdd/screens/shared/hybrid_badge.dart';
import 'package:mdd/screens/shared/loadings.dart';
import 'package:mdd/services/app_services.dart';
import 'package:mdd/services/database/mdd_query.dart';
import 'package:mdd/services/essential_url.dart';
import 'package:mdd/services/providers/species.dart';

class MilImagesWidget extends ConsumerWidget {
  const MilImagesWidget({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final int mddId = ref.watch(currentMddIDProvider);
    return ref
        .watch(speciesMilImagesProvider(mddId))
        .when(
          data: (List<RandomMilImagesWithTaxonomyResult> data) {
            if (data.isEmpty) return const SizedBox.shrink();
            return MilImagesViewer(data: data, mddId: mddId);
          },
          loading: () => const SimpleLoadingOnly(),
          error: (error, stackTrace) => Text('Error loading images: $error'),
        );
  }
}

class MilImagesViewer extends ConsumerStatefulWidget {
  const MilImagesViewer({super.key, required this.data, this.mddId});

  /// The species' own images, followed by images of crosses it is a parent
  /// of.
  final List<RandomMilImagesWithTaxonomyResult> data;

  /// The species page this is shown on.
  final int? mddId;

  @override
  ConsumerState<MilImagesViewer> createState() => _MilImagesViewerState();
}

class _MilImagesViewerState extends ConsumerState<MilImagesViewer> {
  int _currentIndex = 0;

  void _nextImage() {
    setState(() {
      _currentIndex = (_currentIndex + 1) % widget.data.length;
    });
  }

  void _prevImage() {
    setState(() {
      _currentIndex = (_currentIndex - 1) % widget.data.length;
      if (_currentIndex < 0) _currentIndex += widget.data.length;
    });
  }

  void _openFullScreenView() {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (context) => MilFullScreenView(
          milItem: widget.data[_currentIndex],
          initialImages: widget.data,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mil = widget.data[_currentIndex];
    final hybridKind = mil.hybridKind;
    final hybridCount = widget.data.where((m) => m.hybridKind != null).length;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            alignment: Alignment.center,
            children: [
              GestureDetector(
                onTap: _openFullScreenView,
                child: MilImage(milId: mil.milId),
              ),
              if (hybridKind != null)
                Positioned(
                  top: 12,
                  left: 12,
                  child: HybridBadge(
                    kind: hybridKind,
                    semanticLabel: hybridKind == HybridKind.hybrid
                        ? 'Hybrid image: ${mil.milSciName ?? ''}'
                        : 'Possible hybrid image',
                  ),
                ),
              if (widget.data.length > 1) ...[
                Positioned(
                  left: 8,
                  child: CircleAvatar(
                    backgroundColor: Colors.black54,
                    child: IconButton(
                      icon: const Icon(Icons.chevron_left, color: Colors.white),
                      onPressed: _prevImage,
                    ),
                  ),
                ),
                Positioned(
                  right: 8,
                  child: CircleAvatar(
                    backgroundColor: Colors.black54,
                    child: IconButton(
                      icon: const Icon(
                        Icons.chevron_right,
                        color: Colors.white,
                      ),
                      onPressed: _nextImage,
                    ),
                  ),
                ),
              ],
              if (widget.data.length > 1)
                Positioned(
                  bottom: 12,
                  right: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Theme.of(
                        context,
                      ).colorScheme.surfaceContainer.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      '${_currentIndex + 1} / ${widget.data.length}',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          MilMetadataView(mil: mil, currentMddId: widget.mddId),
          if (hybridCount > 0)
            Padding(
              padding: const EdgeInsets.only(top: 6, left: 4),
              child: Text(
                'Includes $hybridCount hybrid '
                '${hybridCount == 1 ? 'image' : 'images'}.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class MilImage extends StatelessWidget {
  const MilImage({super.key, required this.milId});

  final String milId;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: const BorderRadius.only(
        topLeft: Radius.circular(16),
        topRight: Radius.circular(16),
      ),
      child: Image.asset(
        'assets/mil-images/$milId.webp',
        fit: BoxFit.cover,
        width: double.infinity,
        errorBuilder: (context, error, stackTrace) => const SizedBox(
          height: 300,
          child: Center(child: Icon(Icons.broken_image, size: 64)),
        ),
      ),
    );
  }
}

class MilMetadataView extends StatefulWidget {
  const MilMetadataView({super.key, required this.mil, this.currentMddId});

  final RandomMilImagesWithTaxonomyResult mil;

  /// The species page this is shown on, whose name is not linked in the
  /// hybrid note.
  final int? currentMddId;

  @override
  State<MilMetadataView> createState() => _MilMetadataViewState();
}

class _MilMetadataViewState extends State<MilMetadataView> {
  late TapGestureRecognizer _tapGestureRecognizer;

  @override
  void initState() {
    super.initState();
    _tapGestureRecognizer = TapGestureRecognizer()
      ..onTap = () {
        launchURL(milUrl);
      };
  }

  @override
  void dispose() {
    _tapGestureRecognizer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.tertiary.withAlpha(32),
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(16),
          bottomRight: Radius.circular(16),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.mil.hybridKind != null) ...[
            HybridCallout(item: widget.mil, currentMddId: widget.currentMddId),
            const SizedBox(height: 10),
          ],
          MilMetadataRow(label: 'Location', value: widget.mil.location),
          MilMetadataRow(label: 'Date taken', value: widget.mil.dateTaken),
          MilMetadataRow(label: 'Description', value: widget.mil.description),
          MilMetadataRow(label: 'Distribution', value: widget.mil.distribution),
          const SizedBox(height: 12),
          RichText(
            text: TextSpan(
              style: Theme.of(context).textTheme.bodySmall,
              children: [
                const TextSpan(text: 'Image courtesy of the '),
                TextSpan(
                  text: 'ASM Mammal Images Library',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.secondary,
                  ),
                  recognizer: _tapGestureRecognizer,
                ),
                TextSpan(text: ' · MIL ID: ${widget.mil.milId}'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class MilMetadataRow extends StatelessWidget {
  const MilMetadataRow({super.key, required this.label, required this.value});

  final String label;
  final String? value;

  @override
  Widget build(BuildContext context) {
    if (value == null || value!.isEmpty || value!.toUpperCase() == 'NA') {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 4.0),
      child: RichText(
        text: TextSpan(
          style: Theme.of(context).textTheme.bodyMedium,
          children: [
            TextSpan(
              text: '$label : ',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            TextSpan(text: value),
          ],
        ),
      ),
    );
  }
}
