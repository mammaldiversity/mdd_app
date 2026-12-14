import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mdd/screens/statistics/stat_table_page.dart';
import 'package:mdd/screens/taxon/higher_taxon.dart';
import 'package:mdd/services/providers/database.dart';
import 'package:mdd/services/spatial_statistics.dart';
import 'package:mdd/services/statistics.dart';
import 'package:mdd/services/taxon_tree.dart';

enum Topic {
  single('Monotypic genera', ['Family', 'Genus']),
  assessment('Assessment gaps by order', [
    'Order',
    'Species',
    'Data Deficient',
    'DD %',
    'Not Evaluated',
    'NE %',
  ]),
  orderPhotos('Image coverage by order', [
    'Order',
    'Species',
    'With images',
    'Coverage',
  ]),
  familyPhotos('Image coverage by family', [
    'Family',
    'Species',
    'With images',
    'Coverage',
  ]),
  validity('Name validity', ['Validity', 'Names']),
  nomenclature('Nomenclatural status', ['Status', 'Names']),
  timeline('Cumulative descriptions', ['Year', 'Described', 'Cumulative']);

  const Topic(this.title, this.columns);
  final String title;
  final List<String> columns;
}

final topicProvider = StreamProvider.autoDispose.family<List<List<Object>>, Topic>((
  ref,
  topic,
) {
  final db = ref.watch(databaseProvider);
  final group = topic == Topic.familyPhotos ? 'family' : 'taxonOrder';
  final names = topic == Topic.validity || topic == Topic.nomenclature;
  final field = topic == Topic.validity ? 'validity' : 'nomenclatureStatus';
  // Aggregate first in SQLite so the UI never materializes the entire name table.
  final sql = switch (topic) {
    Topic.single =>
      """SELECT family, genus FROM taxonomy
          WHERE genus IS NOT NULL AND genus NOT IN ('','NA')
          GROUP BY genus HAVING count(*)=1 ORDER BY family,genus""",
    Topic.assessment =>
      """SELECT taxonOrder, count(*) AS n,
          sum(CASE WHEN trim(iucnStatus) LIKE 'DD%' THEN 1 ELSE 0 END) AS dd,
          sum(CASE WHEN trim(iucnStatus) LIKE 'NE%' THEN 1 ELSE 0 END) AS ne
          FROM taxonomy GROUP BY taxonOrder ORDER BY dd DESC,taxonOrder""",
    Topic.orderPhotos || Topic.familyPhotos =>
      """SELECT t.$group,count(*) AS n,count(p.mddId) AS pictured
          FROM taxonomy t LEFT JOIN (SELECT DISTINCT mddId FROM milData WHERE mddId!=0) p
          ON t.id=p.mddId GROUP BY t.$group ORDER BY pictured*1.0/count(*) DESC,t.$group""",
    Topic.validity || Topic.nomenclature =>
      """SELECT $field,count(*) AS n FROM synonym GROUP BY $field ORDER BY n DESC,$field""",
    Topic.timeline =>
      """SELECT CASE WHEN authoritySpeciesYear>0 THEN authoritySpeciesYear END AS yr,count(*) AS n FROM taxonomy GROUP BY yr ORDER BY yr IS NULL,yr""",
  };
  return db
      .customSelect(
        sql,
        readsFrom: {
          if (names) db.synonym else db.taxonomy,
          if (topic == Topic.orderPhotos || topic == Topic.familyPhotos)
            db.milData,
        },
      )
      .watch()
      .map((rows) {
        if (names) {
          final counts = <String, int>{};
          for (final row in rows) {
            final statuses = (row.readNullable<String>(field) ?? '')
                .split('|')
                .map((v) => v.trim())
                .toSet();
            for (final status in statuses) {
              final label = status.isEmpty || status == 'NA'
                  ? 'Unknown'
                  : status.replaceAll('_', ' ');
              counts[label] = (counts[label] ?? 0) + row.read<int>('n');
            }
          }
          final sorted = counts.entries.toList()
            ..sort((a, b) => b.value.compareTo(a.value));
          return [
            for (final entry in sorted) <Object>[entry.key, entry.value],
          ];
        }
        int cumulative = 0;
        return rows.map((row) {
          final values = row.data.values.toList();
          final label = values.first?.toString() ?? 'Unknown';
          if (topic == Topic.timeline) {
            final count = values[1] as int;
            if (values.first == null) return <Object>['Undated', count, '—'];
            cumulative += count;
            return <Object>[label, count, cumulative];
          }
          if (topic == Topic.single) return <Object>[label, values[1]!];
          final n = values[1] as int;
          final count = values[2] as int;
          return <Object>[
            label,
            n,
            count,
            percentage(count, n),
            if (topic == Topic.assessment) ...[
              values[3]!,
              percentage(values[3] as int, n),
            ],
          ];
        }).toList();
      });
});

class TopicSummary extends ConsumerWidget {
  const TopicSummary(this.topic, {super.key});
  final Topic topic;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final version = ref.watch(mddInfoProvider).value;
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      color: theme.colorScheme.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(topic.title, style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            ref
                .watch(topicProvider(topic))
                .when(
                  loading: () => const LinearProgressIndicator(),
                  error: (e, _) => TextButton(
                    onPressed: () => ref.invalidate(topicProvider(topic)),
                    child: const Text('Retry summary'),
                  ),
                  data: (rows) {
                    if (rows.isEmpty) return const Text('No records available');
                    final timeline = topic == Topic.timeline;
                    final sample = timeline
                        ? rows
                              .where((r) => r.last is int)
                              .toList()
                              .reversed
                              .take(4)
                        : rows.take(4);
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (topic == Topic.single)
                          Text(
                            '${rows.length} genera with one accepted species',
                          ),
                        if (topic == Topic.nomenclature)
                          const Text(
                            'A scientific name can have more than one status.',
                          ),
                        if (timeline)
                          const Text(
                            'Accepted species in this release, by year of description',
                          ),
                        for (final row in sample)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 5),
                            child: Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              spacing: 12,
                              children: [
                                Text(
                                  row.first.toString(),
                                  style: theme.textTheme.titleSmall,
                                ),
                                Text(switch (topic) {
                                  Topic.assessment =>
                                    '${row[3]} DD · ${row[5]} NE',
                                  Topic.timeline => '${row.last} cumulative',
                                  Topic.orderPhotos || Topic.familyPhotos =>
                                    '${row[2]} / ${row[1]} · ${row.last}',
                                  _ => row.last.toString(),
                                }),
                              ],
                            ),
                          ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            icon: const Icon(Icons.arrow_forward, size: 16),
                            label: const Text('View table and export'),
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute<void>(
                                builder: (_) => StatTablePage(
                                  title: topic.title,
                                  infoText:
                                      'MDD ${version?.version ?? "—"} · ${topic.columns.join(" · ")}',
                                  exportDefaultFileName: 'mdd_${topic.name}',
                                  defaultSortColumnIndex: switch (topic) {
                                    Topic.assessment => 2,
                                    Topic.orderPhotos ||
                                    Topic.familyPhotos => 3,
                                    Topic.validity || Topic.nomenclature => 1,
                                    _ => 0,
                                  },
                                  defaultSortAscending:
                                      topic == Topic.single ||
                                      topic == Topic.timeline,
                                  rowsInDefaultOrder: true,
                                  columns: [
                                    for (final (i, c) in topic.columns.indexed)
                                      StatTableColumn(
                                        title: c,
                                        numeric: i > 0 && topic != Topic.single,
                                      ),
                                    const StatTableColumn(title: 'MDD release'),
                                    if (topic == Topic.orderPhotos ||
                                        topic == Topic.familyPhotos)
                                      const StatTableColumn(
                                        title: 'MIL release',
                                      ),
                                  ],
                                  rows: [
                                    for (final row in rows)
                                      StatTableRow(
                                        values: [
                                          ...row,
                                          version?.version ?? '—',
                                          if (topic == Topic.orderPhotos ||
                                              topic == Topic.familyPhotos)
                                            version?.milVersion ?? '—',
                                        ],
                                        searchText: row.join(' '),
                                        onTap: topic == Topic.single
                                            ? (ctx) => openHigherTaxonPage(
                                                ctx,
                                                TaxonRank.genus,
                                                row[1] as String,
                                              )
                                            : null,
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
          ],
        ),
      ),
    );
  }
}

class OverviewTotals extends StatelessWidget {
  const OverviewTotals(this.stats, {super.key});
  final MddStatistics stats;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final extinct = stats.extinctSpecies
        .where((r) => r.isExtinct == 1)
        .fold(0, (n, r) => n + r.count);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(22),
      ),
      child: DefaultTextStyle(
        style: theme.textTheme.bodyMedium!.copyWith(
          color: theme.colorScheme.onPrimaryContainer,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Mammal species'),
            Text(
              '${stats.totalSpeciesCount}',
              style: const TextStyle(fontSize: 38, fontWeight: FontWeight.w700),
            ),
            Text(
              '${stats.totalSpeciesCount - extinct} living · $extinct recently extinct',
            ),
            const Divider(height: 28),
            Wrap(
              spacing: 24,
              runSpacing: 12,
              children: [
                for (final (label, n) in [
                  ('Orders', stats.totalOrdersCount),
                  ('Families', stats.totalFamiliesCount),
                  ('Genera', stats.totalGeneraCount),
                  ('Scientific names', stats.totalSynonymsCount),
                ])
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$n',
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(label),
                    ],
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
