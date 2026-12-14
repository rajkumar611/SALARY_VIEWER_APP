import 'dart:typed_data';

import 'xlsx_reader.dart';

/// Column names exactly as they appear in the Excel header row.
class Col {
  static const sl = 'SL.NO';
  static const name = 'NAME';
  static const sal = 'SAL';
  static const lastSatExt = 'LAST SAT EXT';
  static const adv = 'ADV';
  static const days = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT'];
  static const total = 'TOTAL';
  static const present = 'PRESENT';
  static const nightOt = 'NIGHT OT';
  static const dayOt = 'DAY OT';
  static const noOfDays = 'NO OF DAYS';
  static const presentSal = 'PRESENT SAL';
  static const totalSal = 'TOTAL SAL';
  static const satExt = 'SAT EXT';
}

class WorkerWeek {
  WorkerWeek({
    required this.sl,
    required this.name,
    required this.section,
    required this.values,
    required this.headers,
  });

  final Object? sl;
  final String name;
  final String? section;

  /// Header name (trimmed, upper case) -> cell value.
  final Map<String, Object?> values;

  /// Header names in sheet order, for showing every column.
  final List<String> headers;

  String get key => normalizeName(name);

  Object? operator [](String col) => values[col];
  num? n(String col) => asNum(values[col]);

  num? get rate => n(Col.sal);
  num? get advance => n(Col.adv);
  num? get taken => n(Col.total);
  num? get present => n(Col.present);
  num? get noOfDays => n(Col.noOfDays);
  num? get earned => n(Col.presentSal);
  num? get balance => n(Col.totalSal);
  num? get satExt => n(Col.satExt);
  num? get lastSatExt => n(Col.lastSatExt);
  num? get nightOt => n(Col.nightOt);
  num? get dayOt => n(Col.dayOt);
}

class Week {
  Week({
    required this.sheetName,
    required this.title,
    required this.workers,
    required this.sections,
    required this.totalBalance,
    required this.notes,
  });

  final String sheetName;
  final String title;
  final List<WorkerWeek> workers;

  /// Section names in sheet order ("TRAY SECTION", ...). Empty if none.
  final List<String> sections;

  /// The TOTAL row value from the sheet (TOTAL SAL column), if present.
  final num? totalBalance;
  final List<String> notes;

  /// "05/01/2026 TO 10/01/2026" taken from the title, else the sheet name.
  String get range {
    final i = title.indexOf(' - ');
    return i >= 0 ? title.substring(i + 3).trim() : sheetName;
  }

  num sumOf(num? Function(WorkerWeek w) f) =>
      workers.fold<num>(0, (a, w) => a + (f(w) ?? 0));

  int get workersPresent => workers.where((w) => (w.present ?? 0) > 0).length;
}

class Report {
  Report(this.weeks);

  /// In workbook order (oldest first).
  final List<Week> weeks;

  /// All distinct worker keys, ordered by first appearance (latest week first).
  List<String> get workerKeys {
    final seen = <String>{};
    final out = <String>[];
    for (final w in weeks.reversed) {
      for (final ww in w.workers) {
        if (seen.add(ww.key)) out.add(ww.key);
      }
    }
    return out;
  }

  /// Every week a worker appears in, newest first, with the week it belongs to.
  List<(Week, WorkerWeek)> historyOf(String key) {
    final out = <(Week, WorkerWeek)>[];
    for (final w in weeks.reversed) {
      for (final ww in w.workers) {
        if (ww.key == key) out.add((w, ww));
      }
    }
    return out;
  }

  /// The salary rate one week earlier for this worker, or null.
  num? previousRate(Week week, String key) {
    final i = weeks.indexOf(week);
    for (var j = i - 1; j >= 0; j--) {
      for (final ww in weeks[j].workers) {
        if (ww.key == key) return ww.rate;
      }
    }
    return null;
  }
}

String normalizeName(String s) =>
    s.trim().toUpperCase().replaceAll(RegExp(r'\s+'), ' ');

num? asNum(Object? v) {
  if (v is num) return v;
  if (v is String) return num.tryParse(v.trim());
  return null;
}

Report parseReport(Uint8List bytes) => Report(
      readXlsx(bytes).map(parseWeek).whereType<Week>().toList(),
    );

/// Turns one weekly sheet into a [Week]. Returns null for sheets that do not
/// have the "SL.NO / NAME" header row.
Week? parseWeek(XlsxSheet sheet) {
  final rows = sheet.rows;
  String cell(List<Object?> r, int i) =>
      i < r.length && r[i] != null ? r[i].toString().trim() : '';

  final h = rows.indexWhere(
      (r) => cell(r, 0).toUpperCase() == 'SL.NO' || cell(r, 1).toUpperCase() == 'NAME');
  if (h < 0) return null;

  var title = '';
  for (var i = 0; i < h; i++) {
    final t = rows[i].whereType<Object>().map((e) => e.toString()).join(' ').trim();
    if (t.isNotEmpty) {
      title = t;
      break;
    }
  }

  final headers = <String>[];
  final headerIdx = <int>[];
  for (var c = 0; c < rows[h].length; c++) {
    final name = cell(rows[h], c).toUpperCase().replaceAll(RegExp(r'\s+'), ' ');
    if (name.isEmpty) continue;
    headers.add(name);
    headerIdx.add(c);
  }
  final totalSalCol = headerIdx[headers.indexOf(Col.totalSal).clamp(0, headers.length - 1)];

  final workers = <WorkerWeek>[];
  final sections = <String>[];
  final notes = <String>[];
  String? section;
  num? totalBalance;

  for (var r = h + 1; r < rows.length; r++) {
    final row = rows[r];
    if (row.every((v) => v == null || v.toString().trim().isEmpty)) continue;
    final a = row.isNotEmpty ? row[0] : null;
    final b = cell(row, 1);
    final aText = a?.toString().trim() ?? '';

    if (aText.toUpperCase() == 'TOTAL') {
      totalBalance = asNum(totalSalCol < row.length ? row[totalSalCol] : null) ??
          row.skip(1).map(asNum).whereType<num>().fold<num?>(null, (p, e) => e);
      continue;
    }
    if (a is num || (aText.isEmpty && b.isNotEmpty && row.skip(2).any((v) => v is num))) {
      if (b.isEmpty) continue;
      final values = <String, Object?>{};
      for (var k = 0; k < headers.length; k++) {
        final c = headerIdx[k];
        values[headers[k]] = c < row.length ? row[c] : null;
      }
      workers.add(WorkerWeek(
        sl: a,
        name: b,
        section: section,
        values: values,
        headers: headers,
      ));
      continue;
    }
    if (aText.isNotEmpty && b.isEmpty && row.skip(1).every((v) => v == null)) {
      section = aText;
      sections.add(aText);
      continue;
    }
    final text = row.whereType<Object>().map((e) => e.toString().trim()).where((e) => e.isNotEmpty).join(' ');
    if (text.isNotEmpty) notes.add(text);
  }

  return Week(
    sheetName: sheet.name,
    title: title.isEmpty ? sheet.name : title,
    workers: workers,
    sections: sections,
    totalBalance: totalBalance,
    notes: notes,
  );
}
