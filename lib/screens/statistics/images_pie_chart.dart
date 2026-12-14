import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mdd/screens/statistics/chart_palette.dart';
import 'package:mdd/screens/statistics/stats_bar_plot.dart';
import 'package:mdd/screens/statistics/indicator.dart';
import 'package:mdd/screens/statistics/responsive_pie_chart_layout.dart';
import 'package:mdd/services/statistics.dart';

class ImagesPieChart extends StatefulWidget {
  const ImagesPieChart({super.key, required this.stats});

  final MddStatistics stats;

  @override
  State<ImagesPieChart> createState() => _ImagesPieChartState();
}

class _ImagesPieChartState extends State<ImagesPieChart> {
  int _touchedIndex = -1;
  bool _isDonut = true;

  @override
  Widget build(BuildContext context) {
    if (widget.stats.totalSpeciesCount == 0) return const SizedBox.shrink();
    final withImages = widget.stats.speciesWithImagesCount;
    final total = widget.stats.totalSpeciesCount;
    final withoutImages = total - withImages;
    final withPct = total > 0
        ? (withImages / total * 100).toStringAsFixed(1)
        : '0';
    final withoutPct = total > 0
        ? (withoutImages / total * 100).toStringAsFixed(1)
        : '0';
    final colorScheme = Theme.of(context).colorScheme;
    final imgColors = ChartPalette.getImagesColors(context);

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
                      sections: [
                        _buildSection(
                          0,
                          withImages,
                          imgColors.withImages,
                          colorScheme,
                          radiusScale,
                        ),
                        _buildSection(
                          1,
                          withoutImages,
                          imgColors.withoutImages,
                          colorScheme,
                          radiusScale,
                        ),
                      ],
                    ),
                  ),
                  legend: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4.0),
                        child: Indicator(
                          color: imgColors.withImages,
                          text: 'With: $withImages ($withPct%)',
                          isSquare: true,
                          textColor: colorScheme.onSurface,
                          expandText: true,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4.0),
                        child: Indicator(
                          color: imgColors.withoutImages,
                          text: 'Without: $withoutImages ($withoutPct%)',
                          isSquare: true,
                          textColor: colorScheme.onSurface,
                          expandText: true,
                        ),
                      ),
                    ],
                  ),
                )
              : StatsBarPlot(
                  bars: [
                    StatBar('With Images', withImages),
                    StatBar('Without Images', withoutImages),
                  ],
                ),
        ),
      ],
    );
  }

  PieChartSectionData _buildSection(
    int index,
    int count,
    Color color,
    ColorScheme colorScheme,
    double radiusScale,
  ) {
    final isTouched = index == _touchedIndex;
    final radius = (isTouched ? 66.0 : 58.0) * radiusScale;

    return PieChartSectionData(
      color: color,
      value: count.toDouble(),
      title: '',
      radius: radius,
      borderSide: BorderSide(color: colorScheme.surface, width: 1.5),
    );
  }
}
