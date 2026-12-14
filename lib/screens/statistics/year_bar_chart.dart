import 'package:material_ui/material_ui.dart';
import 'package:mdd/screens/statistics/stats_bar_plot.dart';
import 'package:mdd/services/statistics.dart';

class YearBarChart extends StatelessWidget {
  const YearBarChart({super.key, required this.stats});
  final MddStatistics stats;

  @override
  Widget build(BuildContext context) => StatsBarPlot(
    ranked: true,
    unit: 'descriptions',
    bars: stats.discoveryYear.map(
      (item) => StatBar('${item.year?.toInt() ?? 0}', item.count),
    ),
  );
}
