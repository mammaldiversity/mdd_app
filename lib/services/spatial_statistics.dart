import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mdd/services/providers/database.dart';
import 'package:mdd/services/regions.dart';
import 'package:mdd/services/statistics.dart';

enum Occurrence {
  both('Known + Predicted'),
  known('Known only'),
  predicted('Predicted only');

  const Occurrence(this.label);
  final String label;
}

enum SpatialMetric {
  species('Species richness'),
  taxa('Taxonomic richness'),
  threat('Threatened species'),
  records('Known and predicted');

  const SpatialMetric(this.label);
  final String label;
}

enum RankCount { orders, families, genera }

typedef RegionRecord = ({
  int id,
  String? order,
  String? family,
  String? genus,
  String status,
  bool extinct,
  bool predicted,
});
typedef RegionIndex = Map<String, List<RegionRecord>>;

final regionIndexProvider = StreamProvider<RegionIndex>((ref) {
  final db = ref.watch(databaseProvider);
  return db
      .customSelect(
        'SELECT id,taxonOrder,family,genus,iucnStatus,extinct,countryDistribution FROM taxonomy',
        readsFrom: {db.taxonomy},
      )
      .watch()
      .map((rows) {
        final index = <String, List<RegionRecord>>{};
        for (final row in rows) {
          final data = row.data;
          final regions = regionRecords(data['countryDistribution'] as String?);
          final status = StatisticsService.normalizeIucnStatus(
            data['iucnStatus'] as String?,
          );
          for (final entry in regions.entries) {
            (index[entry.key] ??= []).add((
              id: data['id'] as int,
              order: data['taxonOrder'] as String?,
              family: data['family'] as String?,
              genus: data['genus'] as String?,
              status: status,
              extinct: data['extinct'] == 1,
              predicted: entry.value,
            ));
          }
        }
        return index;
      });
});

String percentage(int count, int total) =>
    total == 0 ? 'No data' : '${(100 * count / total).toStringAsFixed(1)}%';

class RegionSummary {
  RegionSummary(this.code, this.rows) {
    for (final r in rows) {
      if (r.predicted) predicted++;
      if (r.extinct) {
        extinct++;
      } else {
        if (const {'CR', 'EN', 'VU', 'NT', 'LC'}.contains(r.status)) assessed++;
        if (const {'CR', 'EN', 'VU'}.contains(r.status)) threatened++;
      }
    }
  }
  final String code;
  String get name => regionName(code);
  final List<RegionRecord> rows;
  int predicted = 0, extinct = 0, assessed = 0, threatened = 0;
  int get total => rows.length;
  int get known => total - predicted;
  int get living => total - extinct;
  int _distinct(String? Function(RegionRecord) getName) => rows
      .map(getName)
      .whereType<String>()
      .where((s) => s.isNotEmpty && s != 'NA')
      .toSet()
      .length;
  late final int orders = _distinct((r) => r.order);
  late final int families = _distinct((r) => r.family);
  late final int genera = _distinct((r) => r.genus);
  CountryDiversityData get details => CountryDiversityData(
    countryName: name,
    totalOrders: orders,
    totalFamilies: families,
    totalGenera: genera,
    totalLivingSpecies: living,
    totalExtinctSpecies: extinct,
    speciesIds: rows.map((r) => r.id).toList(),
  );
}

typedef SpatialFilter = ({
  SpatialMetric metric,
  Occurrence occurrence,
  RankCount rank,
  bool allLiving,
  bool includeExtinct,
});

extension SpatialValues on SpatialFilter {
  double? value(RegionSummary row) {
    switch (metric) {
      case SpatialMetric.species:
        return row.total.toDouble();
      case SpatialMetric.records:
        return occurrence == Occurrence.both
            ? 100 * row.predicted / row.total
            : row.total.toDouble();
      case SpatialMetric.taxa:
        return switch (rank) {
          RankCount.orders => row.orders,
          RankCount.families => row.families,
          RankCount.genera => row.genera,
        }.toDouble();
      case SpatialMetric.threat:
        final n = allLiving ? row.living : row.assessed;
        return n == 0 ? null : 100 * row.threatened / n;
    }
  }

  bool get percent =>
      metric == SpatialMetric.threat ||
      (metric == SpatialMetric.records && occurrence == Occurrence.both);
  String get unit => switch (metric) {
    SpatialMetric.species => 'Species',
    SpatialMetric.records =>
      occurrence == Occurrence.both ? 'Predicted %' : occurrence.label,
    SpatialMetric.taxa => rank.name,
    SpatialMetric.threat =>
      allLiving ? 'Threatened % of living' : 'Threatened % of LC–CR',
  };
  List<RegionSummary> summarize(RegionIndex index) {
    final result = <RegionSummary>[];
    for (final entry in index.entries) {
      final rows = entry.value
          .where(
            (r) =>
                (!r.extinct ||
                    (includeExtinct && metric != SpatialMetric.threat)) &&
                (occurrence == Occurrence.both ||
                    r.predicted == (occurrence == Occurrence.predicted)),
          )
          .toList();
      if (rows.isNotEmpty) result.add(RegionSummary(entry.key, rows));
    }
    result.sort((a, b) {
      final order = (value(b) ?? -1).compareTo(value(a) ?? -1);
      return order == 0 ? a.name.compareTo(b.name) : order;
    });
    return result;
  }
}

final spatialResultsProvider = Provider.autoDispose
    .family<AsyncValue<List<RegionSummary>>, SpatialFilter>(
      (ref, filter) =>
          ref.watch(regionIndexProvider).whenData(filter.summarize),
    );
