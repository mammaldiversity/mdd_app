import 'package:material_ui/material_ui.dart';
import 'package:mdd/screens/statistics/stats_bar_plot.dart';
import 'package:mdd/services/statistics.dart';

class OrderBarChart extends StatelessWidget {
  const OrderBarChart({super.key, required this.stats});
  final MddStatistics stats;

  @override
  Widget build(BuildContext context) => StatsBarPlot(
    ranked: true,

    bars: stats.speciesPerOrder.map(
      (item) => StatBar(item.name ?? '', item.count),
    ),
  );
}
