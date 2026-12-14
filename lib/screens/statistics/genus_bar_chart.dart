import 'package:material_ui/material_ui.dart';
import 'package:mdd/screens/statistics/stats_bar_plot.dart';
import 'package:mdd/services/statistics.dart';

class GenusBarChart extends StatelessWidget {
  const GenusBarChart({super.key, required this.stats});
  final MddStatistics stats;

  @override
  Widget build(BuildContext context) => StatsBarPlot(
    ranked: true,
    italic: true,
    bars: stats.speciesPerGenus.map(
      (item) => StatBar(item.name ?? '', item.count),
    ),
  );
}
