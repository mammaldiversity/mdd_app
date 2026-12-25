import 'package:material_ui/material_ui.dart';

typedef PageSection = ({String label, IconData icon});

/// The section tabs under a page's header band.
class SectionTabs extends StatelessWidget {
  const SectionTabs({
    super.key,
    required this.sections,
    required this.index,
    required this.onChanged,
    this.compact = false,
  });

  final List<PageSection> sections;
  final int index;
  final ValueChanged<int> onChanged;

  /// Icons only, spread across the width, for small screens.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      // Rebuilt with the page's tab, so the indicator always matches.
      key: ValueKey(index),
      length: sections.length,
      initialIndex: index,
      child: TabBar(
        isScrollable: !compact,
        tabAlignment: compact ? TabAlignment.fill : TabAlignment.start,
        onTap: onChanged,
        tabs: [
          for (final section in sections)
            compact
                ? Tab(
                    icon: Tooltip(
                      message: section.label,
                      child: Icon(section.icon, semanticLabel: section.label),
                    ),
                  )
                : Tab(text: section.label),
        ],
      ),
    );
  }
}
