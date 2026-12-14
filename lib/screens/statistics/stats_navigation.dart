import 'package:material_ui/material_ui.dart';

class StatsNavigation extends StatelessWidget {
  const StatsNavigation({super.key, this.version});

  final String? version;

  static const _primary = ['Overview', 'Spatial'];
  static const _others = [
    (title: 'Taxonomy', icon: Icons.account_tree_outlined),
    (title: 'Conservation', icon: Icons.eco_outlined),
    (title: 'Images', icon: Icons.photo_library_outlined),
    (title: 'Names', icon: Icons.label_outlined),
    (title: 'History', icon: Icons.history),
  ];
  static final titles = List<String>.unmodifiable([
    ..._primary,
    for (final topic in _others) topic.title,
  ]);

  Future<void> _showMore(BuildContext context, TabController controller) async {
    final choice = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => SafeArea(
        top: false,
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                'More statistics',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            for (final (i, topic) in _others.indexed)
              ListTile(
                leading: Icon(topic.icon),
                title: Text(topic.title),
                selected: controller.index == i + _primary.length,
                trailing: controller.index == i + _primary.length
                    ? const Icon(Icons.check)
                    : null,
                onTap: () => Navigator.pop(context, i + _primary.length),
              ),
          ],
        ),
      ),
    );
    if (context.mounted && choice != null) controller.animateTo(choice);
  }

  @override
  Widget build(BuildContext context) {
    final controller = DefaultTabController.of(context);
    final theme = Theme.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    return LayoutBuilder(
      builder: (context, size) {
        final compact = size.maxWidth < 640 * scale.clamp(1.0, double.infinity);
        return ListenableBuilder(
          listenable: controller,
          builder: (context, _) {
            final index = controller.index;
            final other = index >= _primary.length;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          compact && other ? titles[index] : 'Statistics',
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      if (version != null) ...[
                        const SizedBox(width: 8),
                        Text('MDD $version', style: theme.textTheme.labelLarge),
                      ],
                    ],
                  ),
                ),
                if (!compact)
                  TabBar(
                    isScrollable: true,
                    tabAlignment: TabAlignment.start,
                    tabs: [for (final title in titles) Tab(text: title)],
                  )
                else ...[
                  Row(
                    children: [
                      for (final (i, title) in _primary.indexed)
                        _PhoneTab(
                          title: title,
                          selected: index == i,
                          onTap: () => controller.animateTo(i),
                        ),
                      _PhoneTab(
                        title: 'More',
                        selected: other,
                        onTap: () => _showMore(context, controller),
                        more: true,
                      ),
                    ],
                  ),
                  const Divider(height: 1),
                ],
              ],
            );
          },
        );
      },
    );
  }
}

class _PhoneTab extends StatelessWidget {
  const _PhoneTab({
    required this.title,
    required this.selected,
    required this.onTap,
    this.more = false,
  });
  final String title;
  final bool selected;
  final VoidCallback onTap;
  final bool more;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = selected
        ? theme.colorScheme.primary
        : theme.colorScheme.onSurfaceVariant;
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        label: more ? 'More statistics' : title,
        excludeSemantics: true,
        onTap: onTap,
        child: InkWell(
          onTap: onTap,
          child: Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  width: 3,
                  color: selected ? color : Colors.transparent,
                ),
              ),
            ),
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: color,
                        fontWeight: selected
                            ? FontWeight.bold
                            : FontWeight.w500,
                      ),
                    ),
                    if (more) Icon(Icons.expand_more, size: 20, color: color),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
