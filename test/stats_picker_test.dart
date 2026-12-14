import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mdd/screens/statistics/order_bar_chart.dart';
import 'package:mdd/screens/statistics/stats_bar_plot.dart';
import 'package:mdd/screens/statistics/chart_palette.dart';
import 'package:mdd/services/database/mdd_query.dart';
import 'package:mdd/services/statistics.dart';

class _OrderStats extends Fake implements MddStatistics {
  @override
  final speciesPerOrder = List.generate(
    27,
    (i) => StatSpeciesPerOrderResult(name: 'Order $i', count: 100 - i),
  );
}

void main() {
  testWidgets(
    'bars fill the axis at different widths and share the theme color',
    (tester) async {
      for (final width in [320.0, 780.0]) {
        for (final size in [2, 10, 15, 25]) {
          await tester.pumpWidget(
            MaterialApp(
              theme: width == 320 ? ThemeData.dark() : ThemeData.light(),
              home: Scaffold(
                body: SizedBox(
                  width: width,
                  height: 300,
                  child: StatsBarPlot(
                    bars: List.generate(
                      size,
                      (i) => StatBar('Long category name $i', i + 1),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          final finder = find.byType(BarChart);
          final data = tester.widget<BarChart>(finder).data;
          final chartWidth = tester.getSize(finder).width;
          final axisWidth = data.titlesData.leftTitles.sideTitles.reservedSize;
          expect(chartWidth, greaterThanOrEqualTo(width));
          if (width == 780 || size == 10) expect(chartWidth, width);
          expect(data.alignment, BarChartAlignment.spaceAround);
          final color = ChartPalette.barColor(tester.element(finder));
          for (final group in data.barGroups) {
            final rod = group.barRods.single;
            expect(rod.color, color);
            expect(
              rod.width * size / (chartWidth - axisWidth),
              inInclusiveRange(.6, .8),
            );
          }
          expect(tester.takeException(), isNull);
        }
      }
    },
  );

  testWidgets('rounded corners do not inflate small counts', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 300,
            child: StatsBarPlot(
              bars: [StatBar('Common', 5000), StatBar('Rare', 1)],
            ),
          ),
        ),
      ),
    );
    final data = tester.widget<BarChart>(find.byType(BarChart)).data;
    final rare = data.barGroups.last.barRods.single;
    expect(rare.borderRadius!.topLeft.y, lessThan(300 / 5000));
  });

  testWidgets('Top dropdown changes the number of bars in the ranking', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: OrderBarChart(stats: _OrderStats())),
      ),
    );
    int barCount() =>
        tester.widget<BarChart>(find.byType(BarChart)).data.barGroups.length;
    expect(barCount(), 15);
    for (final count in [10, 25, 15]) {
      await tester.tap(find.byTooltip('Ranking length'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Top $count'));
      await tester.pumpAndSettle();
      expect(find.text('Top $count'), findsOneWidget);
      expect(barCount(), count);
    }
  });
}
