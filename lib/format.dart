/// Indian-style number grouping: 1,23,456 and up to 2 decimals when needed.
String fmtNum(num? v) {
  if (v == null) return '-';
  final neg = v < 0;
  final a = v.abs();
  final whole = a.truncate();
  final frac = a - whole;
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
  if (frac > 0.0001) {
    var f = frac.toStringAsFixed(2).substring(1); // ".50"
    f = f.replaceFirst(RegExp(r'0+$'), '');
    s += f;
  }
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
