/// Indian-style number grouping: 1,23,456 and up to 2 decimals when needed.
String fmtNum(num? v) {
  if (v == null) return '-';
  final neg = v < 0;
  final a = v.abs();
  final paise = (a * 100).round();
  final whole = paise ~/ 100;
  final frac = paise % 100;
  var s = whole.toString();
  if (s.length > 3) {
    final last3 = s.substring(s.length - 3);
    var rest = s.substring(0, s.length - 3);
    final parts = <String>[];
    while (rest.length > 2) {
      parts.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) parts.insert(0, rest);
    s = '${parts.join(',')},$last3';
  }
  // Two decimals for paise: 12,445.70, not 12,445.7.
  if (frac != 0) s += '.${frac.toString().padLeft(2, '0')}';
  return neg ? '-$s' : s;
}

String fmtMoney(num? v) => v == null ? '-' : '₹${fmtNum(v)}';

/// Shows any cell: numbers formatted, text as is, empty as "-".
String fmtCell(Object? v) {
  if (v == null) return '-';
  if (v is num) return fmtNum(v);
  final s = v.toString().trim();
  return s.isEmpty ? '-' : s;
}

String titleCase(String s) => s
    .toLowerCase()
    .split(' ')
    .map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1))
    .join(' ');

/// A cell as a number: numbers as is, text like "1,234.50" parsed, else null.
num? asNum(Object? v) {
  if (v is num) return v;
  if (v is String) {
    final t = v.trim().replaceAll(',', '');
    if (t.isEmpty) return null;
    return num.tryParse(t.endsWith('.') ? t.substring(0, t.length - 1) : t);
  }
  return null;
}

/// Text of a cell with odd spaces cleaned up; whole numbers without ".0".
String asText(Object? v) {
  if (v == null) return '';
  if (v is num) return v == v.roundToDouble() ? v.toInt().toString() : v.toString();
  return v.toString().replaceAll(' ', ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
}

const monthNames = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];

/// "JANUARY", "Jan", "SEPT", "Sep.", "NOVEMBER.xlsx" -> 1..12, else null.
int? monthFromName(String s) {
  var t = s.trim().toUpperCase().replaceAll('.XLSX', '').replaceAll('.', '');
  t = t.replaceAll(RegExp(r'[^A-Z]'), '');
  if (t.length < 3) return null;
  for (var i = 0; i < 12; i++) {
    final full = monthNames[i].toUpperCase();
    if (full.startsWith(t)) return i + 1;
  }
  return null;
}

String fmtDate(DateTime d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.day)}/${two(d.month)}/${d.year}';
}

/// A year and month, e.g. November 2026. Sorts oldest first.
class YearMonth implements Comparable<YearMonth> {
  const YearMonth(this.year, this.month);
  final int year;
  final int month;

  String get label => '${monthNames[month - 1]} $year';
  String get short => '${monthNames[month - 1].substring(0, 3)} $year';

  @override
  int compareTo(YearMonth other) => (year * 12 + month) - (other.year * 12 + other.month);
  @override
  bool operator ==(Object other) =>
      other is YearMonth && other.year == year && other.month == month;
  @override
  int get hashCode => year * 12 + month;
  @override
  String toString() => label;
}
