import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mdd/screens/statistics/chart_palette.dart';
import 'package:mdd/screens/statistics/stats_bar_plot.dart';
import 'package:mdd/screens/statistics/indicator.dart';
import 'package:mdd/screens/statistics/responsive_pie_chart_layout.dart';
import 'package:mdd/services/database/mdd_query.dart';
import 'package:mdd/services/statistics.dart';

class ExtinctPieChart extends StatefulWidget {
  const ExtinctPieChart({super.key, required this.stats});

  final MddStatistics stats;

  @override
  State<ExtinctPieChart> createState() => _ExtinctPieChartState();
}

class _ExtinctPieChartState extends State<ExtinctPieChart> {
  int _touchedIndex = -1;
  bool _isDonut = true;

  @override
  Widget build(BuildContext context) {
    final List<StatExtinctSpeciesResult> data = widget.stats.extinctSpecies;
    if (data.isEmpty) return const SizedBox.shrink();

    final total = data.fold<int>(0, (sum, e) => sum + e.count);
    final colorScheme = Theme.of(context).colorScheme;
    final extinctColors = ChartPalette.getExtinctColors(context);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 6.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  _isDonut ? Icons.bar_chart : Icons.donut_large,
                  size: 20,
                ),
                tooltip: _isDonut
                    ? 'Switch to bar chart'
                    : 'Switch to donut chart',
                onPressed: () {
                  setState(() {
                    _isDonut = !_isDonut;
                  });
                },
              ),
            ],
          ),
        ),
        Expanded(
          child: _isDonut
              ? ResponsivePieChartLayout(
                  chartBuilder: (context, radiusScale) => PieChart(
                    PieChartData(
                      pieTouchData: PieTouchData(
                        touchCallback: (FlTouchEvent event, pieTouchResponse) {
                          setState(() {
                            if (!event.isInterestedForInteractions ||
                                pieTouchResponse == null ||
                                pieTouchResponse.touchedSection == null) {
                              _touchedIndex = -1;
                              return;
                            }
                            _touchedIndex = pieTouchResponse
                                .touchedSection!
                                .touchedSectionIndex;
                          });
                        },
                      ),
                      borderData: FlBorderData(show: false),
                      sectionsSpace: 2,
                      centerSpaceRadius: 38 * radiusScale,
                      sections: _showingSections(
                        data,
                        colorScheme,
                        extinctColors,
                        radiusScale,
                      ),
                    ),
                  ),
                  legend: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: data.map((e) {
                      final isExtinct = e.isExtinct == 1;
                      final pct = total > 0
                          ? (e.count / total * 100).toStringAsFixed(1)
                          : '0';
                      final label = isExtinct ? 'Extinct' : 'Extant';
                      final color = isExtinct
                          ? extinctColors.extinct
                          : extinctColors.extant;

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 4.0),
                        child: Indicator(
                          color: color,
                          text: '$label: ${e.count} ($pct%)',
                          isSquare: true,
                          textColor: colorScheme.onSurface,
                          expandText: true,
                        ),
                      );
                    }).toList(),
                  ),
                )
              : StatsBarPlot(
                  bars: data.map(
                    (item) => StatBar(
                      item.isExtinct == 1 ? 'Extinct' : 'Extant',
                      item.count,
                    ),
                  ),
                ),
        ),
      ],
    );
  }

  List<PieChartSectionData> _showingSections(
    List<StatExtinctSpeciesResult> data,
    ColorScheme colorScheme,
    ({Color extinct, Color extant}) extinctColors,
    double radiusScale,
  ) {
    return data.asMap().entries.map((entry) {
      final i = entry.key;
      final e = entry.value;
      final isTouched = i == _touchedIndex;
      final radius = (isTouched ? 66.0 : 58.0) * radiusScale;

      final isExtinct = e.isExtinct == 1;
      final count = e.count;
      final color = isExtinct ? extinctColors.extinct : extinctColors.extant;

      return PieChartSectionData(
        color: color,
        value: count.toDouble(),
        title: '',
        radius: radius,
        borderSide: BorderSide(color: colorScheme.surface, width: 1.5),
      );
    }).toList();
  }
}
