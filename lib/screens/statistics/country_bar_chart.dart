import 'package:material_ui/material_ui.dart';
import 'package:mdd/screens/statistics/stats_bar_plot.dart';
import 'package:mdd/services/statistics.dart';

class CountryBarChart extends StatelessWidget {
  const CountryBarChart({super.key, required this.stats});
  final MddStatistics stats;

  @override
  Widget build(BuildContext context) => StatsBarPlot(
    ranked: true,

    bars: stats.topCountries.map(
      (item) => StatBar(
        item.key,
        item.value,
        shortLabel: switch (item.key) {
          'United States of America' => 'USA',
          'Democratic Republic of the Congo' => 'DR Congo',
          'Papua New Guinea' => 'PNG',
          'Central African Republic' => 'CAR',
          _ => null,
        },
      ),
    ),
  );
}
