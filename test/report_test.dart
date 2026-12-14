import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:salary_viewer/report.dart';
import 'package:salary_viewer/format.dart';

void main() {
  final path = Platform.environment['XLSX'];
  test('format', () {
    expect(fmtNum(123456), '1,23,456');
    expect(fmtNum(-3550), '-3,550');
    expect(fmtNum(5.5), '5.5');
    expect(fmtMoney(41365), '₹41,365');
  });
  test('parses real file', () {
    if (path == null) return;
    final r = parseReport(File(path).readAsBytesSync());
    expect(r.weeks.length, 49);
    final first = r.weeks.first;
    expect(first.range, '05/01/2026 TO 10/01/2026');
    expect(first.workers.length, 17);
    expect(first.workers.first.name, 'MALIK');
    expect(first.workers.first.balance, 5100);
    expect(first.workers.first.present, 5.5 + 0.5);
    expect(first.totalBalance, 24600);
    final last = r.weeks.last;
    expect(last.sections, ['TRAY SECTION', 'POUCH SECTION', 'WOOD SECTION']);
    expect(last.workers.length, 18);
    expect(last.totalBalance, 41365);
    expect(last.notes, ['YELLOW COLOUR SAL INCREASED']);
    expect(last.workers.where((w) => w.section == 'WOOD SECTION').map((w) => w.name), ['MAQBOOL', 'SANA', 'CHAN']);
    final eid = r.weeks.firstWhere((w) => w.sheetName == '20.03.2026').workers.first;
    expect(eid['SAT'], 'EID UL FITR');
    for (final w in r.weeks) {
      final s = w.sumOf((x) => x.balance);
      // print mismatch between TOTAL row and sum of balances
      if (w.totalBalance != null && (s - w.totalBalance!).abs() > 0.01) {
        print('${w.sheetName}: total row ${w.totalBalance} vs sum $s');
      }
      expect(w.workers.isNotEmpty, true);
    }
    print('workers: ${r.workerKeys.length} ${r.workerKeys}');
  });
}
