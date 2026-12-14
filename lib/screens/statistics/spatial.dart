import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mdd/screens/shared/maps/fullscreen_map.dart';
import 'package:mdd/screens/statistics/country_species_page.dart';
import 'package:mdd/screens/statistics/stat_table_page.dart';
import 'package:mdd/screens/taxon/distribution_map.dart';
import 'package:mdd/services/distribution_map_style.dart';
import 'package:mdd/services/natural_earth.dart';
import 'package:mdd/services/providers/database.dart';
import 'package:mdd/services/spatial_statistics.dart';
import 'package:mdd/services/topojson_parser.dart';

const _note =
    'Shading and markers identify reporting countries and territories, not exact ranges or observation sites.';

class SpatialExplorer extends ConsumerStatefulWidget {
  const SpatialExplorer({super.key});
  @override
  ConsumerState<SpatialExplorer> createState() => _SpatialState();
}

class _SpatialState extends ConsumerState<SpatialExplorer>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  int top = 10;
  SpatialMetric metric = SpatialMetric.species;
  Occurrence occurrence = Occurrence.both;
  RankCount rank = RankCount.orders;
  bool allLiving = false, includeExtinct = false;
  SpatialFilter get filter => (
    metric: metric,
    occurrence: occurrence,
    rank: rank,
    allLiving: allLiving,
    includeExtinct: includeExtinct && metric != SpatialMetric.threat,
  );
  Widget picker<T>(
    String label,
    T value,
    List<T> options,
    String Function(T) title,
    void Function(T) select,
  ) {
    return PopupMenuButton<T>(
      tooltip: label,
      initialValue: value,
      onSelected: (v) => setState(() => select(v)),
      itemBuilder: (_) => [
        for (final v in options) PopupMenuItem(value: v, child: Text(title(v))),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.secondaryContainer,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                title(value),
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSecondaryContainer,
                ),
              ),
            ),
            const Icon(Icons.arrow_drop_down),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final f = filter;
    final result = ref.watch(spatialResultsProvider(f));
    final version = ref.watch(mddInfoProvider).value?.version ?? '—';
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            picker(
              'Measure',
              metric,
              SpatialMetric.values,
              (v) => v.label,
              (v) => metric = v,
            ),
            picker(
              'Distribution',
              occurrence,
              Occurrence.values,
              (v) => v.label,
              (v) => occurrence = v,
            ),
            if (metric != SpatialMetric.threat)
              picker(
                'Species',
                includeExtinct,
                [false, true],
                (v) => v ? 'All species' : 'Living',
                (v) => includeExtinct = v,
              ),
            if (metric == SpatialMetric.taxa)
              picker(
                'Rank',
                rank,
                RankCount.values,
                (v) => v.name,
                (v) => rank = v,
              ),
            if (metric == SpatialMetric.threat)
              picker(
                'Denominator',
                allLiving,
                [false, true],
                (v) => v ? 'All living' : 'LC, NT, VU, EN, CR',
                (v) => allLiving = v,
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (metric == SpatialMetric.threat)
          const Text(
            'Globally threatened living species (VU, EN, CR). Each row shows the share among LC, NT, VU, EN and CR, then among all living species.',
          ),
        if (metric == SpatialMetric.records)
          Text(
            occurrence == Occurrence.both
                ? 'Ranked by predicted share. Known records take priority.'
                : 'Showing counts for the selected status.',
          ),
        result.when(
          loading: () => const LinearProgressIndicator(),
          error: (e, _) => TextButton(
            onPressed: () => ref.invalidate(regionIndexProvider),
            child: const Text('Retry region data'),
          ),
          data: (rows) {
            if (rows.isEmpty) {
              return const Padding(
                padding: EdgeInsets.all(24),
                child: Text('No records match these filters.'),
              );
            }
            final largest = rows.take(top).map((r) => r.total).reduce(math.max);
            final map = _RegionMap(rows: rows, filter: f);
            final bars = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      f.unit,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    picker(
                      'Ranking length',
                      top,
                      [10, 15, 25],
                      (v) => 'Top $v',
                      (v) => top = v,
                    ),
                    TextButton.icon(
                      onPressed: () => _table(rows, f, version),
                      icon: const Icon(Icons.table_chart_outlined),
                      label: Text('All ${rows.length} regions · Export'),
                    ),
                  ],
                ),
                for (final r in rows.take(top))
                  _RegionBar(row: r, filter: f, largest: largest),
              ],
            );
            return LayoutBuilder(
              builder: (_, size) => size.maxWidth >= 850
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 6, child: map),
                        const SizedBox(width: 24),
                        Expanded(flex: 5, child: bars),
                      ],
                    )
                  : Column(children: [map, bars]),
            );
          },
        ),
      ],
    );
  }

  void _table(List<RegionSummary> rows, SpatialFilter f, String version) {
    final scope = f.includeExtinct ? 'All species' : 'Living';
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => StatTablePage(
          title: f.metric.label,
          infoText:
              'MDD $version · $scope · ${occurrence.label}. $_note Tap a region for the selected species.',
          exportDefaultFileName: 'mdd_regions_${metric.name}',
          defaultSortColumnIndex: 1,
          defaultSortAscending: false,
          rowsInDefaultOrder: true,
          regionSearch: true,
          columns: [
            for (final (i, title) in [
              'Country / territory',
              f.unit,
              'Known',
              'Predicted',
              'Total',
              'Orders',
              'Families',
              'Genera',
              'Threatened',
              'LC to CR',
              'Living',
              '% of LC to CR',
              '% of living',
              'Distribution',
              'Scope',
              'MDD release',
            ].indexed)
              StatTableColumn(title: title, numeric: i > 0 && i <= 12),
          ],
          rows: [
            for (final r in rows)
              StatTableRow(
                searchText: r.name,
                values: [
                  r.name,
                  f.percent ? _value(f, r) : f.value(r)!.toInt(),
                  r.known,
                  r.predicted,
                  r.total,
                  r.orders,
                  r.families,
                  r.genera,
                  r.threatened,
                  r.assessed,
                  r.living,
                  percentage(r.threatened, r.assessed),
                  percentage(r.threatened, r.living),
                  f.occurrence.label,
                  scope,
                  version,
                ],
                onTap: (ctx) => _open(ctx, r),
              ),
          ],
        ),
      ),
    );
  }
}

void _open(BuildContext context, RegionSummary r) => Navigator.push(
  context,
  MaterialPageRoute<void>(
    builder: (_) => CountrySpeciesPage(countryData: r.details),
  ),
);
String _value(SpatialFilter f, RegionSummary r) {
  final v = f.value(r);
  if (v == null) return 'No data';
  return f.percent ? '${v.toStringAsFixed(1)}%' : v.toInt().toString();
}

class _RegionBar extends StatelessWidget {
  final int largest;
  const _RegionBar({
    required this.largest,
    required this.row,
    required this.filter,
  });
  final RegionSummary row;
  final SpatialFilter filter;
  @override
  Widget build(BuildContext context) {
    final r = row;
    void subset(bool predicted) => _open(
      context,
      RegionSummary(
        r.code,
        r.rows.where((item) => item.predicted == predicted).toList(),
      ),
    );
    final theme = Theme.of(context);
    final known = theme.brightness == Brightness.dark
        ? const Color(0xff6ed4b6)
        : const Color(0xff10665b);
    final predicted = theme.brightness == Brightness.dark
        ? const Color(0xffffbc54)
        : const Color(0xffc67608);
    return InkWell(
      onTap: () => _open(context, r),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(r.name, style: theme.textTheme.titleSmall),
                ),
                Text(_value(filter, r), style: theme.textTheme.titleSmall),
              ],
            ),
            if (filter.metric == SpatialMetric.threat)
              Text(
                '${r.threatened}/${r.assessed} · ${percentage(r.threatened, r.assessed)}   /   ${r.threatened}/${r.living} · ${percentage(r.threatened, r.living)}',
                style: theme.textTheme.bodySmall,
              ),
            const SizedBox(height: 5),
            FractionallySizedBox(
              widthFactor: r.total / largest,
              alignment: Alignment.centerLeft,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: SizedBox(
                  height: 9,
                  child: Row(
                    children: [
                      if (r.known > 0)
                        Expanded(
                          flex: r.known,
                          child: GestureDetector(
                            onTap: () => subset(false),
                            child: ColoredBox(
                              color: known,
                              child: const SizedBox.expand(),
                            ),
                          ),
                        ),
                      if (r.predicted > 0)
                        Expanded(
                          flex: r.predicted,
                          child: GestureDetector(
                            onTap: () => subset(true),
                            child: ColoredBox(
                              color: predicted,
                              child: const SizedBox.expand(),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 14,
              children: [
                for (final (label, c) in [
                  if (filter.occurrence != Occurrence.predicted)
                    ('${r.known} known', known),
                  if (filter.occurrence != Occurrence.known)
                    ('${r.predicted} predicted', predicted),
                ])
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.square_rounded, color: c, size: 13),
                      const SizedBox(width: 4),
                      Text(label, style: theme.textTheme.bodySmall),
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

// Keep the same map and camera when the ranking length or layout changes.
final _regionMapData = FutureProvider.autoDispose
    .family<DistributionMapData, (List<RegionSummary>, SpatialFilter, int)>((
      ref,
      args,
    ) async {
      final (rows, filter, step) = args;
      final topology = await loadMddRegionTopology();
      return TopoJsonParser.parseLevels(topology, {
        for (final row in rows)
          if (filter.value(row) case final v?)
            row.code: (v / step).floor().clamp(0, 4),
      });
    });

class _RegionMap extends ConsumerWidget {
  const _RegionMap({required this.rows, required this.filter});
  final List<RegionSummary> rows;
  final SpatialFilter filter;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = DistributionMapStyleService.heatColors(
      isDark: theme.brightness == Brightness.dark,
    );
    final max = math.max(1.0, filter.value(rows.first) ?? 0);
    final step = (max / 5).ceil();
    final provider = _regionMapData((rows, filter, step));
    final legend = Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        Text(filter.unit),
        for (int i = 0; i < 5 && i * step <= max; i++)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.square, color: colors[i], size: 16),
              Text('${i * step}+${filter.percent ? '%' : ''}'),
            ],
          ),
        const Text('Unshaded · No data'),
      ],
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (filter.value(rows.first) == null)
            const Text('No data for this denominator.')
          else ...[
            AspectRatio(
              aspectRatio: 1.75,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: ref
                    .watch(provider)
                    .when(
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                      error: (e, _) => TextButton(
                        onPressed: () => ref.invalidate(provider),
                        child: const Text('Retry map'),
                      ),
                      data: (data) => FullscreenMap(
                        legend: legend,
                        child: DistributionMapView(
                          data: data,
                          levelColors: colors,
                        ),
                      ),
                    ),
              ),
            ),
            const SizedBox(height: 10),
            legend,
          ],
          const SizedBox(height: 6),
          Text(_note, style: theme.textTheme.bodySmall),
          Text(mddMapAttribution, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}
