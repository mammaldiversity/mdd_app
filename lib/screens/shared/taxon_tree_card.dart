import 'package:material_ui/material_ui.dart';
import 'package:mdd/screens/explore/tree_view.dart';
import 'package:mdd/services/taxon_tree.dart';

/// Title, expand toggle and root name above a [TaxonTreeSliver].
class TaxonTreeHeader extends StatelessWidget {
  const TaxonTreeHeader({
    super.key,
    required this.rootName,
    required this.isItalic,
    required this.isAllExpanded,
    required this.onExpandToggle,
  });

  final String rootName;
  final bool isItalic;
  final bool isAllExpanded;
  final VoidCallback onExpandToggle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Full classification',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              IconButton(
                tooltip: isAllExpanded ? 'Collapse all' : 'Expand all',
                onPressed: onExpandToggle,
                icon: Icon(
                  isAllExpanded ? Icons.unfold_less : Icons.unfold_more,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            rootName,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
              fontStyle: isItalic ? FontStyle.italic : FontStyle.normal,
            ),
          ),
        ],
      ),
    );
  }
}

/// The classification tree in a card, as lazily built slivers so large
/// orders such as Rodentia scroll smoothly.
class TaxonTreeSliver extends StatelessWidget {
  const TaxonTreeSliver({
    super.key,
    required this.header,
    required this.rows,
    required this.expanded,
    required this.onToggle,
  });

  final Widget header;
  final List<VisibleTaxonRow> rows;
  final Set<String> expanded;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return DecoratedSliver(
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: colorScheme.outlineVariant.withAlpha(120),
          width: 1,
        ),
      ),
      sliver: SliverMainAxisGroup(
        slivers: [
          SliverToBoxAdapter(child: header),
          SliverPadding(
            padding: const EdgeInsets.only(bottom: 12),
            sliver: SliverList.builder(
              itemCount: rows.length,
              itemBuilder: (context, index) {
                final row = rows[index];
                return TaxonTreeRow(
                  key: ValueKey(row.node.key),
                  row: row,
                  isExpanded: expanded.contains(row.node.key),
                  onToggle: onToggle,
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
