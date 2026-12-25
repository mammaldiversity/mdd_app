import 'package:material_ui/material_ui.dart';
import 'package:mdd/screens/statistics/chart_palette.dart';
import 'package:mdd/services/species_list.dart';

/// Species per IUCN Red List status as one stacked bar with a legend.
class IucnStatusBar extends StatelessWidget {
  const IucnStatusBar({super.key, required this.counts});

  /// Species per status code, in drawing order.
  final List<MapEntry<String, int>> counts;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final iucn = counts;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'IUCN Red List status',
          style: textTheme.labelLarge?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 6),
        if (iucn.isEmpty)
          Text('No assessments', style: textTheme.bodyMedium)
        else ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 12,
              child: Row(
                children: [
                  for (final entry in iucn)
                    Expanded(
                      flex: entry.value,
                      child: Tooltip(
                        message:
                            '${matchIUCNStatus(entry.key)}: ${entry.value}',
                        child: Container(
                          color: ChartPalette.getIucnColor(entry.key, context),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              for (final entry in iucn)
                Tooltip(
                  message: matchIUCNStatus(entry.key),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: ChartPalette.getIucnColor(entry.key, context),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${entry.key} ${entry.value}',
                        style: textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
