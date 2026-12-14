import 'package:material_ui/material_ui.dart';

class StatsPanel extends StatelessWidget {
  const StatsPanel({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: dark ? const Color(0xff1c2222) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: dark ? const Color(0xff535f60) : const Color(0xffbdcbca),
        ),
      ),
      child: child,
    );
  }
}

class StatsPanelRow extends StatelessWidget {
  const StatsPanelRow({
    super.key,
    required this.chart1,
    required this.chart2,
    required this.isWide,
  });

  final Widget chart1;
  final Widget chart2;
  final bool isWide;

  @override
  Widget build(BuildContext context) {
    if (isWide) {
      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: chart1),
            const SizedBox(width: 16),
            Expanded(child: chart2),
          ],
        ),
      );
    }
    return Column(children: [chart1, const SizedBox(height: 16), chart2]);
  }
}

class StatsTableButton extends StatelessWidget {
  const StatsTableButton({
    super.key,
    required this.onPressed,
    this.label = 'View table',
  });

  final VoidCallback onPressed;
  final String label;

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: onPressed,
    icon: const Icon(Icons.table_chart_outlined, size: 18),
    label: Text(label),
  );
}

/// Keeps table navigation available while the charts or rankings scroll.
class StatsTableFooter extends StatelessWidget {
  const StatsTableFooter({super.key, required this.body, required this.button});
  final Widget body;
  final Widget button;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(child: body),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
          child: button,
        ),
      ],
    );
  }
}
