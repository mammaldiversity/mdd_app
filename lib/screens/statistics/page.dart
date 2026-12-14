import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mdd/screens/explore/explore_page.dart';
import 'package:mdd/screens/statistics/spatial.dart';
import 'package:mdd/screens/statistics/topics.dart';
import 'package:mdd/screens/home/release_changes.dart';
import 'package:mdd/services/providers/database.dart';
import 'package:mdd/screens/statistics/chart_card.dart';

import 'package:mdd/screens/statistics/country_table_page.dart';
import 'package:mdd/screens/statistics/decade_bar_chart.dart';
import 'package:mdd/screens/statistics/domestic_pie_chart.dart';
import 'package:mdd/screens/statistics/extinct_pie_chart.dart';
import 'package:mdd/screens/statistics/family_bar_chart.dart';
import 'package:mdd/screens/statistics/genus_bar_chart.dart';
import 'package:mdd/screens/statistics/images_bar_chart.dart';
import 'package:mdd/screens/statistics/images_pie_chart.dart';
import 'package:mdd/screens/statistics/iucn_pie_chart.dart';
import 'package:mdd/screens/statistics/order_bar_chart.dart';
import 'package:mdd/screens/statistics/realm_pie_chart.dart';
import 'package:mdd/screens/statistics/stat_table_page.dart';
import 'package:mdd/screens/statistics/synonyms_bar_chart.dart';
import 'package:mdd/screens/statistics/type_kind_pie_chart.dart';
import 'package:mdd/screens/statistics/year_bar_chart.dart';
import 'package:mdd/screens/taxon/higher_taxon.dart';
import 'package:mdd/services/providers/statistics.dart';
import 'package:mdd/services/statistics.dart';
import 'package:mdd/services/taxon_tree.dart';

/// Species per order, opened from Statistics and the home screen.
StatTablePage orderTablePage(MddStatistics stats) {
  return StatTablePage(
    title: 'Species Diversity by Order',
    infoText: 'Complete summary of mammal species counts per taxonomic order.',
    exportDefaultFileName: 'order_diversity',
    defaultSortColumnIndex: 1,
    defaultSortAscending: false,
    appBarActions: const [OpenTaxonomyTreeButton()],
    columns: const [
      StatTableColumn(title: 'Order'),
      StatTableColumn(title: 'Species Count', numeric: true),
      StatTableColumn(title: 'Percentage', numeric: true),
    ],
    rows: stats.speciesPerOrder.map((e) {
      final count = e.count;
      final total = stats.totalSpeciesCount;
      final pct = total > 0 ? (count / total * 100).toStringAsFixed(2) : '0.00';
      final name = e.name ?? 'Unknown';
      return StatTableRow(
        values: [name, count, '$pct%'],
        searchText: name,
        onTap: _taxonLink(TaxonRank.order, e.name),
      );
    }).toList(),
  );
}

/// Species per family, opened from Statistics and the home screen.
StatTablePage familyTablePage(MddStatistics stats) {
  return StatTablePage(
    title: 'Species Diversity by Family',
    infoText: 'Complete summary of mammal species counts per taxonomic family.',
    exportDefaultFileName: 'family_diversity',
    defaultSortColumnIndex: 1,
    defaultSortAscending: false,
    appBarActions: const [OpenTaxonomyTreeButton()],
    columns: const [
      StatTableColumn(title: 'Family'),
      StatTableColumn(title: 'Species Count', numeric: true),
      StatTableColumn(title: 'Percentage', numeric: true),
    ],
    rows: stats.speciesPerFamily.map((e) {
      final count = e.count;
      final total = stats.totalSpeciesCount;
      final pct = total > 0 ? (count / total * 100).toStringAsFixed(2) : '0.00';
      final name = e.name ?? 'Unknown';
      return StatTableRow(
        values: [name, count, '$pct%'],
        searchText: name,
        onTap: _taxonLink(TaxonRank.family, e.name),
      );
    }).toList(),
  );
}

/// Species per genus, opened from Statistics and the home screen.
StatTablePage genusTablePage(MddStatistics stats) {
  return StatTablePage(
    title: 'Species Diversity by Genus',
    infoText: 'Complete summary of mammal species counts per genus.',
    exportDefaultFileName: 'genus_diversity',
    defaultSortColumnIndex: 1,
    defaultSortAscending: false,
    columns: const [
      StatTableColumn(title: 'Genus', isItalic: true),
      StatTableColumn(title: 'Species Count', numeric: true),
      StatTableColumn(title: 'Percentage', numeric: true),
    ],
    rows: stats.speciesPerGenus.map((e) {
      final count = e.count;
      final total = stats.totalSpeciesCount;
      final pct = total > 0 ? (count / total * 100).toStringAsFixed(2) : '0.00';
      final name = e.name ?? 'Unknown';
      return StatTableRow(
        values: [name, count, '$pct%'],
        searchText: name,
        onTap: _taxonLink(TaxonRank.genus, e.name),
      );
    }).toList(),
  );
}

/// Species ranked by image count, opened from Statistics and the home screen.
StatTablePage imagesTablePage(MddStatistics stats) {
  return StatTablePage(
    title: 'Species with Most Images',
    infoText:
        'Mammal species ranked by number of documented images in the database.',
    exportDefaultFileName: 'species_with_most_images',
    defaultSortColumnIndex: 1,
    defaultSortAscending: false,
    columns: const [
      StatTableColumn(title: 'Species', isItalic: true),
      StatTableColumn(title: 'Images Count', numeric: true),
      StatTableColumn(title: 'Percentage of Images', numeric: true),
    ],
    rows: stats.speciesWithMostImages.map((e) {
      final count = e.imageCount;
      final total = stats.totalImagesCount;
      final pct = total > 0 ? (count / total * 100).toStringAsFixed(2) : '0.00';
      final species = '${e.genus ?? ''} ${e.specificEpithet ?? ''}'.trim();
      return StatTableRow(
        values: [species, count, '$pct%'],
        searchText: species,
      );
    }).toList(),
  );
}

/// Species ranked by scientific name count, opened from Statistics and the home
/// screen.
StatTablePage synonymsTablePage(MddStatistics stats) {
  return StatTablePage(
    title: 'Species with the most scientific names',
    infoText: 'Mammal species ranked by number of recorded scientific names.',
    exportDefaultFileName: 'species_with_most_names',
    defaultSortColumnIndex: 1,
    defaultSortAscending: false,
    columns: const [
      StatTableColumn(title: 'Species', isItalic: true),
      StatTableColumn(title: 'Scientific names', numeric: true),
      StatTableColumn(title: 'Share of scientific names', numeric: true),
    ],
    rows: stats.speciesWithMostSynonyms.map((e) {
      final count = e.count;
      final total = stats.totalSynonymsCount;
      final pct = total > 0 ? (count / total * 100).toStringAsFixed(2) : '0.00';
      final species = '${e.genus ?? ''} ${e.specificEpithet ?? ''}'.trim();
      return StatTableRow(
        values: [species, count, '$pct%'],
        searchText: species,
      );
    }).toList(),
  );
}

/// Opens the taxon page for a table row, or nothing for a blank name.
void Function(BuildContext)? _taxonLink(TaxonRank rank, String? name) {
  if (name == null || name.isEmpty || name == 'NA') return null;
  return (context) => openHigherTaxonPage(context, rank, name);
}

class MddStats extends ConsumerStatefulWidget {
  const MddStats({super.key});

  @override
  ConsumerState<MddStats> createState() => _MddStatsState();
}

class _MddStatsState extends ConsumerState<MddStats> {
  void _navigateTo(Widget page) {
    Navigator.push(context, MaterialPageRoute(builder: (context) => page));
  }

  StatTablePage _decadeTablePage(MddStatistics stats) {
    return StatTablePage(
      title: 'Species Descriptions by Decade',
      infoText:
          'Complete distribution of mammal species descriptions grouped by decade.',
      exportDefaultFileName: 'descriptions_by_decade',
      defaultSortColumnIndex: 0,
      defaultSortAscending: true,
      columns: const [
        StatTableColumn(title: 'Decade'),
        StatTableColumn(title: 'Species Described', numeric: true),
        StatTableColumn(title: 'Percentage', numeric: true),
      ],
      rows: stats.discoveryDecade.map((e) {
        final count = e.count;
        final total = stats.totalSpeciesCount;
        final pct = total > 0
            ? (count / total * 100).toStringAsFixed(2)
            : '0.00';
        final decade = e.decade != null ? '${e.decade}s' : 'Unknown';
        return StatTableRow(
          values: [decade, count, '$pct%'],
          searchText: decade,
        );
      }).toList(),
    );
  }

  StatTablePage _yearTablePage(MddStatistics stats) {
    return StatTablePage(
      title: 'Species Descriptions by Year',
      infoText:
          'Complete distribution of mammal species descriptions by publication year.',
      exportDefaultFileName: 'descriptions_by_year',
      defaultSortColumnIndex: 1,
      defaultSortAscending: false,
      columns: const [
        StatTableColumn(title: 'Year'),
        StatTableColumn(title: 'Species Described', numeric: true),
        StatTableColumn(title: 'Percentage', numeric: true),
      ],
      rows: stats.discoveryYear.map((e) {
        final count = e.count;
        final total = stats.totalSpeciesCount;
        final pct = total > 0
            ? (count / total * 100).toStringAsFixed(2)
            : '0.00';
        final year = e.year?.toString() ?? 'Unknown';
        return StatTableRow(values: [year, count, '$pct%'], searchText: year);
      }).toList(),
    );
  }

  StatTablePage _typeKindTablePage(MddStatistics stats) {
    return StatTablePage(
      title: 'Proportion of Type Kind',
      infoText:
          'Distribution of specimen type designations across mammalian species.',
      exportDefaultFileName: 'type_kind_proportion',
      defaultSortColumnIndex: 1,
      defaultSortAscending: false,
      columns: const [
        StatTableColumn(title: 'Type Kind'),
        StatTableColumn(title: 'Species Count', numeric: true),
        StatTableColumn(title: 'Percentage', numeric: true),
      ],
      rows: stats.typeKindProportion.map((e) {
        final count = e.value;
        final total = stats.totalSpeciesCount;
        final pct = total > 0
            ? (count / total * 100).toStringAsFixed(2)
            : '0.00';
        return StatTableRow(values: [e.key, count, '$pct%'], searchText: e.key);
      }).toList(),
    );
  }

  StatTablePage _iucnTablePage(MddStatistics stats) {
    return StatTablePage(
      title: 'IUCN Red List Conservation Status',
      infoText:
          'Distribution of mammal species across IUCN Red List conservation categories.',
      exportDefaultFileName: 'iucn_conservation_status',
      defaultSortColumnIndex: 1,
      defaultSortAscending: false,
      columns: const [
        StatTableColumn(title: 'IUCN Status'),
        StatTableColumn(title: 'Species Count', numeric: true),
        StatTableColumn(title: 'Percentage', numeric: true),
      ],
      rows: stats.iucnStatus.map((e) {
        final count = e.value;
        final total = stats.totalSpeciesCount;
        final pct = total > 0
            ? (count / total * 100).toStringAsFixed(2)
            : '0.00';
        return StatTableRow(values: [e.key, count, '$pct%'], searchText: e.key);
      }).toList(),
    );
  }

  StatTablePage _realmTablePage(MddStatistics stats) {
    return StatTablePage(
      title: 'Distribution by Biogeographic Realm',
      infoText:
          'Distribution of mammal species occurrences across major biogeographic realms.',
      exportDefaultFileName: 'biogeographic_realm_distribution',
      defaultSortColumnIndex: 1,
      defaultSortAscending: false,
      columns: const [
        StatTableColumn(title: 'Realm'),
        StatTableColumn(title: 'Species Count', numeric: true),
        StatTableColumn(title: 'Percentage', numeric: true),
      ],
      rows: stats.biogeographicRealm.map((e) {
        final count = e.value;
        final total = stats.totalSpeciesCount;
        final pct = total > 0
            ? (count / total * 100).toStringAsFixed(2)
            : '0.00';
        return StatTableRow(values: [e.key, count, '$pct%'], searchText: e.key);
      }).toList(),
    );
  }

  StatTablePage _extinctTablePage(MddStatistics stats) {
    return StatTablePage(
      title: 'Extinct vs. Extant Species',
      infoText:
          'Breakdown of recent extinct species compared to extant (living) mammal species.',
      exportDefaultFileName: 'extinct_vs_extant_species',
      defaultSortColumnIndex: 1,
      defaultSortAscending: false,
      columns: const [
        StatTableColumn(title: 'Status'),
        StatTableColumn(title: 'Species Count', numeric: true),
        StatTableColumn(title: 'Percentage', numeric: true),
      ],
      rows: stats.extinctSpecies.map((e) {
        final isExtinct = e.isExtinct == 1;
        final status = isExtinct ? 'Extinct' : 'Extant';
        final count = e.count;
        final total = stats.totalSpeciesCount;
        final pct = total > 0
            ? (count / total * 100).toStringAsFixed(2)
            : '0.00';
        return StatTableRow(
          values: [status, count, '$pct%'],
          searchText: status,
        );
      }).toList(),
    );
  }

  StatTablePage _domesticTablePage(MddStatistics stats) {
    return StatTablePage(
      title: 'Domesticated vs. Wild Species',
      infoText:
          'Breakdown of domesticated species compared to wild mammal species.',
      exportDefaultFileName: 'domesticated_vs_wild_species',
      defaultSortColumnIndex: 1,
      defaultSortAscending: false,
      columns: const [
        StatTableColumn(title: 'Category'),
        StatTableColumn(title: 'Species Count', numeric: true),
        StatTableColumn(title: 'Percentage', numeric: true),
      ],
      rows: stats.domesticSpecies.map((e) {
        final isDomestic = e.isDomestic == 1;
        final category = isDomestic ? 'Domesticated' : 'Wild';
        final count = e.count;
        final total = stats.totalSpeciesCount;
        final pct = total > 0
            ? (count / total * 100).toStringAsFixed(2)
            : '0.00';
        return StatTableRow(
          values: [category, count, '$pct%'],
          searchText: category,
        );
      }).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    const tabs = [
      'Spatial',
      'Overview',
      'Taxonomy',
      'Conservation',
      'Images',
      'Names',
      'History',
    ];
    final version = ref.watch(mddInfoProvider).value?.version;
    return DefaultTabController(
      length: tabs.length,
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Statistics',
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                    ),
                    if (version != null)
                      Text(
                        'MDD $version',
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                  ],
                ),
              ),
              TabBar(
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                tabs: [for (final title in tabs) Tab(text: title)],
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    const SpatialExplorer(),
                    for (final title in tabs.skip(1))
                      _StatsTopic(
                        title: title,
                        content: (stats, isWide) => [
                          if (title == 'Overview') ...[
                            OverviewTotals(stats),
                            OutlinedButton.icon(
                              onPressed: () =>
                                  _navigateTo(const CountryTablePage()),
                              icon: const Icon(Icons.public),
                              label: const Text('Country and territory table'),
                            ),
                            _ChartRow(
                              isWide: isWide,
                              chart1: ChartCard(
                                title: 'Extinct vs. Extant Species',
                                chart: ExtinctPieChart(stats: stats),
                                onViewTable: stats.extinctSpecies.length >= 5
                                    ? () =>
                                          _navigateTo(_extinctTablePage(stats))
                                    : null,
                              ),
                              chart2: ChartCard(
                                title: 'Domesticated vs. Wild Species',
                                chart: DomesticPieChart(stats: stats),
                                onViewTable: stats.domesticSpecies.length >= 5
                                    ? () =>
                                          _navigateTo(_domesticTablePage(stats))
                                    : null,
                              ),
                            ),
                          ],
                          if (title == 'Taxonomy') ...[
                            _ChartRow(
                              isWide: isWide,
                              chart1: ChartCard(
                                title: 'Species Diversity by Order',
                                chart: OrderBarChart(stats: stats),
                                onViewTable: stats.speciesPerOrder.length >= 5
                                    ? () => _navigateTo(orderTablePage(stats))
                                    : null,
                              ),
                              chart2: ChartCard(
                                title: 'Species Diversity by Family',
                                chart: FamilyBarChart(stats: stats),
                                onViewTable: stats.speciesPerFamily.length >= 5
                                    ? () => _navigateTo(familyTablePage(stats))
                                    : null,
                              ),
                            ),
                            _ChartRow(
                              isWide: isWide,
                              chart1: ChartCard(
                                title: 'Species Diversity by Genus',
                                chart: GenusBarChart(stats: stats),
                                onViewTable: stats.speciesPerGenus.length >= 5
                                    ? () => _navigateTo(genusTablePage(stats))
                                    : null,
                              ),
                              chart2: const TopicSummary(Topic.single),
                            ),
                          ],
                          if (title == 'Conservation') ...[
                            const TopicSummary(Topic.assessment),
                            _ChartRow(
                              isWide: isWide,
                              chart1: ChartCard(
                                title: 'IUCN Red List Conservation Status',
                                chart: IucnPieChart(stats: stats),
                                onViewTable: stats.iucnStatus.length >= 5
                                    ? () => _navigateTo(_iucnTablePage(stats))
                                    : null,
                              ),
                              chart2: ChartCard(
                                title: 'Distribution by Biogeographic Realm',
                                chart: RealmPieChart(stats: stats),
                                onViewTable:
                                    stats.biogeographicRealm.length >= 5
                                    ? () => _navigateTo(_realmTablePage(stats))
                                    : null,
                              ),
                            ),
                          ],
                          if (title == 'Images') ...[
                            _ChartRow(
                              isWide: isWide,
                              chart1: const TopicSummary(Topic.orderPhotos),
                              chart2: const TopicSummary(Topic.familyPhotos),
                            ),
                            _ChartRow(
                              isWide: isWide,
                              chart1: ChartCard(
                                title: 'Species with Most Images',
                                chart: ImagesBarChart(stats: stats),
                                onViewTable:
                                    stats.speciesWithMostImages.length >= 5
                                    ? () => _navigateTo(imagesTablePage(stats))
                                    : null,
                              ),
                              chart2: ChartCard(
                                title: 'Proportion of Species with Images',
                                chart: ImagesPieChart(stats: stats),
                                onViewTable: null,
                              ),
                            ),
                          ],
                          if (title == 'Names') ...[
                            _ChartRow(
                              isWide: isWide,
                              chart1: const TopicSummary(Topic.validity),
                              chart2: const TopicSummary(Topic.nomenclature),
                            ),
                            _ChartRow(
                              isWide: isWide,
                              chart1: ChartCard(
                                title: 'Species with the most scientific names',
                                chart: SynonymsBarChart(stats: stats),
                                onViewTable:
                                    stats.speciesWithMostSynonyms.length >= 5
                                    ? () =>
                                          _navigateTo(synonymsTablePage(stats))
                                    : null,
                              ),
                              chart2: ChartCard(
                                title: 'Proportion of Type Kind',
                                chart: TypeKindPieChart(stats: stats),
                                onViewTable:
                                    stats.typeKindProportion.length >= 5
                                    ? () =>
                                          _navigateTo(_typeKindTablePage(stats))
                                    : null,
                              ),
                            ),
                          ],
                          if (title == 'History') ...[
                            const TaxonomyChanges(),
                            const TopicSummary(Topic.timeline),
                            _ChartRow(
                              isWide: isWide,
                              chart1: ChartCard(
                                title: 'Species Descriptions by Decade',
                                chart: DecadeBarChart(stats: stats),
                                onViewTable: stats.discoveryDecade.length >= 5
                                    ? () => _navigateTo(_decadeTablePage(stats))
                                    : null,
                              ),
                              chart2: ChartCard(
                                title: 'Species Descriptions by Year',
                                chart: YearBarChart(stats: stats),
                                onViewTable: stats.discoveryYear.length >= 5
                                    ? () => _navigateTo(_yearTablePage(stats))
                                    : null,
                              ),
                            ),
                          ],
                        ],
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatsTopic extends ConsumerWidget {
  const _StatsTopic({required this.title, required this.content});
  final String title;
  final List<Widget> Function(MddStatistics, bool) content;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(statisticsProvider)
        .when(
          data: (stats) => LayoutBuilder(
            builder: (_, size) {
              final children = content(stats, size.maxWidth >= 760);
              return ListView.separated(
                key: PageStorageKey(title),
                padding: const EdgeInsets.all(16),
                itemCount: children.length,
                separatorBuilder: (_, _) => const SizedBox(height: 16),
                itemBuilder: (_, i) => children[i],
              );
            },
          ),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(
            child: TextButton(
              onPressed: () => ref.invalidate(statisticsProvider),
              child: const Text('Retry statistics'),
            ),
          ),
        );
  }
}

class _ChartRow extends StatelessWidget {
  const _ChartRow({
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
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: chart1),
          const SizedBox(width: 16),
          Expanded(child: chart2),
        ],
      );
    }
    return Column(children: [chart1, const SizedBox(height: 16), chart2]);
  }
}
