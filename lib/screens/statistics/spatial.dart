import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mdd/screens/shared/maps/fullscreen_map.dart';
import 'package:mdd/screens/statistics/chart_palette.dart';
import 'package:mdd/screens/statistics/country_species_page.dart';
import 'package:mdd/screens/statistics/stat_table_page.dart';
import 'package:mdd/screens/statistics/panel.dart';
import 'package:mdd/screens/statistics/stats_picker.dart';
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
  @override
  Widget build(BuildContext context) {
    super.build(context);
    final f = filter;
    final result = ref.watch(spatialResultsProvider(f));
    final version = ref.watch(mddInfoProvider).value?.version ?? '—';
    final rows = result.value;
    final tableButton = rows == null || rows.isEmpty
        ? null
        : Center(
            child: StatsTableButton(
              onPressed: () => _table(rows, f, version),
              label: 'View region table',
            ),
          );
    final list = ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            StatsPicker(
              label: 'Measure',
              value: metric,
              options: SpatialMetric.values,
              title: (v) => v.label,
              onSelected: (v) => setState(() => metric = v),
            ),
            StatsPicker(
              label: 'Distribution',
              value: occurrence,
              options: Occurrence.values,
              title: (v) => v.label,
              onSelected: (v) => setState(() => occurrence = v),
            ),
            if (metric != SpatialMetric.threat)
              StatsPicker(
                label: 'Species',
                value: includeExtinct,
                options: [false, true],
                title: (v) => v ? 'All species' : 'Living',
                onSelected: (v) => setState(() => includeExtinct = v),
              ),
            if (metric == SpatialMetric.taxa)
              StatsPicker(
                label: 'Rank',
                value: rank,
                options: RankCount.values,
                title: (v) => v.name,
                onSelected: (v) => setState(() => rank = v),
              ),
            if (metric == SpatialMetric.threat)
              StatsPicker(
                label: 'Denominator',
                value: allLiving,
                options: [false, true],
                title: (v) => v ? 'All living' : 'LC, NT, VU, EN, CR',
                onSelected: (v) => setState(() => allLiving = v),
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
            final toolbar = Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(f.unit, style: Theme.of(context).textTheme.titleMedium),
                StatsPicker.topCount(
                  value: top,
                  onSelected: (v) => setState(() => top = v),
                ),
              ],
            );

            final bars = [
              for (final r in rows.take(top))
                _RegionBar(row: r, filter: f, largest: largest),
            ];
            return LayoutBuilder(
              builder: (_, size) {
                if (size.maxWidth < 850) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [map, toolbar, ...bars],
                  );
                }
                // Size the row from the map so longer rankings scroll independently.
                return Table(
                  columnWidths: const {
                    0: FlexColumnWidth(6),
                    1: FixedColumnWidth(16),
                    2: FlexColumnWidth(5),
                  },
                  children: [
                    TableRow(
                      children: [
                        StatsPanel(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 340),
                            child: map,
                          ),
                        ),
                        const SizedBox.shrink(),
                        TableCell(
                          verticalAlignment: TableCellVerticalAlignment.fill,
                          child: StatsPanel(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                toolbar,
                                const SizedBox(height: 8),
                                Expanded(
                                  child: ScrollbarTheme(
                                    data: ScrollbarTheme.of(context).copyWith(
                                      thumbVisibility:
                                          const WidgetStatePropertyAll(true),
                                    ),
                                    child: ListView(
                                      key: ValueKey((f, top)),
                                      primary: false,
                                      padding: const EdgeInsets.only(right: 12),
                                      children: bars,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                if (tableButton != null) tableButton,
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                );
              },
            );
          },
        ),
      ],
    );
    return LayoutBuilder(
      builder: (_, size) {
        // Account for the list's horizontal padding at the panel breakpoint.
        if (size.maxWidth - 32 >= 850 || tableButton == null) return list;
        return StatsTableFooter(body: list, button: tableButton);
      },
    );
  }

  void _table(List<RegionSummary> rows, SpatialFilter f, String version) {
    final scope = f.includeExtinct ? 'All species' : 'Living';
    final combined = f.occurrence == Occurrence.both;
    // Keep the selected measure first so the sort indicator follows the ranking.
    final fields = <String, Object Function(RegionSummary)>{
      if (f.metric == SpatialMetric.threat) ...{
        if (f.allLiving)
          '% of living': (r) => percentage(r.threatened, r.living),
        '% of LC–CR': (r) => percentage(r.threatened, r.assessed),
        if (!f.allLiving)
          '% of living': (r) => percentage(r.threatened, r.living),
        'Threatened': (r) => r.threatened,
        'LC–CR': (r) => r.assessed,
        'Living': (r) => r.living,
      } else ...{
        if (f.metric == SpatialMetric.taxa) ...{
          if (f.rank == RankCount.orders) 'Orders': (r) => r.orders,
          if (f.rank == RankCount.families) 'Families': (r) => r.families,
          if (f.rank == RankCount.genera) 'Genera': (r) => r.genera,
        },
        if (f.metric == SpatialMetric.records && combined)
          'Predicted %': (r) => _value(f, r),
        'Species': (r) => r.total,
        if (combined) ...{
          'Known': (r) => r.known,
          'Predicted': (r) => r.predicted,
        },
      },
    };
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => StatTablePage(
          title: f.metric.label,
          infoText: f.metric == SpatialMetric.species
              ? ''
              : '$scope · ${f.occurrence.label}',
          exportMetadata: {
            'Distribution': f.occurrence.label,
            'Scope': scope,
            'MDD release': version,
          },
          exportDefaultFileName: 'mdd_regions_${metric.name}',
          defaultSortColumnIndex: 1,
          defaultSortAscending: false,
          rowsInDefaultOrder: true,
          regionSearch: true,
          columns: [
            const StatTableColumn(title: 'Country / territory'),
            for (final name in fields.keys)
              StatTableColumn(title: name, numeric: true),
          ],
          rows: [
            for (final r in rows)
              StatTableRow(
                searchText: r.name,
                values: [r.name, for (final field in fields.values) field(r)],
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
    final known = ChartPalette.barColor(context);
    final predicted = theme.brightness == Brightness.dark
        ? const Color(0xffffbc54)
        : const Color(0xffa85b00);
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
      padding: const EdgeInsets.only(bottom: 8),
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
                          worldView: true,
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
