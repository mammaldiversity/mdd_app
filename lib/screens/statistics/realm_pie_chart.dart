import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mdd/screens/statistics/chart_palette.dart';
import 'package:mdd/screens/statistics/stats_bar_plot.dart';
import 'package:mdd/screens/statistics/indicator.dart';
import 'package:mdd/screens/statistics/responsive_pie_chart_layout.dart';
import 'package:mdd/services/statistics.dart';

class RealmPieChart extends StatefulWidget {
  const RealmPieChart({super.key, required this.stats});

  final MddStatistics stats;

  @override
  State<RealmPieChart> createState() => _RealmPieChartState();
}

class _RealmPieChartState extends State<RealmPieChart> {
  int _touchedIndex = -1;
  bool _isDonut = true;

  @override
  Widget build(BuildContext context) {
    final List<MapEntry<String, int>> data = widget.stats.biogeographicRealm;
    if (data.isEmpty) return const SizedBox.shrink();

    final total = data.fold<int>(0, (sum, e) => sum + e.value);
    final colorScheme = Theme.of(context).colorScheme;
    final colors = ChartPalette.getCategoricalColors(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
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
                        colors,
                        colorScheme,
                        radiusScale,
                      ),
                    ),
                  ),
                  legend: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: data.asMap().entries.map((e) {
                      final pct = total > 0
                          ? (e.value.value / total * 100).toStringAsFixed(1)
                          : '0';
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 4.0),
                        child: Indicator(
                          color: colors[e.key % colors.length],
                          text: '${e.value.key}: ${e.value.value} ($pct%)',
                          isSquare: true,
                          textColor: colorScheme.onSurface,
                          expandText: true,
                        ),
                      );
                    }).toList(),
                  ),
                )
              : StatsBarPlot(
                  bars: data.map((item) => StatBar(item.key, item.value)),
                ),
        ),
        const SizedBox(height: 4),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12.0),
          child: Text(
            "Note: Predicted occurrences ('?') are included in the aggregated count.",
            style: TextStyle(
              fontSize: 11,
              fontStyle: FontStyle.italic,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }

  List<PieChartSectionData> _showingSections(
    List<MapEntry<String, int>> data,
    List<Color> colors,
    ColorScheme colorScheme,
    double radiusScale,
  ) {
    return data.asMap().entries.map((entry) {
      final i = entry.key;
      final e = entry.value;
      final isTouched = i == _touchedIndex;
      final radius = (isTouched ? 66.0 : 58.0) * radiusScale;
      final color = colors[i % colors.length];

      return PieChartSectionData(
        color: color,
        value: e.value.toDouble(),
        title: '',
        radius: radius,
        borderSide: BorderSide(color: colorScheme.surface, width: 1.5),
      );
    }).toList();
  }
}
