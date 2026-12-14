import 'package:material_ui/material_ui.dart';
import 'package:mdd/screens/statistics/stats_bar_plot.dart';
import 'package:mdd/services/statistics.dart';

class SynonymsBarChart extends StatelessWidget {
  const SynonymsBarChart({super.key, required this.stats});
  final MddStatistics stats;

  @override
  Widget build(BuildContext context) => StatsBarPlot(
    ranked: true,
    unit: 'scientific names',
    italic: true,
    bars: stats.speciesWithMostSynonyms.map(
      (item) => StatBar.species(item.genus, item.specificEpithet, item.count),
    ),
  );
}
