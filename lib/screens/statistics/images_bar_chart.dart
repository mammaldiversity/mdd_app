import 'package:material_ui/material_ui.dart';
import 'package:mdd/screens/statistics/stats_bar_plot.dart';
import 'package:mdd/services/statistics.dart';

class ImagesBarChart extends StatelessWidget {
  const ImagesBarChart({super.key, required this.stats});
  final MddStatistics stats;

  @override
  Widget build(BuildContext context) => StatsBarPlot(
    ranked: true,
    unit: 'images',
    italic: true,
    bars: stats.speciesWithMostImages.map(
      (item) =>
          StatBar.species(item.genus, item.specificEpithet, item.imageCount),
    ),
  );
}
