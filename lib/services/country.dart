import 'package:mdd/services/database/database.dart';
import 'package:mdd/services/higher_taxon.dart';
import 'package:mdd/services/regions.dart';
import 'package:mdd/services/rule_filter.dart';
import 'package:mdd/services/statistics.dart';
import 'package:mdd/services/taxon_tree.dart';
import 'package:mdd/services/topojson_parser.dart';

/// Subsets of a country's species, for the filter on its Species tab.
enum CountrySpeciesFilter {
  all('All'),
  endemic('Endemic'),
  threatened('Threatened'),
  extinct('Extinct'),
  known('Known'),
  predicted('Predicted');

  const CountrySpeciesFilter(this.label);
  final String label;
}

/// What the search and rules on a country's Species tab can look in.
enum CountrySpeciesField {
  species('Species'),
  commonName('Common name'),
  order('Order'),
  family('Family'),
  genus('Genus'),
  authority('Authority'),
  year('Year described', numeric: true),
  iucn('IUCN code'),
  realm('Biogeographic realm'),
  otherCountries('Also found in');

  const CountrySpeciesField(this.label, {this.numeric = false});
  final String label;
  final bool numeric;
}

/// Everything the page of one country or territory shows.
class CountryData {
  /// Keeps the species of region [code] from [allRows], which should be in
  /// phylogenetic order.
  factory CountryData.fromRows(String code, Iterable<TaxonomyData> allRows) {
    final rows = <TaxonomyData>[];
    final predicted = <int>{};
    final endemic = <int>{};
    final threatened = <int>{};
    final shared = <String, int>{};
    final orders = <String, int>{};
    final families = <String, int>{};
    final genera = <String>{};
    final iucn = <String, int>{};
    final realms = <String, int>{};
    void count(Map<String, int> counts, String key) =>
        counts[key] = (counts[key] ?? 0) + 1;

    for (final row in allRows) {
      final regions = regionRecords(row.countryDistribution);
      final isPredicted = regions[code];
      if (isPredicted == null) continue;
      rows.add(row);
      if (isPredicted) predicted.add(row.id);
      for (final other in regions.keys) {
        if (other != code) count(shared, other);
      }
      if (rankValue(row, TaxonRank.order) case final name?) {
        count(orders, name);
      }
      if (rankValue(row, TaxonRank.family) case final name?) {
        count(families, name);
      }
      if (rankValue(row, TaxonRank.genus) case final name?) genera.add(name);
      for (final realm in StatisticsService.splitDelimitedValues(
        row.biogeographicRealm,
      )) {
        count(realms, realm);
      }
      if (row.extinct == 1) continue;
      if (regions.length == 1) endemic.add(row.id);
      final status = StatisticsService.normalizeIucnStatus(row.iucnStatus);
      if (status.isNotEmpty && status != 'NA') count(iucn, status);
      if (const {'CR', 'EN', 'VU'}.contains(status)) threatened.add(row.id);
    }

    List<MapEntry<String, int>> sorted(Map<String, int> counts) =>
        counts.entries.toList()..sort((a, b) {
          final byCount = b.value.compareTo(a.value);
          return byCount != 0 ? byCount : a.key.compareTo(b.key);
        });

    return CountryData._(
      code: code,
      rows: rows,
      predictedIds: predicted,
      endemicIds: endemic,
      threatenedIds: threatened,
      orders: sorted(orders),
      families: sorted(families),
      generaCount: genera.length,
      iucnCounts: sorted(iucn),
      realms: sorted(realms),
      sharedRegions: sorted(shared),
    );
  }

  CountryData._({
    required this.code,
    required this.rows,
    required this.predictedIds,
    required this.endemicIds,
    required this.threatenedIds,
    required this.orders,
    required this.families,
    required this.generaCount,
    required this.iucnCounts,
    required this.realms,
    required this.sharedRegions,
  });

  /// The MDD region code, or the name itself for a region the app does not
  /// know yet.
  final String code;
  final List<TaxonomyData> rows;

  /// Species expected in the country but not confirmed ("?" in MDD).
  final Set<int> predictedIds;

  /// Living species listed for no other country or territory.
  final Set<int> endemicIds;

  /// Living species assessed as VU, EN, or CR.
  final Set<int> threatenedIds;

  /// Species per order, family and realm, most first.
  final List<MapEntry<String, int>> orders;
  final List<MapEntry<String, int>> families;
  final List<MapEntry<String, int>> realms;
  final int generaCount;

  /// Living species per IUCN status, most first.
  final List<MapEntry<String, int>> iucnCounts;

  /// Species in common with other regions, by region code, most first.
  final List<MapEntry<String, int>> sharedRegions;

  /// Orders down to species. Ranks above order would only add nesting.
  late final List<TaxonNode> tree = buildFullTaxonTree(rows, (
    rank: TaxonRank.superorder,
    name: name,
  ));

  String get name => regionName(code);
  late final int extinctCount = rows.where((row) => row.extinct == 1).length;
  int get livingCount => rows.length - extinctCount;

  bool matches(TaxonomyData row, CountrySpeciesFilter filter) =>
      switch (filter) {
        CountrySpeciesFilter.all => true,
        CountrySpeciesFilter.endemic => endemicIds.contains(row.id),
        CountrySpeciesFilter.threatened => threatenedIds.contains(row.id),
        CountrySpeciesFilter.extinct => row.extinct == 1,
        CountrySpeciesFilter.known => !predictedIds.contains(row.id),
        CountrySpeciesFilter.predicted => predictedIds.contains(row.id),
      };

  /// Each species' searchable values. A species can have several realms and
  /// countries, so every field is a list.
  late final Map<int, List<List<Object>>> _cells = {
    for (final row in rows)
      row.id: [
        for (final field in CountrySpeciesField.values) _cell(row, field),
      ],
  };

  List<Object> _cell(TaxonomyData row, CountrySpeciesField field) {
    List<Object> text(String? value) => [
      if (value != null && value.isNotEmpty && value != 'NA') value,
    ];
    return switch (field) {
      CountrySpeciesField.species => text(
        '${row.genus ?? ''} ${row.specificEpithet ?? ''}'.trim(),
      ),
      CountrySpeciesField.commonName => text(row.mainCommonName),
      CountrySpeciesField.order => text(row.taxonOrder),
      CountrySpeciesField.family => text(row.family),
      CountrySpeciesField.genus => text(row.genus),
      CountrySpeciesField.authority => text(row.authoritySpeciesAuthor),
      CountrySpeciesField.year => [
        if (row.authoritySpeciesYear case final year? when year > 0) year,
      ],
      CountrySpeciesField.iucn => text(
        StatisticsService.normalizeIucnStatus(row.iucnStatus),
      ),
      CountrySpeciesField.realm => StatisticsService.splitDelimitedValues(
        row.biogeographicRealm,
      ),
      CountrySpeciesField.otherCountries => [
        for (final other in regionRecords(row.countryDistribution).keys)
          if (other != code) regionName(other),
      ],
    };
  }

  /// The species in [filter] that match [query], in [column] or anywhere when
  /// it is null, and pass [rules]. Rule and column keys are indexes into
  /// [CountrySpeciesField.values].
  List<TaxonomyData> search(
    CountrySpeciesFilter filter, {
    String query = '',
    int? column,
    RuleFilter<int> rules = const RuleFilter(),
  }) {
    final text = query.trim().toLowerCase();
    bool contains(List<Object> values) =>
        values.any((value) => value.toString().toLowerCase().contains(text));
    return [
      for (final row in rows)
        if (matches(row, filter))
          if (_cells[row.id]! case final cells
              when (text.isEmpty ||
                      (column == null
                          ? cells.any(contains)
                          : contains(cells[column]))) &&
                  rules.matches((rule) => _passes(cells[rule.field], rule)))
            row,
    ];
  }

  /// "Does not contain" must hold for every value, other rules for any.
  static bool _passes(List<Object> values, FilterRule<int> rule) {
    bool test(Object value) => matchesCell(value, rule.operator, rule.value);
    return rule.operator.isNegated ? values.every(test) : values.any(test);
  }

  int countOf(CountrySpeciesFilter filter) =>
      rows.where((row) => matches(row, filter)).length;
}

/// The shape of region [code] for its page's map, or null when the MDD map
/// has none.
DistributionMapData? countryMapData(
  Map<String, dynamic> topology,
  String code,
) {
  final data = TopoJsonParser.parseLevels(topology, {code: 0});
  final bounds = data.bounds;
  if (bounds == null) return null;
  if (bounds.east - bounds.west <= 180) return data;

  // A country on both sides of the 180° meridian (the United States, Russia,
  // Fiji) would zoom out to the whole world, so fit the side with most of it.
  final points = [
    for (final polygon in data.polygons) ...polygon.rings.first,
    for (final marker in data.markers) marker.location,
  ];
  final west = points.where((point) => point.longitude < 0).toList();
  final east = points.where((point) => point.longitude >= 0).toList();
  final side = west.length > east.length ? west : east;
  final lons = side.map((point) => point.longitude).toList()..sort();
  final lats = side.map((point) => point.latitude).toList()..sort();
  return DistributionMapData(
    polygons: data.polygons,
    markers: data.markers,
    bounds: DistributionBounds(
      west: lons.first,
      south: lats.first,
      east: lons.last,
      north: lats.last,
    ),
  );
}
