import 'dart:typed_data';

import 'report.dart' show asNum;
import 'xlsx_reader.dart';

/// The sheet we read from "JJ DAILY EXP, ATTENDANCE 2026.xlsx".
const ledgerSheetName = 'LEDGER DETAILS';

/// One line of the ledger: S.NO, DATE, DAY, DESCRIPTION, DEBIT, CREDIT, REMARK.
class LedgerEntry {
  LedgerEntry({
    required this.sno,
    required this.date,
    required this.dateText,
    required this.day,
    required this.description,
    required this.debit,
    required this.credit,
    required this.remark,
    this.carryForward,
  });

  final Object? sno;

  /// The real date, with Excel's day/month swap undone. Null if unreadable.
  final DateTime? date;

  /// The date as it should read (dd/mm/yyyy), or the raw cell text.
  final String dateText;
  final String day;
  final String description;

  /// Money out.
  final num? debit;

  /// Money in.
  final num? credit;

  /// Who handled it (DILSHAD, SALMA, JJ, ...).
  final String remark;

  /// The CARRY FORWARD cell from the sheet, if filled in.
  final num? carryForward;

  /// Balance after this entry: [carryForward] when the sheet has it, else
  /// worked out from the line above (previous balance + credit - debit).
  num balance = 0;

  /// True when [balance] came from the sheet's CARRY FORWARD column.
  bool get balanceFromSheet => carryForward != null;
}

/// One month block of the sheet.
class LedgerMonth {
  LedgerMonth({
    required this.name,
    required this.month,
    required this.entries,
    required this.totalDebit,
    required this.totalCredit,
    required this.lockerBalance,
  });

  /// As written in the sheet, e.g. "JANUARY", "SEPT".
  final String name;

  /// 1-12, or null if the name is not a month.
  final int? month;

  /// In sheet order.
  final List<LedgerEntry> entries;

  /// The totals row under the entries, if present.
  final num? totalDebit;
  final num? totalCredit;

  /// "TOTAL AVAILABLE LOCKER BALANCE" from the sheet, if present.
  final num? lockerBalance;

  num get sumDebit => entries.fold<num>(0, (a, e) => a + (e.debit ?? 0));
  num get sumCredit => entries.fold<num>(0, (a, e) => a + (e.credit ?? 0));

  num get moneyIn => totalCredit ?? sumCredit;
  num get moneyOut => totalDebit ?? sumDebit;
  num get balance => lockerBalance ?? (moneyIn - moneyOut);

  /// Full month name with year, e.g. "October 2026".
  String get label {
    final m = month;
    final years = entries.map((e) => e.date?.year).whereType<int>().toList();
    final year = years.isEmpty ? null : _mostCommon(years);
    final base = m == null ? name : _monthNames[m - 1];
    return year == null ? base : '$base $year';
  }
}

class Ledger {
  Ledger(this.months);

  /// In sheet order (oldest first).
  final List<LedgerMonth> months;
}

const _monthNames = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];

/// "JANUARY", "Jan", "SEPT", "Sep." -> 1..12, else null.
int? monthFromName(String s) {
  final t = s.trim().toUpperCase().replaceAll('.', '');
  if (t.length < 3) return null;
  for (var i = 0; i < 12; i++) {
    if (_monthNames[i].toUpperCase().startsWith(t)) return i + 1;
  }
  return null;
}

Ledger parseLedger(Uint8List bytes) {
  final sheets = readXlsx(bytes,
      only: (name) => name.trim().toUpperCase() == ledgerSheetName);
  if (sheets.isEmpty) {
    throw Exception('The file has no "$ledgerSheetName" sheet.');
  }
  return parseLedgerSheet(sheets.first);
}

Ledger parseLedgerSheet(XlsxSheet sheet) {
  final rows = sheet.rows;
  String cell(List<Object?> r, int i) =>
      i >= 0 && i < r.length && r[i] != null ? r[i].toString().trim() : '';
  String up(List<Object?> r, int i) =>
      cell(r, i).toUpperCase().replaceAll(RegExp(r'\s+'), ' ');

  // Header rows: "S.NO | DATE | DAY | DESCRIPTION | DEBIT | CREDIT | REMARK".
  final headers = <int>[];
  for (var r = 0; r < rows.length; r++) {
    final row = rows[r];
    final names = [for (var c = 0; c < row.length; c++) up(row, c)];
    if (names.contains('DESCRIPTION') && names.contains('DEBIT') && names.contains('CREDIT')) {
      headers.add(r);
    }
  }

  final months = <LedgerMonth>[];
  for (var k = 0; k < headers.length; k++) {
    final h = headers[k];
    final end = k + 1 < headers.length ? headers[k + 1] : rows.length;
    final hr = rows[h];
    int col(String name) {
      for (var c = 0; c < hr.length; c++) {
        if (up(hr, c) == name) return c;
      }
      return -1;
    }

    final cNo = col('S.NO') >= 0 ? col('S.NO') : 0;
    final cDate = col('DATE');
    final cDay = col('DAY');
    final cDesc = col('DESCRIPTION');
    final cDebit = col('DEBIT');
    final cCredit = col('CREDIT');
    final cRemark = col('REMARK');
    final cCarry = col('CARRY FORWARD');

    // Month name: the text row right under the header, else the row above.
    String name = '';
    int? month;
    var first = h + 1;
    if (first < end) {
      final t = cell(rows[first], cNo);
      if (t.isNotEmpty && monthFromName(t) != null) {
        name = t;
        month = monthFromName(t);
        first++;
      }
    }
    if (month == null) {
      for (var r = h - 1; r >= 0 && r >= h - 3; r--) {
        final t = cell(rows[r], cNo);
        if (t.isNotEmpty && monthFromName(t) != null) {
          name = t;
          month = monthFromName(t);
          break;
        }
      }
    }

    final entries = <LedgerEntry>[];
    num? totalDebit, totalCredit, locker;
    Object? at(List<Object?> r, int c) => c >= 0 && c < r.length ? r[c] : null;

    for (var r = first; r < end; r++) {
      final row = rows[r];
      final a = at(row, cNo);
      final aText = cell(row, cNo).toUpperCase();
      final desc = cell(row, cDesc);
      final debit = asNum(at(row, cDebit));
      final credit = asNum(at(row, cCredit));

      if (aText.startsWith('TOTAL AVAILABLE') || aText.contains('LOCKER BALANCE')) {
        locker = asNum(at(row, cDebit)) ??
            [for (var c = cNo + 1; c <= cRemark; c++) asNum(at(row, c))].whereType<num>().firstOrNull;
        continue;
      }
      if ((a is num || asNum(a) != null) && (desc.isNotEmpty || debit != null || credit != null)) {
        final day = cell(row, cDay);
        final (date, text) = _fixDate(at(row, cDate), month, day);
        entries.add(LedgerEntry(
          sno: a,
          date: date,
          dateText: text,
          day: day,
          description: desc,
          debit: debit,
          credit: credit,
          remark: cell(row, cRemark),
          carryForward: asNum(at(row, cCarry)),
        ));
        continue;
      }
      if (aText.isEmpty && desc.isEmpty && (debit != null || credit != null) && entries.isNotEmpty) {
        totalDebit = debit;
        totalCredit = credit;
      }
    }

    if (entries.isEmpty && month == null) continue;
    num running = 0;
    for (final e in entries) {
      running = e.carryForward ?? running + (e.credit ?? 0) - (e.debit ?? 0);
      e.balance = running;
    }
    months.add(LedgerMonth(
      name: name.isEmpty ? 'Month ${months.length + 1}' : name,
      month: month,
      entries: entries,
      totalDebit: totalDebit,
      totalCredit: totalCredit,
      lockerBalance: locker,
    ));
  }
  return Ledger(months);
}

const _weekdays = ['MONDAY', 'TUESDAY', 'WEDNESDAY', 'THURSDAY', 'FRIDAY', 'SATURDAY', 'SUNDAY'];

/// Excel often stores "02/01/2026" (2 January) as 1 February. The sheet also has
/// dates typed as text "13/1/2026". We try both readings and keep the one whose
/// weekday matches the DAY column, else the one in the block's month.
(DateTime?, String) _fixDate(Object? v, int? blockMonth, String dayName) {
  final candidates = <DateTime>[];
  void add(int y, int m, int d) {
    if (m < 1 || m > 12 || d < 1 || d > 31) return;
    final dt = DateTime(y, m, d);
    if (dt.month == m && dt.day == d && !candidates.contains(dt)) candidates.add(dt);
  }

  String raw = v?.toString().trim() ?? '';
  final n = asNum(v);
  if (n != null && n > 20000 && n < 80000) {
    // Excel serial date (days since 1899-12-30).
    final dt = DateTime(1899, 12, 30).add(Duration(days: n.floor()));
    add(dt.year, dt.month, dt.day); // as stored
    add(dt.year, dt.day, dt.month); // day and month swapped
  } else {
    final m = RegExp(r'^(\d{1,2})[./\-](\d{1,2})[./\-](\d{2,4})').firstMatch(raw);
    if (m != null) {
      var y = int.parse(m.group(3)!);
      if (y < 100) y += 2000;
      final a = int.parse(m.group(1)!), b = int.parse(m.group(2)!);
      add(y, b, a); // dd/mm/yyyy (Indian style)
      add(y, a, b);
    }
  }
  if (candidates.isEmpty) return (null, raw);

  final wd = _weekdays.indexWhere((w) => dayName.toUpperCase().startsWith(w.substring(0, 3)));
  DateTime pick = candidates.first;
  final byDay = wd < 0 ? <DateTime>[] : candidates.where((d) => d.weekday == wd + 1).toList();
  final byMonth = candidates.where((d) => d.month == blockMonth).toList();
  if (byDay.length == 1) {
    pick = byDay.first;
  } else if (byMonth.isNotEmpty) {
    pick = byDay.where(byMonth.contains).firstOrNull ?? byMonth.first;
  } else if (byDay.isNotEmpty) {
    pick = byDay.first;
  }
  return (pick, fmtDate(pick));
}

String fmtDate(DateTime d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.day)}/${two(d.month)}/${d.year}';
}

T _mostCommon<T>(List<T> xs) {
  final counts = <T, int>{};
  for (final x in xs) {
    counts[x] = (counts[x] ?? 0) + 1;
  }
  return counts.entries.reduce((a, b) => b.value > a.value ? b : a).key;
}
