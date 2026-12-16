import 'dart:typed_data';

import 'format.dart';
import 'xlsx_reader.dart';

// =========================================================== WEEKLY PAYSLIP
//
// One sheet per week. Each sheet holds one slip per worker, 10 rows each:
//   NAME | <name> | | | <date> | 30 NOV TO 05 DEC 2026 | | | WEEKLY PAY SLIP
//   DAILY SALARY | NIGHT SAL | OT SALARY | SAL + OT | DAY | DAILY WAGES | PENDING | <x or amount> | NET SALARY
//   <values>                             | L SAT EXTRA | <amt> | TOTAL ADVANCE | <amt> | <net>
//   Mon..Sat rows: daily wages in the DAILY WAGES column; ADVANCE and BAL ADVANCE beside them
//   <days> | <night> | <ot> | | Total | <total daily wages>

class WeeklySlip {
  WeeklySlip({
    required this.name,
    required this.dailySalary,
    required this.nightSalary,
    required this.otSalary,
    required this.salaryPlusOt,
    required this.saturdayExtra,
    required this.pending,
    required this.totalAdvance,
    required this.advance,
    required this.balanceAdvance,
    required this.netSalary,
    required this.days,
    required this.daysWorked,
    required this.nightDays,
    required this.otDays,
    required this.dailyWagesTotal,
  });
  final String name;
  final num? dailySalary;
  final num? nightSalary;
  final num? otSalary;
  final num? salaryPlusOt;
  final num? saturdayExtra;
  final num? pending;
  final num? totalAdvance;

  /// Advance cut this week.
  final num? advance;
  final num? balanceAdvance;
  final num? netSalary;

  /// Mon..Sat -> daily wages taken that day.
  final List<(String, num?)> days;
  final num? daysWorked;
  final num? nightDays;
  final num? otDays;
  final num? dailyWagesTotal;
}

class PayWeek implements Comparable<PayWeek> {
  PayWeek({
    required this.end,
    required this.period,
    required this.sheetName,
    required this.fileName,
    required this.slips,
  });

  /// The Saturday (last day) of the week.
  final DateTime end;

  /// As written, e.g. "30 NOV TO 05 DEC 2026".
  final String period;
  final String sheetName;
  final String fileName;
  final List<WeeklySlip> slips;

  YearMonth get month => YearMonth(end.year, end.month);
  num get totalNet => slips.fold<num>(0, (a, s) => a + (s.netSalary ?? 0));
  num get totalSalary => slips.fold<num>(0, (a, s) => a + (s.salaryPlusOt ?? 0));
  num get totalDailyWages => slips.fold<num>(0, (a, s) => a + (s.dailyWagesTotal ?? 0));
  num get totalAdvanceCut => slips.fold<num>(0, (a, s) => a + (s.advance ?? 0));
  num get totalBalanceAdvance => slips.fold<num>(0, (a, s) => a + (s.balanceAdvance ?? 0));

  String get label => 'Week ending ${fmtDate(end)}';

  @override
  int compareTo(PayWeek o) => end.compareTo(o.end);
}

const _shortMonths = {
  'JAN': 1, 'FEB': 2, 'MAR': 3, 'APR': 4, 'MAY': 5, 'JUN': 6,
  'JUL': 7, 'AUG': 8, 'SEP': 9, 'OCT': 10, 'NOV': 11, 'DEC': 12,
};

/// "30 NOV TO 05 DEC 2026" or "13 JULY TO 18 JULY 2026" -> 5 Dec 2026.
DateTime? weekEndFromPeriod(String period) {
  final m = RegExp(r'TO\s+(\d{1,2})\s*([A-Z]+)\.?\s*(\d{4})').firstMatch(period.toUpperCase());
  if (m == null) return null;
  final month = _shortMonths[m.group(2)!.length >= 3 ? m.group(2)!.substring(0, 3) : ''];
  if (month == null) return null;
  final d = DateTime(int.parse(m.group(3)!), month, int.parse(m.group(1)!));
  return d.month == month ? d : null;
}

/// Sheet names like "05.12.2026" -> 5 Dec 2026.
DateTime? dateFromSheetName(String name) {
  final m = RegExp(r'^(\d{1,2})[.\-/](\d{1,2})[.\-/](\d{4})$').firstMatch(name.trim());
  if (m == null) return null;
  final day = int.parse(m.group(1)!), month = int.parse(m.group(2)!);
  if (month < 1 || month > 12) return null;
  final d = DateTime(int.parse(m.group(3)!), month, day);
  return d.month == month ? d : null;
}

/// Every week in one WEEKLY PAYSLIP workbook, in sheet order.
List<PayWeek> parseWeeklyPayslips(Uint8List bytes, {String fileName = ''}) => [
      for (final s in readXlsx(bytes)) ?parsePayWeekSheet(s, fileName: fileName),
    ];

PayWeek? parsePayWeekSheet(XlsxSheet sheet, {String fileName = ''}) {
  final rows = sheet.rows;
  Object? at(int r, int c) => r >= 0 && r < rows.length && c >= 0 && c < rows[r].length
      ? rows[r][c]
      : null;
  String text(int r, int c) => asText(at(r, c));
  String up(int r, int c) => text(r, c).toUpperCase();

  final slips = <WeeklySlip>[];
  String period = '';
  for (var r = 0; r < rows.length; r++) {
    for (var c = 0; c < rows[r].length; c++) {
      if (up(r, c) != 'NAME') continue;
      // The header row under it must be the slip header.
      if (!up(r + 1, c).startsWith('DAILY SALARY')) continue;
      final name = text(r, c + 1);
      for (var k = c + 2; k < c + 9 && period.isEmpty; k++) {
        if (up(r, k).contains(' TO ')) period = text(r, k);
      }
      final v = r + 2;
      num? valueAfter(String label, int from, int to) {
        for (var rr = from; rr <= to; rr++) {
          if (up(rr, c + 6) == label) return asNum(at(rr, c + 7));
        }
        return null;
      }

      final days = <(String, num?)>[];
      var totalRow = -1;
      for (var rr = v + 1; rr < rows.length && rr <= v + 9; rr++) {
        final d = text(rr, c + 4);
        if (d.toUpperCase() == 'TOTAL') {
          totalRow = rr;
          break;
        }
        if (d.isNotEmpty) days.add((d, asNum(at(rr, c + 5))));
      }
      final end = totalRow < 0 ? v + 7 : totalRow;
      if (name.isEmpty) continue;
      slips.add(WeeklySlip(
        name: name,
        dailySalary: asNum(at(v, c)),
        nightSalary: asNum(at(v, c + 1)),
        otSalary: asNum(at(v, c + 2)),
        salaryPlusOt: asNum(at(v, c + 3)),
        saturdayExtra: asNum(at(v, c + 5)),
        pending: asNum(at(r + 1, c + 7)),
        totalAdvance: asNum(at(v, c + 7)),
        advance: valueAfter('ADVANCE', v, end),
        balanceAdvance: valueAfter('BAL ADVANCE', v, end),
        netSalary: asNum(at(v, c + 8)),
        days: days,
        daysWorked: totalRow < 0 ? null : asNum(at(totalRow, c)),
        nightDays: totalRow < 0 ? null : asNum(at(totalRow, c + 1)),
        otDays: totalRow < 0 ? null : asNum(at(totalRow, c + 2)),
        dailyWagesTotal: totalRow < 0 ? null : asNum(at(totalRow, c + 5)),
      ));
    }
  }
  if (slips.isEmpty) return null;
  final endDate = weekEndFromPeriod(period) ?? dateFromSheetName(sheet.name);
  if (endDate == null) return null;
  return PayWeek(
    end: endDate,
    period: period,
    sheetName: sheet.name,
    fileName: fileName,
    slips: slips,
  );
}

// ========================================================== MONTHLY PAYSLIP
//
// One sheet per year (or a few years). Each month is a block:
//   DECEMBER SALARY ON 05.01.2026
//   S.NO | NAME | SAL/DAY | WORKING DAYS | ... | SALARY | BALANCE | ROUND OFF | ... | BANK ACC NAME
//   ADMIN OFFICE            <- group rows
//   1 | SURESH NAGARAJAN | 1000 | 30 | ...

class SalaryRow {
  SalaryRow({
    required this.sno,
    required this.name,
    required this.group,
    required this.cells,
  });
  final String sno;
  final String name;
  final String group;

  /// Every column of the row: header text -> value, in sheet order.
  final List<(String, Object?)> cells;

  Object? _get(List<String> keys) {
    for (final k in keys) {
      for (final (h, v) in cells) {
        if (_norm(h) == _norm(k)) return v;
      }
    }
    return null;
  }

  num? n(List<String> keys) => asNum(_get(keys));

  num? get perDay => n(['SAL/DAY']);
  num? get days => n(['NO.OF. DAYS', 'WORKING DAYS', 'WORKING DAYS+OT']);
  num? get salary => n(['SALARY']);

  /// WAGES: taken during the month.
  num? get wages => n(['WAGES']);
  num? get balance => n(['BALANCE']);

  /// What is paid: ROUND OFF if the sheet has it, else BALANCE.
  num? get pay => n(['ROUND OFF']) ?? balance;
  num? get advance => n(['ADVANCE']);
  num? get balanceAdvance => n(['BAL _ ADVANCE', 'BAL ADVANCE', 'BAL_ADVANCE']);
  String get bank => asText(_get(['BANK ACC NAME']));
}

String _norm(String s) => s.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');

class SalaryMonth implements Comparable<SalaryMonth> {
  SalaryMonth({
    required this.month,
    required this.title,
    required this.sheetName,
    required this.fileName,
    required this.rows,
    required this.order,
  });
  final YearMonth month;

  /// As written, e.g. "DECEMBER SALARY ON 05.01.2026".
  final String title;
  final String sheetName;
  final String fileName;
  final List<SalaryRow> rows;

  /// Position in the workbook; later blocks win when a month repeats.
  final int order;

  List<String> get groups => {for (final r in rows) r.group}.toList();
  num get totalSalary => rows.fold<num>(0, (a, r) => a + (r.salary ?? 0));
  num get totalPay => rows.fold<num>(0, (a, r) => a + (r.pay ?? 0));
  num get totalWages => rows.fold<num>(0, (a, r) => a + (r.wages ?? 0));
  num get totalAdvance => rows.fold<num>(0, (a, r) => a + (r.advance ?? 0));

  /// The month the date after "ON" falls in, e.g. 05.01.2026.
  String get paidOn {
    final m = RegExp(r'ON\s+(\d{1,2}[./]\d{1,2}[./]\d{4})').firstMatch(title.toUpperCase());
    return m?.group(1)?.replaceAll('.', '/') ?? '';
  }

  /// Months between the salary month and payday: 1 when payday is in the next
  /// month as usual (December salary paid on 05.01). Null when there is no date.
  int? get paydayGap {
    final p = RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{4})$').firstMatch(paidOn);
    if (p == null) return null;
    final pm = int.parse(p.group(2)!), py = int.parse(p.group(3)!);
    return (py * 12 + pm) - (month.year * 12 + month.month);
  }

  /// Same people and amounts (used to drop exact copies).
  bool sameAs(SalaryMonth o) =>
      rows.length == o.rows.length &&
      [for (var i = 0; i < rows.length; i++) rows[i].cells.toString() == o.rows[i].cells.toString()]
          .every((x) => x);

  @override
  int compareTo(SalaryMonth o) => month.compareTo(o.month);
}

/// Every month block in a MONTHLY PAYSLIP workbook, in workbook order.
List<SalaryMonth> parseMonthlyPayslips(Uint8List bytes, {String fileName = ''}) {
  final out = <SalaryMonth>[];
  YearMonth? prev;
  for (final sheet in readXlsx(bytes)) {
    out.addAll(parseSalarySheet(sheet, fileName: fileName, orderFrom: out.length, prev: prev));
    if (out.isNotEmpty) prev = out.last.month;
  }
  return out;
}

List<SalaryMonth> parseSalarySheet(XlsxSheet sheet,
    {String fileName = '', int orderFrom = 0, YearMonth? prev}) {
  final rows = sheet.rows;
  String text(List<Object?> r, int c) => c >= 0 && c < r.length ? asText(r[c]) : '';

  // Header rows: S.NO and NAME.
  final headers = <int>[];
  for (var r = 0; r < rows.length; r++) {
    final keys = [for (var c = 0; c < rows[r].length; c++) _norm(text(rows[r], c))];
    if (keys.contains('SNO') && keys.contains('NAME')) headers.add(r);
  }

  final out = <SalaryMonth>[];
  for (var k = 0; k < headers.length; k++) {
    final h = headers[k];
    final next = k + 1 < headers.length ? headers[k + 1] : rows.length;

    // Title: the nearest cell above with "SALARY" in it.
    String title = '';
    for (var r = h - 1; r >= 0 && r >= h - 3 && title.isEmpty; r--) {
      for (var c = 0; c < rows[r].length; c++) {
        final t = text(rows[r], c);
        if (t.toUpperCase().contains('SALARY') && monthFromTitle(t) != null) {
          title = t.replaceAll(RegExp(r'\s+'), ' ');
          break;
        }
      }
    }
    if (title.isEmpty) continue;
    final ym = salaryMonthOf(title, prev);
    if (ym == null) continue;

    final hr = rows[h];
    final cols = <(int, String)>[
      for (var c = 0; c < hr.length; c++)
        if (text(hr, c).isNotEmpty) (c, text(hr, c)),
    ];
    final cNo = cols.firstWhere((x) => _norm(x.$2) == 'SNO').$1;
    final cName = cols.firstWhere((x) => _norm(x.$2) == 'NAME').$1;

    var group = '';
    final list = <SalaryRow>[];
    for (var r = h + 1; r < next; r++) {
      final row = rows[r];
      final first = text(row, cNo);
      final name = text(row, cName);
      if (asNum(first) != null && name.isNotEmpty) {
        list.add(SalaryRow(
          sno: first,
          name: name,
          group: group,
          cells: [
            for (final (c, label) in cols)
              if (c != cNo && c != cName) (label.trim(), c < row.length ? row[c] : null),
          ],
        ));
      } else if (first.isNotEmpty &&
          asNum(first) == null &&
          name.isEmpty &&
          !first.toUpperCase().contains('SALARY') &&
          row.skip(cNo + 1).every((v) => v == null || asText(v).isEmpty)) {
        group = first.toUpperCase();
      }
    }
    if (list.isEmpty) continue;
    out.add(SalaryMonth(
      month: ym,
      title: title,
      sheetName: sheet.name,
      fileName: fileName,
      rows: list,
      order: orderFrom + out.length,
    ));
    prev = ym;
  }
  return out;
}

/// The month named at the start of a title like "DECEMBER SALARY ON 05.01.2026".
int? monthFromTitle(String title) {
  final w = RegExp(r'[A-Za-z]+').firstMatch(title.trim());
  return w == null ? null : monthFromName(w.group(0)!);
}

/// Which year and month a salary block is for.
/// "JAN 2019 SALARY ON 04.02.2019" names the year. Otherwise the salary month is
/// the named month nearest before the pay date ("DECEMBER ... ON 05.01.2026" is
/// December 2025). If that lands on or before the block above it, the next year
/// is tried, since blocks run oldest to newest.
YearMonth? salaryMonthOf(String title, YearMonth? prev) {
  final month = monthFromTitle(title);
  if (month == null) return null;
  final t = title.toUpperCase();
  final paid = RegExp(r'ON\s+(\d{1,2})[./](\d{1,2})[./](\d{4})').firstMatch(t);
  final before = paid == null ? t : t.substring(0, paid.start);
  final named = RegExp(r'\b(20\d\d)\b').firstMatch(before);
  if (named != null) return YearMonth(int.parse(named.group(1)!), month);
  if (paid == null) {
    if (prev == null) return null;
    final y = month > prev.month ? prev.year : prev.year + 1;
    return YearMonth(y, month);
  }
  final pm = int.parse(paid.group(2)!), py = int.parse(paid.group(3)!);
  final payIndex = py * 12 + pm - 1;
  // Pick the year that puts the salary month closest to one month before payday.
  YearMonth best = YearMonth(py, month);
  var bestGap = 1 << 30;
  for (final y in [py - 1, py, py + 1]) {
    final gap = ((payIndex - (y * 12 + month - 1)) - 1).abs();
    if (gap < bestGap) {
      bestGap = gap;
      best = YearMonth(y, month);
    }
  }
  if (prev != null && best.compareTo(prev) <= 0) {
    final bumped = YearMonth(best.year + 1, month);
    final ahead = bumped.compareTo(prev);
    if (ahead > 0 && ahead <= 3) return bumped;
  }
  return best;
}
