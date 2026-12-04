import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mdd/screens/taxon/species.dart';
import 'package:mdd/services/database/database.dart'
    hide RandomMilImagesWithTaxonomyResult;
import 'package:mdd/services/database/mdd_query.dart';
import 'package:mdd/services/providers/species.dart';

/// How a MIL image is labelled as a hybrid.
enum HybridKind {
  /// MIL names the image as a cross, e.g. `Ursus arctos × maritimus`.
  hybrid,

  /// The image is of one species, but its description says it may be a
  /// hybrid.
  possible,
}

/// The label for an image, from the `effectiveHybrid` column of the MIL
/// queries. Null when the image is not labelled.
HybridKind? hybridKindOf(String? effectiveHybrid) {
  switch (effectiveHybrid) {
    case 'hybrid':
      return HybridKind.hybrid;
    case 'possible':
      return HybridKind.possible;
    default:
      return null;
  }
}

extension MilHybrid on RandomMilImagesWithTaxonomyResult {
  HybridKind? get hybridKind => hybridKindOf(effectiveHybrid);

  /// The species name, or the cross name for a hybrid with no species.
  String get displayName {
    final speciesName = '${genus ?? ''} ${specificEpithet ?? ''}'.trim();
    if (speciesName.isNotEmpty) return speciesName;
    return milSciName ?? '';
  }
}

/// A pill marking an image as a hybrid or a possible hybrid.
///
/// A hybrid gets a filled pill, a possible hybrid an outlined one. Tertiary
/// colours keep it apart from the red uncertain-identification marker.
class HybridBadge extends StatelessWidget {
  const HybridBadge({
    super.key,
    required this.kind,
    this.compact = false,
    this.semanticLabel,
  });

  final HybridKind kind;
  final bool compact;
  final String? semanticLabel;

  String get label => kind == HybridKind.hybrid ? 'Hybrid' : 'Possible hybrid';

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isHybrid = kind == HybridKind.hybrid;
    final foreground = isHybrid
        ? colorScheme.onTertiaryContainer
        : colorScheme.onSurface;
    final fontSize = compact ? 11.0 : 13.0;

    return Semantics(
      container: true,
      label: semanticLabel ?? '$label image',
      excludeSemantics: true,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 8 : 10,
          vertical: compact ? 3 : 5,
        ),
        decoration: BoxDecoration(
          color: isHybrid
              ? colorScheme.tertiaryContainer
              : colorScheme.surface.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: colorScheme.tertiary, width: 1.2),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: foreground,
            fontSize: fontSize,
            fontWeight: FontWeight.w700,
            height: 1.2,
          ),
        ),
      ),
    );
  }
}

/// A one-line note shown with an image's metadata: "Hybrid: *Ursus arctos* ×
/// *U. maritimus*" or "Possible hybrid".
///
/// Each parent other than [currentMddId] links to its species page.
class HybridCallout extends ConsumerWidget {
  const HybridCallout({super.key, required this.item, this.currentMddId});

  final RandomMilImagesWithTaxonomyResult item;

  /// The species page this is shown on, whose name is not linked.
  final int? currentMddId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kind = item.hybridKind;
    if (kind == null) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final baseStyle = theme.textTheme.bodyMedium?.copyWith(
      color: colorScheme.onSurface,
    );

    final List<Widget> content;
    if (kind == HybridKind.possible) {
      content = [
        Text(
          'Possible hybrid',
          style: baseStyle?.copyWith(fontWeight: FontWeight.w600),
        ),
      ];
    } else {
      final parents =
          ref.watch(hybridParentsProvider(item.milId)).value ??
          const <TaxonomyData>[];
      content = [
        Text(
          'Hybrid: ',
          style: baseStyle?.copyWith(fontWeight: FontWeight.w600),
        ),
        if (parents.length < 2)
          Text(
            item.milSciName ?? '',
            style: baseStyle?.copyWith(fontStyle: FontStyle.italic),
          )
        else
          for (final (index, parent) in parents.indexed) ...[
            if (index > 0) Text(' × ', style: baseStyle),
            _ParentName(
              parent: parent,
              abbreviateGenus: index > 0 && parent.genus == parents.first.genus,
              isLink: parent.id != currentMddId,
              style: baseStyle,
            ),
          ],
      ];
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: colorScheme.tertiaryContainer.withAlpha(110),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colorScheme.tertiary.withAlpha(120)),
      ),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        children: content,
      ),
    );
  }
}

class _ParentName extends StatelessWidget {
  const _ParentName({
    required this.parent,
    required this.abbreviateGenus,
    required this.isLink,
    required this.style,
  });

  final TaxonomyData parent;
  final bool abbreviateGenus;
  final bool isLink;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final genus = parent.genus ?? '';
    final shownGenus = abbreviateGenus && genus.isNotEmpty
        ? '${genus[0]}.'
        : genus;
    final name = '$shownGenus ${parent.specificEpithet ?? ''}'.trim();
    final italic = style?.copyWith(fontStyle: FontStyle.italic);
    if (!isLink) return Text(name, style: italic);

    // Primary, not tertiary: tertiary is nearly the note's own background
    // and fails WCAG 1.4.3 (see test/theme_contrast_test.dart).
    final linkColor = Theme.of(context).colorScheme.primary;
    return InkWell(
      borderRadius: BorderRadius.circular(4),
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (context) => SpeciesPage(mddId: parent.id),
          ),
        );
      },
      child: Text(
        name,
        semanticsLabel: 'Open ${parent.genus} ${parent.specificEpithet}',
        style: italic?.copyWith(
          color: linkColor,
          fontWeight: FontWeight.w600,
          decoration: TextDecoration.underline,
          decorationColor: linkColor,
        ),
      ),
    );
  }
}
