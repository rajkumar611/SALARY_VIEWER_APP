import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:salary_viewer/format.dart';
import 'package:salary_viewer/ledger.dart';
import 'package:salary_viewer/xlsx_reader.dart';

void main() {
  test('month names', () {
    expect(monthFromName('JANUARY'), 1);
    expect(monthFromName('SEPT'), 9);
    expect(monthFromName('Aug'), 8);
    expect(monthFromName('OCT'), 10);
    expect(monthFromName('JJ'), null);
  });

  test('parses a ledger block and undoes swapped dates', () {
    // 46054 = 1 Feb 2026 in Excel, really 2 Jan 2026 (a Friday).
    final sheet = XlsxSheet('LEDGER DETAILS', [
      ['JANUARY'],
      ['S.NO', 'DATE', 'DAY', 'DESCRIPTION', 'DEBIT', 'CREDIT', 'REMARK'],
      ['JANUARY'],
      [1, 46023, 'THURSDAY', 'JJ OFFICE', null, 714500, 'DILSHAD'],
      [2, 46054, 'FRIDAY', 'FEROZ TRAY', 200000, null, 'DILSHAD'],
      [3, '13/1/2026', 'TUESDAY', 'CITY', null, 335000, 'SALMA'],
      [],
      [null, null, null, null, 200000, 1049500],
      ['TOTAL AVAILABLE LOCKER BALANCE', null, null, null, 849500],
    ]);
    final l = parseLedgerSheet(sheet);
    expect(l.months.length, 1);
    final m = l.months.first;
    expect(m.month, 1);
    expect(m.label, 'January 2026');
    expect(m.entries.length, 3);
    expect(m.entries.map((e) => e.dateText), ['01/01/2026', '02/01/2026', '13/01/2026']);
    expect(m.moneyIn, 1049500);
    expect(m.moneyOut, 200000);
    expect(m.balance, 849500);
    expect(m.entries[2].remark, 'SALMA');
    expect(m.entries.map((e) => e.balance), [714500, 514500, 849500]);
    expect(m.entries.every((e) => !e.balanceFromSheet), true);
  });

  test('uses CARRY FORWARD when filled, works it out when empty', () {
    final sheet = XlsxSheet('LEDGER DETAILS', [
      ['S.NO', 'DATE', 'DAY', 'DESCRIPTION', 'DEBIT', 'CREDIT', 'CARRY FORWARD', 'REMARK'],
      ['OCT'],
      [1, '01-10-2026', 'THURSDAY', 'JJ OFFICE', null, 247900, 247900, 'DILSHAD'],
      [2, '01-10-2026', 'THURSDAY', 'OFFICE EXP', 27900, null, 220000, 'DILSHAD'],
      [3, '02-10-2026', 'FRIDAY', 'CITY', null, 50000, null, 'JJ'],
    ]);
    final m = parseLedgerSheet(sheet).months.single;
    expect(m.entries.map((e) => e.balance), [247900, 220000, 270000]);
    expect(m.entries.map((e) => e.balanceFromSheet), [true, true, false]);
    expect(m.entries.last.remark, 'JJ');
  });

  test('parses the real file', () {
    final path = Platform.environment['LEDGER_XLSX'];
    if (path == null) return;
    final l = parseLedger(File(path).readAsBytesSync());
    // One block per month from January, in order (more get added each month).
    expect(l.months.map((m) => m.month).take(10), [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]);
    expect(l.months.map((m) => m.yearMonth?.year).toSet(), {2026});
    var unreadable = 0, wrongMonth = 0, wrongDay = 0;
    const days = ['MONDAY', 'TUESDAY', 'WEDNESDAY', 'THURSDAY', 'FRIDAY', 'SATURDAY', 'SUNDAY'];
    for (final m in l.months) {
      final diff = m.balance - (m.moneyIn - m.moneyOut);
      // ignore: avoid_print
      print('${m.label}: ${m.entries.length} entries, in ${m.moneyIn}, out ${m.moneyOut}, '
          'locker ${m.lockerBalance}${diff.abs() > 0.01 ? '  MISMATCH $diff' : ''}');
      for (final e in m.entries) {
        if (e.date == null) {
          unreadable++;
          // ignore: avoid_print
          print('  unreadable date: ${e.sno} "${e.dateText}" ${e.description}');
          continue;
        }
        if (e.date!.month != m.month) wrongMonth++;
        if (e.day.isNotEmpty && days[e.date!.weekday - 1] != e.day.trim().toUpperCase()) {
          wrongDay++;
          // ignore: avoid_print
          print('  day mismatch: ${m.name} ${e.sno} ${e.dateText} ${e.day} ${e.description}');
        }
      }
    }
    // ignore: avoid_print
    print('unreadable $unreadable, outside month $wrongMonth, day mismatch $wrongDay');
    expect(l.months[9].lockerBalance, 65000);
    for (final m in l.months) {
      // The last running balance must equal the sheet's locker balance.
      expect(m.entries.last.balance, m.lockerBalance, reason: m.label);
    }
    final oct = l.months[9];
    final city = oct.entries.firstWhere((e) => e.description == 'CITY');
    if (city.balanceFromSheet) expect(city.balance, 250000);
  });
}
