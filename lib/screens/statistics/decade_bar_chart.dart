import 'package:material_ui/material_ui.dart';
import 'package:mdd/screens/statistics/stats_bar_plot.dart';
import 'package:mdd/services/statistics.dart';

class DecadeBarChart extends StatelessWidget {
  const DecadeBarChart({super.key, required this.stats});
  final MddStatistics stats;

  @override
  Widget build(BuildContext context) => StatsBarPlot(
    unit: 'descriptions',
    bars: stats.discoveryDecade.map(
      (item) => StatBar('${item.decade?.toInt() ?? 0}s', item.count),
    ),
  );
}
