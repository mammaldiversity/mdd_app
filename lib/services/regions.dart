import 'package:mdd/services/mdd_region_codes.g.dart';

final _aliases = {
  for (final entry in mddRegionCodes.entries)
    entry.key.toLowerCase(): entry.value,
};

String? regionCode(String name) => _aliases[name.trim().toLowerCase()];
String regionName(String code) => mddRegionNames[code] ?? code;

Set<String> matchingRegions(String query) {
  final key = query.trim().toLowerCase();
  final exact = _aliases[key];
  if (exact != null) return {exact};
  return {
    for (final entry in _aliases.entries)
      if (entry.key.contains(key)) entry.value,
  };
}

/// One entry per region. True means predicted only. Keep unfamiliar names
/// searchable when a new dataset arrives before the next map update.
Map<String, bool> regionRecords(String? distribution) {
  final records = <String, bool>{};
  for (final field in (distribution ?? '').split('|')) {
    final whole = field.trim().replaceFirst(_prediction, '');
    for (final token
        in regionCode(whole) != null ? [field] : field.split(',')) {
      final name = token.trim().replaceFirst(_prediction, '').trim();
      if (name.isEmpty || name == 'NA' || name == 'Domesticated') continue;
      final code = regionCode(name) ?? name;
      records[code] = (records[code] ?? true) && token.trim().endsWith('?');
    }
  }
  return records;
}

final _prediction = RegExp(r'\?+$');

bool matchesRegion(String code, String query, Set<String> matches) =>
    matches.contains(code) ||
    (!mddRegionNames.containsKey(code) &&
        regionCode(query) == null &&
        code.toLowerCase().contains(query.trim().toLowerCase()));
