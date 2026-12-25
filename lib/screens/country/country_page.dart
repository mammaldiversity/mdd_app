import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mdd/screens/explore/explore_page.dart';
import 'package:mdd/screens/home/stats.dart';
import 'package:mdd/screens/search/fields.dart';
import 'package:mdd/screens/shared/card.dart';
import 'package:mdd/screens/shared/home_button.dart';
import 'package:mdd/screens/shared/iucn_status_bar.dart';
import 'package:mdd/screens/shared/loadings.dart';
import 'package:mdd/screens/shared/maps/fullscreen_map.dart';
import 'package:mdd/screens/shared/rule_filter_panel.dart';
import 'package:mdd/screens/shared/section_tabs.dart';
import 'package:mdd/screens/shared/taxon_tree_card.dart';
import 'package:mdd/screens/statistics/chart_palette.dart';
import 'package:mdd/screens/statistics/table_filter_bar.dart';
import 'package:mdd/screens/taxon/distribution_map.dart';
import 'package:mdd/screens/taxon/higher_taxon.dart';
import 'package:mdd/services/country.dart';
import 'package:mdd/services/database/mdd_query.dart';
import 'package:mdd/services/providers/species.dart';
import 'package:mdd/services/regions.dart';
import 'package:mdd/services/rule_filter.dart';
import 'package:mdd/services/taxon_tree.dart';

/// Opens the page of the country or territory with MDD region [code]. With a
/// [filter], it opens on the matching species instead of the statistics.
void openCountryPage(
  BuildContext context,
  String code, {
  CountrySpeciesFilter? filter,
}) {
  Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (context) => CountryPage(code: code, filter: filter),
    ),
  );
}

const List<PageSection> _sections = [
  (label: 'Overview', icon: Icons.insights_outlined),
  (label: 'Species', icon: Icons.pets_outlined),
  (label: 'Classification', icon: Icons.account_tree_outlined),
];
const int _overview = 0;
const int _species = 1;

/// Species listed before "Show all".
const int _speciesLimit = 20;

final List<RuleField<int>> _speciesFields = [
  for (final field in CountrySpeciesField.values)
    RuleField(key: field.index, label: field.label, numeric: field.numeric),
];

/// A country or territory: its map and key numbers, then statistics, species
/// and classification in tabs.
class CountryPage extends ConsumerStatefulWidget {
  const CountryPage({super.key, required this.code, this.filter});

  final String code;
  final CountrySpeciesFilter? filter;

  @override
  ConsumerState<CountryPage> createState() => _CountryPageState();
}

class _CountryPageState extends ConsumerState<CountryPage> {
  final TextEditingController _search = TextEditingController();
  late int _section = widget.filter == null ? _overview : _species;
  late CountrySpeciesFilter _filter = widget.filter ?? CountrySpeciesFilter.all;
  final Set<String> _expanded = {};

  String _query = '';
  int? _searchColumn;
  RuleFilter<int> _rules = const RuleFilter();

  /// Replaced to clear the filter bar, which keeps its own copy of the rules.
  Key _filterBarKey = UniqueKey();

  /// Lists every match; a new filter or search starts short again.
  bool _showAllSpecies = false;
  final GlobalKey _tabsKey = GlobalKey();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _showSpecies(CountrySpeciesFilter filter) {
    setState(() {
      _section = _species;
      _filter = filter;
      _showAllSpecies = false;
      // The list has to match the number that was tapped.
      _search.clear();
      _query = '';
      _searchColumn = null;
      _rules = const RuleFilter();
      _filterBarKey = UniqueKey();
    });
    // On a phone the list starts below the screen, so the tap would seem to
    // do nothing.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final tabs = _tabsKey.currentContext;
      if (tabs == null) return;
      Scrollable.ensureVisible(
        tabs,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final name = regionName(widget.code);
    return Scaffold(
      appBar: AppBar(title: Text(name), actions: const [HomeButton()]),
      body: SafeArea(
        child: ref
            .watch(countryProvider(widget.code))
            .when(
              data: (data) => data.rows.isEmpty
                  ? Center(child: Text('No species found for $name.'))
                  : _buildLayout(data),
              loading: () => const SimpleLoadingOnly(),
              error: (error, _) =>
                  Center(child: Text('Error loading species: $error')),
            ),
      ),
    );
  }

  Widget _buildLayout(CountryData data) => LayoutBuilder(
    builder: (context, constraints) {
      final isWide = constraints.maxWidth > 800;
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1600),
          child: CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                sliver: SliverToBoxAdapter(
                  child: _Header(
                    data: data,
                    isWide: isWide,
                    onShowSpecies: _showSpecies,
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                sliver: SliverToBoxAdapter(
                  child: SectionTabs(
                    key: _tabsKey,
                    sections: _sections,
                    index: _section,
                    compact: constraints.maxWidth < 600,
                    onChanged: (index) => setState(() => _section = index),
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.all(16),
                sliver: switch (_section) {
                  _overview => SliverToBoxAdapter(
                    child: _Overview(data: data, isWide: isWide),
                  ),
                  _species => _speciesSliver(data),
                  _ => _treeSliver(data),
                },
              ),
            ],
          ),
        ),
      );
    },
  );

  Widget _treeSliver(CountryData data) {
    final parents = collectParentKeys(data.tree);
    final isAllExpanded = _expanded.containsAll(parents);
    return TaxonTreeSliver(
      header: TaxonTreeHeader(
        rootName: data.name,
        isItalic: false,
        isAllExpanded: isAllExpanded,
        onExpandToggle: () => setState(
          () => isAllExpanded ? _expanded.clear() : _expanded.addAll(parents),
        ),
      ),
      rows: flattenVisible(data.tree, _expanded),
      expanded: _expanded,
      onToggle: (key) => setState(
        () => _expanded.contains(key)
            ? _expanded.remove(key)
            : _expanded.add(key),
      ),
    );
  }

  Widget _speciesSliver(CountryData data) {
    final rows = data.search(
      _filter,
      query: _query,
      column: _searchColumn,
      rules: _rules,
    );
    final isNarrowed = _query.isNotEmpty || _rules.isActive;
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TableFilterBar(
                key: _filterBarKey,
                controller: _search,
                hintText: 'Search species in ${data.name}',
                columns: _speciesFields,
                searchColumn: _searchColumn,
                rules: _rules,
                onQueryChanged: (query) => setState(() {
                  _query = query;
                  _showAllSpecies = false;
                }),
                onSearchColumnChanged: (column) => setState(() {
                  _searchColumn = column;
                  _showAllSpecies = false;
                }),
                onRulesChanged: (rules) => setState(() {
                  _rules = rules;
                  _showAllSpecies = false;
                }),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final filter in CountrySpeciesFilter.values)
                    if (_showsFilter(data, filter))
                      ChoiceChip(
                        label: Text(
                          '${filter.label} '
                          '${StatCard.formatCount(data.countOf(filter))}',
                        ),
                        selected: _filter == filter,
                        onSelected: (_) => setState(() {
                          _filter = filter;
                          _showAllSpecies = false;
                        }),
                      ),
                ],
              ),
              if (isNarrowed)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    '${StatCard.formatCount(rows.length)} of '
                    '${StatCard.formatCount(data.countOf(_filter))} species',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              const SizedBox(height: 10),
            ],
          ),
        ),
        if (rows.isEmpty)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: Text('No species match.')),
            ),
          )
        else ...[
          SliverList.builder(
            itemCount: _showAllSpecies
                ? rows.length
                : math.min(rows.length, _speciesLimit),
            itemBuilder: (context, index) => SpeciesTile(
              // Tiles hold photo state, so tie them to their species.
              key: ValueKey(rows[index].id),
              taxonData: MainTaxonomyData.fromTaxonomyData(rows[index]),
              isOddIndex: index.isOdd,
            ),
          ),
          if (!_showAllSpecies && rows.length > _speciesLimit)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Center(
                  child: OutlinedButton(
                    onPressed: () => setState(() => _showAllSpecies = true),
                    child: Text(
                      'Show all ${StatCard.formatCount(rows.length)} species',
                    ),
                  ),
                ),
              ),
            ),
        ],
      ],
    );
  }

  /// Hides filters that would show nothing, and "Known" when it would show
  /// everything. The one in use always stays.
  bool _showsFilter(CountryData data, CountrySpeciesFilter filter) {
    if (filter == CountrySpeciesFilter.all || filter == _filter) return true;
    if (filter == CountrySpeciesFilter.known) {
      return data.predictedIds.isNotEmpty;
    }
    return data.countOf(filter) > 0;
  }
}

/// The map beside the name and key numbers, or above them on small screens.
class _Header extends ConsumerWidget {
  const _Header({
    required this.data,
    required this.isWide,
    required this.onShowSpecies,
  });

  final CountryData data;
  final bool isWide;
  final ValueChanged<CountrySpeciesFilter> onShowSpecies;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;
    final map = ref.watch(countryMapProvider(data.code));
    // Keep the space while the map loads; drop it when there is no map.
    final hasMap = map.isLoading || map.value != null;
    final Widget mapBox = ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: map.value == null
          ? const Center(child: CircularProgressIndicator())
          : FullscreenMap(child: DistributionMapView(data: map.value!)),
    );
    final details = _details(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colorScheme.outlineVariant.withAlpha(120)),
      ),
      child: !hasMap
          ? details
          : isWide
          ? Row(
              children: [
                Expanded(flex: 2, child: SizedBox(height: 300, child: mapBox)),
                const SizedBox(width: 24),
                Expanded(flex: 3, child: details),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(height: 220, child: mapBox),
                const SizedBox(height: 16),
                details,
              ],
            ),
    );
  }

  Widget _details(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    StatCard tile(String title, CountrySpeciesFilter filter, String tooltip) {
      final count = data.countOf(filter);
      return StatCard(
        title: title,
        count: count,
        tooltip: tooltip,
        onTap: count == 0 ? null : () => onShowSpecies(filter),
      );
    }

    final tiles = [
      StatCard(title: 'Living species', count: data.livingCount),
      tile(
        'Extinct species',
        CountrySpeciesFilter.extinct,
        'Recently extinct species recorded here',
      ),
      tile(
        'Endemic species',
        CountrySpeciesFilter.endemic,
        'Living species found only in this country or territory',
      ),
      tile(
        'Threatened',
        CountrySpeciesFilter.threatened,
        'Critically Endangered, Endangered, or Vulnerable',
      ),
    ];
    String counted(int count, String one, String many) =>
        '${StatCard.formatCount(count)} ${count == 1 ? one : many}';
    final predicted = data.predictedIds.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          data.name,
          style: textTheme.headlineSmall?.copyWith(
            fontFamily: 'Libre Baskerville',
          ),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth > 520 ? 4 : 2;
            final width = (constraints.maxWidth - (columns - 1) * 4) / columns;
            return Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                for (final tile in tiles) SizedBox(width: width, child: tile),
              ],
            );
          },
        ),
        const SizedBox(height: 8),
        Text(
          [
            counted(data.orders.length, 'order', 'orders'),
            counted(data.families.length, 'family', 'families'),
            counted(data.generaCount, 'genus', 'genera'),
          ].join(' · '),
          style: textTheme.bodyMedium?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        if (predicted > 0)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'Includes ${StatCard.formatCount(predicted)} species predicted '
              'to occur here.',
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        const SizedBox(height: 12),
        Align(
          alignment: isWide ? Alignment.centerRight : Alignment.centerLeft,
          child: SpeciesExportButton(
            mddIDs: [for (final row in data.rows) row.id],
            label: 'Export dataset',
            tooltip:
                'Export ${StatCard.formatCount(data.rows.length)} species, '
                'optionally including associated scientific names',
            fileName: data.name,
          ),
        ),
      ],
    );
  }
}

class _Overview extends StatelessWidget {
  const _Overview({required this.data, required this.isWide});

  final CountryData data;
  final bool isWide;

  @override
  Widget build(BuildContext context) {
    final rankings = [
      _RankedBars(
        title: 'Species by order',
        counts: data.orders,
        onTap: (context, name) =>
            openHigherTaxonPage(context, TaxonRank.order, name),
      ),
      _RankedBars(
        title: 'Species by family',
        counts: data.families,
        onTap: (context, name) =>
            openHigherTaxonPage(context, TaxonRank.family, name),
      ),
      if (data.sharedRegions.isNotEmpty)
        _RankedBars(
          title: 'Shares most species with',
          counts: data.sharedRegions,
          label: regionName,
          onTap: openCountryPage,
        ),
    ];
    const gap = SizedBox(height: 12, width: 12);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _StatusCard(data: data, isWide: isWide),
        gap,
        if (isWide)
          // Cards in the row end together, whatever their number of bars.
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (index, ranking) in rankings.indexed) ...[
                  if (index > 0) gap,
                  Expanded(child: ranking),
                ],
              ],
            ),
          )
        else
          for (final (index, ranking) in rankings.indexed) ...[
            if (index > 0) gap,
            ranking,
          ],
      ],
    );
  }
}

/// IUCN status and realms, side by side on wide screens.
class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.data, required this.isWide});

  final CountryData data;
  final bool isWide;

  @override
  Widget build(BuildContext context) {
    final status = IucnStatusBar(counts: data.iucnCounts);
    final realms = data.realms.isEmpty
        ? null
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Biogeographic realms',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final realm in data.realms)
                    Chip(
                      visualDensity: VisualDensity.compact,
                      label: Text(
                        '${realm.key} · ${StatCard.formatCount(realm.value)}',
                      ),
                    ),
                ],
              ),
            ],
          );
    return CommonCard(
      title: 'Conservation and range',
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: isWide && realms != null
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: status),
                  const SizedBox(width: 32),
                  Expanded(child: realms),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  status,
                  if (realms != null) ...[const SizedBox(height: 16), realms],
                ],
              ),
      ),
    );
  }
}

/// The highest counts as horizontal bars, with the full list in a dialog so
/// that opening it leaves the cards beside it alone. Each row opens what it
/// counts.
class _RankedBars extends StatelessWidget {
  const _RankedBars({
    required this.title,
    required this.counts,
    required this.onTap,
    this.label,
  });

  static const int _limit = 8;

  final String title;

  /// Most first.
  final List<MapEntry<String, int>> counts;
  final void Function(BuildContext context, String key) onTap;

  /// The text for a key; the key itself when null.
  final String Function(String key)? label;

  @override
  Widget build(BuildContext context) => CommonCard(
    title: title,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final entry in counts.take(_limit)) _row(context, entry),
        if (counts.length > _limit)
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.only(left: 4, top: 4),
              child: TextButton(
                onPressed: () => _showAll(context),
                child: Text('Show all ${counts.length}'),
              ),
            ),
          ),
        const SizedBox(height: 8),
      ],
    ),
  );

  void _showAll(BuildContext context) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
      content: SizedBox(
        width: 480,
        child: ListView.builder(
          shrinkWrap: true,
          itemCount: counts.length,
          itemBuilder: (context, index) => _row(context, counts[index]),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    ),
  );

  Widget _row(BuildContext context, MapEntry<String, int> entry) {
    final textTheme = Theme.of(context).textTheme;
    return InkWell(
      onTap: () => onTap(context, entry.key),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    label?.call(entry.key) ?? entry.key,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodyMedium,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  StatCard.formatCount(entry.value),
                  style: textTheme.titleSmall,
                ),
              ],
            ),
            const SizedBox(height: 4),
            FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: entry.value / math.max(1, counts.first.value),
              child: Container(
                height: 8,
                decoration: BoxDecoration(
                  color: ChartPalette.barColor(context),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
