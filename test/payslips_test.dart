import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:salary_viewer/format.dart';
import 'package:salary_viewer/payslips.dart';
import 'package:salary_viewer/xlsx_reader.dart';

void main() {
  test('week end date from the period text or sheet name', () {
    expect(weekEndFromPeriod('30 NOV TO 05 DEC 2026'), DateTime(2026, 12, 5));
    expect(weekEndFromPeriod('13 JULY TO 18 JULY 2026'), DateTime(2026, 7, 18));
    expect(weekEndFromPeriod('31 AUG TO 05 SEPT 2026'), DateTime(2026, 9, 5));
    expect(dateFromSheetName('05.12.2026'), DateTime(2026, 12, 5));
    expect(dateFromSheetName('Sheet25'), null);
  });

  test('salary month from the block title', () {
    expect(salaryMonthOf('DECEMBER SALARY ON 05.01.2026', null), const YearMonth(2025, 12));
    expect(salaryMonthOf('JAN 2019 SALARY ON 04.02.2019', null), const YearMonth(2019, 1));
    expect(salaryMonthOf('FEB SALARY 2019 ON 05.02.2019', null), const YearMonth(2019, 2));
    expect(salaryMonthOf('APRIL SALARY ON 30.04.2022', null), const YearMonth(2022, 4));
    // Typo in the sheet: paid "03.05.2020" for June. Still June 2020.
    expect(salaryMonthOf('JUNE SALARY ON 03.05.2020', const YearMonth(2020, 4)),
        const YearMonth(2020, 6));
    // Typo: "05.01.2021" after November 2021 is December 2021.
    expect(salaryMonthOf('DECEMBER SALARY ON 05.01.2021', const YearMonth(2021, 11)),
        const YearMonth(2021, 12));
  });

  test('reads a weekly payslip sheet', () {
    final w = parsePayWeekSheet(XlsxSheet('05.12.2026', [
      ['NAME', 'MALIK', null, null, 46154, '30 NOV TO 05 DEC 2026', null, null, 'WEEKLY PAY SLIP'],
      ['DAILY SALARY', 'NIGHT SAL', 'OT SALARY', 'SAL + OT', 'DAY', 'DAILY WAGES', 'PENDING', 'X', 'NET SALARY'],
      [4275, 0, 0, 4275, 'L SAT EXTRA', null, 'TOTAL ADVANCE', 12400, 1875],
      [null, null, null, null, 'Mon', 500],
      [null, null, null, null, 'Tue', 400],
      [null, null, null, null, 'Wed', 400, 'ADVANCE', 700],
      [null, null, null, null, 'Thu', 400],
      [null, null, null, null, 'Fri', null, 'BAL ADVANCE', 11700],
      [null, null, null, null, 'Sat'],
      [4.5, null, null, null, 'Total', 1700],
    ]))!;
    expect(w.end, DateTime(2026, 12, 5));
    final s = w.slips.single;
    expect(s.name, 'MALIK');
    expect(s.advance, 700);
    expect(s.balanceAdvance, 11700);
    expect(s.daysWorked, 4.5);
    expect(s.dailyWagesTotal, 1700);
    expect(s.pending, null);
    expect(s.days.length, 6);
    expect(s.netSalary, 1875);
  });

  test('reads monthly salary blocks with groups', () {
    final m = parseSalarySheet(XlsxSheet('Sheet1', [
      ['DECEMBER SALARY ON 05.01.2026'],
      ['S.NO', 'NAME ', 'SAL/DAY', 'NO.OF. DAYS', 'WAGES', 'SALARY ', 'BALANCE', 'ROUND OFF', 'BANK ACC NAME'],
      ['ADMIN OFFICE'],
      [1, 'ZAHOOR', 735, 30, null, 22050, 17050, 17050, 'ZAHOOR-SBI'],
      ['STAFFS'],
      [5, 'VINOD', 900, 33.5, 7800, 30150, 19350, 19350, null],
    ]));
    expect(m.single.month, const YearMonth(2025, 12));
    expect(m.single.groups, ['ADMIN OFFICE', 'STAFFS']);
    expect(m.single.rows.last.pay, 19350);
    expect(m.single.totalSalary, 52200);
    expect(m.single.rows.first.bank, 'ZAHOOR-SBI');
  });

  test('real files', () {
    final w = Platform.environment['WEEKLY_XLSX'];
    final mo = Platform.environment['MONTHLY_XLSX'];
    if (w == null || mo == null) return;
    final weeks = parseWeeklyPayslips(File(w).readAsBytesSync());
    for (final x in weeks) {
      // ignore: avoid_print
      print('${x.sheetName} -> ${fmtDate(x.end)} ${x.slips.length} slips, net ${x.totalNet}');
    }
    final months = parseMonthlyPayslips(File(mo).readAsBytesSync());
    for (final m in months) {
      // ignore: avoid_print
      print('${m.sheetName}: "${m.title}" -> ${m.month.label}, ${m.rows.length} people, groups ${m.groups}');
    }
  });
}
