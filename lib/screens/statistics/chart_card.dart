import 'package:material_ui/material_ui.dart';
import 'package:mdd/screens/statistics/panel.dart';

class ChartCard extends StatelessWidget {
  final String title;
  final Widget chart;
  final double height;
  final Widget? action;
  final Widget? footer;
  final VoidCallback? onViewTable;
  final String viewTableLabel;

  const ChartCard({
    super.key,
    required this.title,
    required this.chart,
    this.height = 300,
    this.action,
    this.footer,
    this.onViewTable,
    this.viewTableLabel = 'View table',
  });

  @override
  Widget build(BuildContext context) {
    final headerAction = action;
    final effectiveFooter =
        footer ??
        (onViewTable == null
            ? null
            : StatsTableButton(onPressed: onViewTable!, label: viewTableLabel));

    return StatsPanel(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (headerAction != null) headerAction,
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(height: height, child: chart),

          if (effectiveFooter != null) ...[
            const SizedBox(height: 12),
            Flexible(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: effectiveFooter,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
