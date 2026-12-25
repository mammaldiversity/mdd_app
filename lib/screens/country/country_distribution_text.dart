import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mdd/screens/country/country_page.dart';
import 'package:mdd/services/regions.dart';

/// A species' countries as MDD lists them, each opening its page.
class CountryDistributionText extends StatefulWidget {
  const CountryDistributionText({super.key, required this.distribution});

  final String? distribution;

  @override
  State<CountryDistributionText> createState() =>
      _CountryDistributionTextState();
}

class _CountryDistributionTextState extends State<CountryDistributionText> {
  final Map<String, TapGestureRecognizer> _recognizers = {};

  @override
  void dispose() {
    for (final recognizer in _recognizers.values) {
      recognizer.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = widget.distribution?.trim() ?? '';
    if (text.isEmpty || text == 'NA') return const SizedBox.shrink();
    final theme = Theme.of(context);
    final link = TextStyle(color: theme.colorScheme.primary);
    final entries = text.split('|').map((entry) => entry.trim()).toList();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Country distribution', style: theme.textTheme.titleMedium),
          Text.rich(
            TextSpan(
              style: theme.textTheme.bodyMedium,
              children: [
                for (final (index, entry) in entries.indexed) ...[
                  if (index > 0) const TextSpan(text: ' | '),
                  // An entry that is not one region, such as "Domesticated",
                  // stays plain text.
                  if (regionRecords(entry).keys.toList() case [final code])
                    TextSpan(
                      text: entry,
                      style: link,
                      recognizer: _recognizers.putIfAbsent(
                        code,
                        () =>
                            TapGestureRecognizer()
                              ..onTap = () => openCountryPage(context, code),
                      ),
                    )
                  else
                    TextSpan(text: entry),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
