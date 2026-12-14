import 'package:material_ui/material_ui.dart';

class StatsPicker<T> extends StatelessWidget {
  const StatsPicker({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.title,
    required this.onSelected,
  });

  final String label;
  final T value;
  final List<T> options;
  final String Function(T) title;
  final ValueChanged<T> onSelected;

  static StatsPicker<int> topCount({
    required int value,
    required ValueChanged<int> onSelected,
  }) => StatsPicker<int>(
    label: 'Ranking length',
    value: value,
    options: const [10, 15, 25],
    title: (count) => 'Top $count',
    onSelected: onSelected,
  );

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final foreground = dark ? const Color(0xffddfff5) : const Color(0xff113f37);
    return PopupMenuButton<T>(
      tooltip: label,
      initialValue: value,
      onSelected: onSelected,
      itemBuilder: (_) => [
        for (final v in options)
          PopupMenuItem(value: v, height: 40, child: Text(title(v))),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: dark ? const Color(0xff22483f) : const Color(0xffd9eee9),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                title(value),
                style: TextStyle(
                  color: foreground,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Icon(Icons.arrow_drop_down, size: 20, color: foreground),
          ],
        ),
      ),
    );
  }
}
