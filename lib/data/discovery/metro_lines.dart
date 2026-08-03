/// Metro line colors + station → lines lookup for venue cards (any city).
library;

/// Distinct badge colors keyed by line number (works across cities).
const Map<int, int> kDefaultMetroLineColors = {
  1: 0xFFE3002B,
  2: 0xFF86B81C,
  3: 0xFFFFD100,
  4: 0xFF4F2B85,
  5: 0xFFA54322,
  6: 0xFFD4026A,
  7: 0xFFF3521B,
  8: 0xFF009DD8,
  9: 0xFF79C742,
  10: 0xFFC6AFD4,
  11: 0xFF871C2B,
  12: 0xFF007A74,
  13: 0xFFEF95CF,
  14: 0xFF827A0B,
  15: 0xFFBCA286,
  16: 0xFF98D1C0,
  17: 0xFFBC796F,
  18: 0xFFC4984F,
  19: 0xFFF5A623,
  20: 0xFF5B8FF9,
  21: 0xFF5AD8A6,
  22: 0xFF6B6B6B,
  23: 0xFFFF85C0,
  24: 0xFF9270CA,
  25: 0xFFFF9D4D,
  26: 0xFF269A99,
  27: 0xFFFF99C3,
  28: 0xFFBDEFDB,
  29: 0xFFBDD2FD,
  30: 0xFFC2C8D5,
};

/// @deprecated Use [kDefaultMetroLineColors]
const Map<int, int> kShanghaiMetroLineColors = kDefaultMetroLineColors;

const List<({List<String> keys, List<int> lines})> _stations = [
  (
    keys: ['east nanjing road', 'nanjing east road', '南京东路'],
    lines: [2, 10],
  ),
  (
    keys: ['west nanjing road', 'nanjing west road', '南京西路'],
    lines: [2, 12, 13],
  ),
  (
    keys: ["people's square", 'peoples square', '人民广场'],
    lines: [1, 2, 8],
  ),
  (keys: ['jingan temple', "jing'an temple", '静安寺'], lines: [2, 7]),
  (keys: ['lujiazui', '陆家嘴'], lines: [2]),
  (keys: ['yu garden', 'yuyuan garden', '豫园'], lines: [10]),
  (keys: ['xintiandi', '新天地'], lines: [10, 13]),
  (keys: ['south shaanxi road', '陕西南路'], lines: [1, 10, 12]),
  (keys: ['zhongshan park', '中山公园'], lines: [2, 3, 4]),
  (keys: ['hongqiao railway station', '虹桥火车站'], lines: [2, 10, 17]),
  (keys: ['shanghai railway station', '上海火车站'], lines: [1, 3, 4]),
  (keys: ['century avenue', '世纪大道'], lines: [2, 4, 6, 9]),
  (keys: ['xujiahui', '徐家汇'], lines: [1, 9, 11]),
];

String _normalizeStationKey(String value) {
  return value
      .toLowerCase()
      .replaceAll(RegExp(r'metro\s*station', caseSensitive: false), '')
      .replaceAll('地铁站', '')
      .replaceAll(RegExp(r"[`'']"), '')
      .replaceAll(RegExp(r'[^a-z0-9\u4e00-\u9fff]+'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

List<int> parseMetroLineNumbers(String text) {
  if (text.trim().isEmpty) return const [];
  final found = <int>{};
  for (final match in RegExp(r'(\d{1,2})\s*号线').allMatches(text)) {
    final n = int.tryParse(match.group(1) ?? '');
    if (n != null && n >= 1 && n <= 30) found.add(n);
  }
  for (final match
      in RegExp(r'\b(?:line|l)\s*(\d{1,2})\b', caseSensitive: false)
          .allMatches(text)) {
    final n = int.tryParse(match.group(1) ?? '');
    if (n != null && n >= 1 && n <= 30) found.add(n);
  }
  final sorted = found.toList()..sort();
  return sorted;
}

List<int> resolveMetroLines(String stationName) {
  final key = _normalizeStationKey(stationName);
  if (key.isEmpty) return const [];
  for (final row in _stations) {
    for (final candidate in row.keys) {
      final normalized = _normalizeStationKey(candidate);
      if (key.contains(normalized) || normalized.contains(key)) {
        return List<int>.from(row.lines);
      }
    }
  }
  return parseMetroLineNumbers(stationName);
}
