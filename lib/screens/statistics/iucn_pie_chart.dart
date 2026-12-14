import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mdd/screens/statistics/chart_palette.dart';
import 'package:mdd/screens/statistics/stats_bar_plot.dart';
import 'package:mdd/screens/statistics/indicator.dart';
import 'package:mdd/screens/statistics/responsive_pie_chart_layout.dart';
import 'package:mdd/services/statistics.dart';

class IucnPieChart extends StatefulWidget {
  const IucnPieChart({super.key, required this.stats});

  final MddStatistics stats;

  @override
  State<IucnPieChart> createState() => _IucnPieChartState();
}

class _IucnPieChartState extends State<IucnPieChart> {
  int _touchedIndex = -1;
  bool _isDonut = true;

  static const Map<String, int> iucnOrder = {
    'EX': 0,
    'EW': 1,
    'CR': 2,
    'EN': 3,
    'VU': 4,
    'NT': 5,
    'LC': 6,
    'DD': 7,
    'NE': 8,
  };

  static String _getFullIucnName(String code) {
    const map = {
      'EX': 'Extinct',
      'EW': 'Extinct in Wild',
      'CR': 'Critically Endangered',
      'EN': 'Endangered',
      'VU': 'Vulnerable',
      'NT': 'Near Threatened',
      'LC': 'Least Concern',
      'DD': 'Data Deficient',
      'NE': 'Not Evaluated',
    };
    return map[code] ?? code;
  }

  @override
  Widget build(BuildContext context) {
    final List<MapEntry<String, int>> rawData = widget.stats.iucnStatus;
    if (rawData.isEmpty) return const SizedBox.shrink();

    final List<MapEntry<String, int>> data = List.from(rawData)
      ..sort((a, b) {
        final orderA = iucnOrder[a.key] ?? 99;
        final orderB = iucnOrder[b.key] ?? 99;
        return orderA.compareTo(orderB);
      });

    final total = data.fold<int>(0, (sum, e) => sum + e.value);
    final colorScheme = Theme.of(context).colorScheme;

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
                        context,
                        colorScheme,
                        radiusScale,
                      ),
                    ),
                  ),
                  legend: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: data.map((e) {
                      final pct = total > 0
                          ? (e.value / total * 100).toStringAsFixed(1)
                          : '0';
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 4.0),
                        child: Indicator(
                          color: ChartPalette.getIucnColor(e.key, context),
                          text:
                              '${e.key} - ${_getFullIucnName(e.key)}: ${e.value} ($pct%)',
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
                      '${_getFullIucnName(item.key)} (${item.key})',
                      item.value,
                      shortLabel: item.key,
                    ),
                  ),
                ),
        ),
        const SizedBox(height: 4),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12.0),
          child: Text(
            "Note: Caveats (e.g. 'VU (as Species A)') are aggregated into primary status.",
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
    BuildContext context,
    ColorScheme colorScheme,
    double radiusScale,
  ) {
    return data.asMap().entries.map((entry) {
      final i = entry.key;
      final e = entry.value;
      final isTouched = i == _touchedIndex;
      final radius = (isTouched ? 66.0 : 58.0) * radiusScale;
      final color = ChartPalette.getIucnColor(e.key, context);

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
