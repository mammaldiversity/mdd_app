import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mdd/screens/statistics/chart_palette.dart';
import 'package:mdd/screens/statistics/stats_picker.dart';

class StatBar {
  const StatBar(this.label, this.count, {this.shortLabel});

  factory StatBar.species(String? genus, String? epithet, int count) {
    final name = [genus, epithet].nonNulls.join(' ');
    return StatBar(
      name,
      count,
      shortLabel: genus == null || genus.isEmpty || epithet == null
          ? name
          : '${genus[0]}. $epithet',
    );
  }

  final String label;
  final String? shortLabel;
  final int count;
  String get axisLabel => shortLabel ?? label;
}

/// Rankings and the bar view of a donut share the same plotting area.
class StatsBarPlot extends StatefulWidget {
  const StatsBarPlot({
    super.key,
    required this.bars,
    this.unit = 'species',
    this.ranked = false,
    this.italic = false,
  });

  final Iterable<StatBar> bars;
  final String unit;
  final bool ranked;
  final bool italic;

  @override
  State<StatsBarPlot> createState() => _StatsBarPlotState();
}

class _StatsBarPlotState extends State<StatsBarPlot> {
  int _top = 15;

  @override
  Widget build(BuildContext context) {
    final data = (widget.ranked ? widget.bars.take(_top) : widget.bars)
        .toList();
    if (data.isEmpty) return const SizedBox.shrink();
    final plot = LayoutBuilder(
      builder: (context, constraints) {
        // Give every category an equal slot. Scroll only when even angled
        // labels would collide, and keep the y-axis out of the slot count.
        final scale = MediaQuery.textScalerOf(context).scale(11) / 11;
        final axis = 42.0 * scale;
        final width = math.max(
          constraints.maxWidth,
          axis + data.length * 20.0 * scale,
        );
        final slot = (width - axis) / data.length;
        final chart = _chart(
          context,
          data,
          axis,
          slot,
          scale,
          constraints.maxHeight,
        );
        if (width <= constraints.maxWidth) return chart;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(width: width, child: chart),
        );
      },
    );
    if (!widget.ranked) return plot;
    return Column(
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: StatsPicker.topCount(
            value: _top,
            onSelected: (value) => setState(() => _top = value),
          ),
        ),
        const SizedBox(height: 6),
        Expanded(child: plot),
      ],
    );
  }

  Widget _chart(
    BuildContext context,
    List<StatBar> data,
    double axis,
    double slot,
    double scale,
    double height,
  ) {
    final colors = Theme.of(context).colorScheme;
    final barColor = ChartPalette.barColor(context);
    final peak = data.map((e) => e.count).reduce(math.max);
    final step = math.max(1.0, (peak / 4).ceilToDouble());
    final labelStyle = TextStyle(
      fontSize: 11,
      color: colors.onSurface,
      fontStyle: widget.italic ? FontStyle.italic : FontStyle.normal,
    );
    final longest = data.map((e) => e.axisLabel.length).reduce(math.max);
    final angled = slot < (longest * 7 + 6) * scale;
    final labelWidth = math.min(80.0 * scale, (longest * 7 + 6) * scale);
    final labelHeight = angled ? labelWidth * .83 + 14 * scale : 26 * scale;
    final maxY = math.max(1.0, peak * 1.10);
    // fl_chart uses corner height as the minimum rod height. Keep the
    // radius below the plotted height, especially for rare categories.
    final pixelsPerUnit = math.max(0.0, height - labelHeight - 1) / maxY;
    final radius = math.min(5.0, slot * .15);
    const hidden = AxisTitles(sideTitles: SideTitles(showTitles: false));
    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        minY: 0,
        maxY: maxY,
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipColor: (_) => colors.inverseSurface,
            tooltipBorderRadius: BorderRadius.circular(8),
            fitInsideHorizontally: true,
            fitInsideVertically: true,
            getTooltipItem: (group, index, rod, rodIndex) {
              if (index >= data.length) return null;
              final item = data[index];
              return BarTooltipItem(
                '${item.label}\n',
                labelStyle.copyWith(
                  fontSize: 12,
                  color: colors.onInverseSurface,
                ),
                children: [
                  TextSpan(
                    text: '${item.count} ${widget.unit}',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      fontStyle: FontStyle.normal,
                      color: colors.onInverseSurface,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        titlesData: FlTitlesData(
          topTitles: hidden,
          rightTitles: hidden,
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: axis,
              interval: step,
              maxIncluded: false,
              getTitlesWidget: (value, meta) => SideTitleWidget(
                meta: meta,
                space: 8,
                child: Text(
                  value.toInt().toString(),
                  style: TextStyle(
                    fontSize: 11,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: labelHeight,
              getTitlesWidget: (value, meta) {
                final index = value.toInt();
                if (index < 0 || index >= data.length) {
                  return const SizedBox.shrink();
                }
                final label = SizedBox(
                  width: angled ? labelWidth : slot - 2,
                  child: Text(
                    data[index].axisLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: angled ? TextAlign.right : TextAlign.center,
                    style: labelStyle,
                  ),
                );
                // The axis stretches each title to its reserved height. Rotate
                // the text itself so its end stays directly below the bar.
                return Align(
                  alignment: Alignment.topCenter,
                  widthFactor: 1,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: angled
                        ? FractionalTranslation(
                            translation: const Offset(-.5, 0),
                            child: Transform.rotate(
                              angle: -.96,
                              alignment: Alignment.centerRight,
                              child: label,
                            ),
                          )
                        : label,
                  ),
                );
              },
            ),
          ),
        ),
        gridData: FlGridData(
          drawVerticalLine: false,
          horizontalInterval: step,
          getDrawingHorizontalLine: (value) => FlLine(
            color: colors.outlineVariant.withValues(alpha: .55),
            strokeWidth: 1,
            dashArray: [4, 4],
          ),
        ),
        borderData: FlBorderData(
          show: true,
          border: Border(bottom: BorderSide(color: colors.outlineVariant)),
        ),
        barGroups: [
          for (final (i, bar) in data.indexed)
            BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  toY: bar.count.toDouble(),
                  color: barColor,
                  width: slot * .68,
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(
                      math.min(radius, bar.count * pixelsPerUnit / 2),
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
