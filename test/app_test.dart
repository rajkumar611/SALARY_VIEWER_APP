import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salary_viewer/data_service.dart';
import 'package:salary_viewer/format.dart';
import 'package:salary_viewer/ledger.dart';
import 'package:salary_viewer/main.dart';
import 'package:salary_viewer/payslips.dart';
import 'package:salary_viewer/registers.dart';
import 'package:salary_viewer/xlsx_reader.dart';

final _empty = LoadedFolder(const [], 2026, false);

/// Small made-up data so the screens can be checked without the real files.
AppData sampleData() {
  final d = AppData();
  for (final s in Section.values) {
    d.folders[s] = _empty;
  }
  d.sales = [
    parseSalesSheet(
      XlsxSheet('Sheet1', [
        ['Sales Register Report From: 2026/11/01 To: 2026/11/30'],
        ['SI NO', 'INV Id', 'Date', 'Customer Code', 'Customer Name', 'Total Qty', 'Subtotal',
          'Tax', 'Total'],
        [1, 'JJ0002', '30-11-2026', 'GRT', 'GRT JEWELLERS (INDIA) PVT LTDA VERY LONG BRANCH NAME',
          46, 1000, 180, 1180],
        [2, 'JJ0001', '02-11-2026', 'VBC', 'VBC JEWELLERS', 1, 500, 90, 590],
      ]),
      fileName: 'NOVEMBER.xlsx',
    )
  ];
  d.purchase = [
    parsePurchaseSheet(
      XlsxSheet('export', [
        ['S.NO', 'Customer Name', 'Inv No', 'Inv Date', 'Sub Total', 'Tax %', 'Tax', 'Total'],
        [1, 'A.N.GLASS', 656, 46353, 46400, 0.18, 8352, 54752],
        [2, 'MSK PLYWOODS', 1600, '07/11/20526', 411950, 0.18, 74151, 48610],
      ]),
      fileName: 'NOVEMBER.xlsx',
      folderYear: 2026,
    )
  ];
  d.product = [
    parseProductSheet(
      XlsxSheet('Sheet1', [
        ['Id', 'Item Size', 'Product Name', 'Category', 'QTY', 'Item Price', 'Sub Total'],
        [1, '9X10', 'RING BOX', 'PLUS BOX', 10, 100, 1000],
        [1, null, 'BOARD', 'ANGEL ADS', 2, 300, 600],
      ]),
      fileName: 'NOVEMBER.xlsx',
    )
  ];
  d.ledgerMonths = parseLedgerSheet(XlsxSheet('LEDGER DETAILS', [
    ['S.NO', 'DATE', 'DAY', 'DESCRIPTION', 'DEBIT', 'CREDIT', 'REMARK'],
    ['NOVEMBER'],
    [1, '2/11/2026', 'MONDAY', 'JJ OFFICE', null, 5000, 'DILSHAD'],
    [2, '3/11/2026', 'TUESDAY', 'TEA', 200, null, 'SALMA'],
  ])).months;
  d.weeks = [
    for (final (sheet, period, net) in [
      ('21.11.2026', '16 NOV TO 21 NOV 2026', 1500),
      ('28.11.2026', '23 NOV TO 28 NOV 2026', 1875),
    ])
      parsePayWeekSheet(XlsxSheet(sheet, [
        ['NAME', 'JEELAN', null, null, null, period, null, null, 'WEEKLY PAY SLIP'],
        ['DAILY SALARY', 'NIGHT SAL', 'OT SALARY', 'SAL + OT', 'DAY', 'DAILY WAGES', 'PENDING', 'X',
          'NET SALARY'],
        [4275, 0, 0, 4275, 'L SAT EXTRA', null, 'TOTAL ADVANCE', 12400, net],
        [null, null, null, null, 'Mon', 500],
        [null, null, null, null, 'Tue', 400],
        [null, null, null, null, 'Wed', 400, 'ADVANCE', 700],
        [null, null, null, null, 'Thu', 400],
        [null, null, null, null, 'Fri', null, 'BAL ADVANCE', 11700],
        [null, null, null, null, 'Sat'],
        [4.5, null, null, null, 'Total', 1700],
      ]))!,
  ];
  d.salaryMonths = parseSalarySheet(XlsxSheet('2025', [
    ['DECEMBER SALARY ON 05.01.2026'],
    ['S.NO', 'NAME ', 'SAL/DAY', 'NO.OF. DAYS', 'WAGES', 'SALARY ', 'BALANCE', 'ROUND OFF',
      'BANK ACC NAME'],
    ['ADMIN OFFICE'],
    [1, 'ZAHOOR', 735, 30, null, 22050, 17050, 17050, 'ZAHOOR-SBI'],
  ]));
  return d;
}

/// The real files, when REAL_DIR holds sales.xlsx, purchase.xlsx, product.xlsx,
/// ledger.xlsx, weekly.xlsx and monthly.xlsx.
AppData? realData() {
  final dir = Platform.environment['REAL_DIR'];
  if (dir == null) return null;
  final when = DateTime(2026, 12, 16, 12, 30);
  LoadedFolder f(String file, String name) =>
      LoadedFolder([FolderFile(name, when, File('$dir/$file').readAsBytesSync())], 2026, false);
  return AppData()
    ..set(Section.weeklyPayslip, f('weekly.xlsx', 'WEEKLY PAYSLIP.xlsx'))
    ..set(Section.sales, f('sales.xlsx', 'NOVEMBER.xlsx'))
    ..set(Section.purchase, f('purchase.xlsx', 'NOVEMBER.xlsx'))
    ..set(Section.product, f('product.xlsx', 'NOVEMBER.xlsx'))
    ..set(Section.monthlyPayslip, f('monthly.xlsx', 'MONTHLY SALARY DETAILS.xlsx'))
    ..set(Section.ledger, f('ledger.xlsx', 'LEDGER DETAILS.xlsx'));
}

Future<void> loadFonts(WidgetTester tester, String flutterRoot) async {
  await tester.runAsync(() async {
    final dir = '$flutterRoot/bin/cache/artifacts/material_fonts';
    Future<ByteData> f(String p) async => ByteData.sublistView(File(p).readAsBytesSync());
    final roboto = FontLoader('Roboto')
      ..addFont(f('$dir/Roboto-Regular.ttf'))
      ..addFont(f('$dir/Roboto-Medium.ttf'))
      ..addFont(f('$dir/Roboto-Bold.ttf'));
    await roboto.load();
    final icons = FontLoader('MaterialIcons')..addFont(f('$dir/MaterialIcons-Regular.otf'));
    await icons.load();
  });
}

/// Royal Enterprises as the script sends it today: six folders, no files.
AppData emptyCompany() {
  final d = AppData();
  for (final s in Section.values) {
    d.set(s, LoadedFolder(const [], 2026, false));
  }
  return d;
}

Widget app(AppData d, Section? s, {Company company = Company.jj}) => MaterialApp(
      key: UniqueKey(),
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
          colorSchemeSeed: const Color(0xFF1A3C8C), useMaterial3: true, fontFamily: 'Roboto'),
      home: HomePage(
          key: UniqueKey(),
          initialData: {Company.jj: d, Company.royal: emptyCompany()},
          initialSection: s,
          initialCompany: company),
    );

Future<void> openFromMenu(WidgetTester tester, String folder) async {
  await tester.tap(find.byTooltip('Open navigation menu'));
  await tester.pumpAndSettle();
  await tester.tap(find.descendant(
      of: find.byType(NavigationDrawer), matching: find.text(folder)));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('menu has the six folder names and every section shows its data',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app(sampleData(), null));
    await tester.pumpAndSettle();
    expect(find.text('November 2026'), findsOneWidget);
    for (final s in Section.values) {
      expect(find.text(s.folder), findsOneWidget, reason: 'Home tile ${s.folder}');
    }
    expect(find.text('₹1,770'), findsWidgets); // sales tile and the compare card

    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    final menu = find.byType(NavigationDrawer);
    final labels = tester
        .widgetList<Text>(find.descendant(of: menu, matching: find.byType(Text)))
        .map((t) => t.data)
        .toList();
    expect(labels, [
      'JJ Global', 'JJ Enterprises', 'Royal Enterprises', 'Home', 'WEEKLY PAYSLIP', 'SALES', 'PURCHASE', 'PRODUCT',
      'MONTHLY PAYSLIP', 'LEDGER DETAILS', 'Settings',
    ]);
    await tester.tapAt(const Offset(385, 400)); // the dimmed area right of the menu
    await tester.pumpAndSettle();

    await openFromMenu(tester, 'WEEKLY PAYSLIP');
    expect(find.text('Week ending 28/11'), findsOneWidget);
    expect(find.text('JEELAN'), findsOneWidget);
    await tester.tap(find.text('JEELAN'));
    await tester.pumpAndSettle();
    expect(find.text('Balance advance'), findsOneWidget);
    await tester.tap(find.text('All weeks of this worker'));
    await tester.pumpAndSettle();
    expect(find.text('Week ending 21/11/2026'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await openFromMenu(tester, 'SALES');
    expect(find.text('VBC JEWELLERS'), findsOneWidget);
    await openFromMenu(tester, 'PURCHASE');
    expect(find.text('Check'), findsOneWidget);
    await openFromMenu(tester, 'PRODUCT');
    expect(find.text('Plus Box'), findsWidgets);
    await openFromMenu(tester, 'LEDGER DETAILS');
    expect(find.text('₹4,800'), findsOneWidget);

    // Monthly payslip only has December 2025: offer to jump there.
    await openFromMenu(tester, 'MONTHLY PAYSLIP');
    expect(find.textContaining('No MONTHLY PAYSLIP data for November 2026'), findsOneWidget);
    await tester.tap(find.text('Show December 2025, the latest'));
    await tester.pumpAndSettle();
    expect(find.text('December 2025'), findsOneWidget);
    expect(find.text('ZAHOOR'), findsOneWidget);

    // Royal Enterprises has no files yet; switching back keeps JJ's data.
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Royal Enterprises'));
    await tester.pumpAndSettle();
    expect(find.text('No Excel files for Royal Enterprises yet.'), findsOneWidget);
    expect(find.text('Royal Enterprises'), findsOneWidget); // under the title
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('JJ Enterprises'));
    await tester.pumpAndSettle();
    expect(find.text('November 2026'), findsOneWidget);
    expect(find.text(Section.sales.folder), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('each week and month is kept once, with a note', () {
    final d = realData();
    if (d == null) return;
    // "Sheet25" repeats the week of 18.07.2026.
    expect(d.weeks.where((w) => w.end == DateTime(2026, 7, 18)).single.sheetName, '18.07.2026');
    expect(d.weeks.map((w) => w.end).toSet().length, d.weeks.length);
    expect(d.salaryMonths.map((m) => m.month).toSet().length, d.salaryMonths.length);
    expect(d.ledgerMonths.map((m) => m.yearMonth).toSet().length, d.ledgerMonths.length);
    // March 2022 is in the workbook twice; the one paid in April is kept.
    expect(d.salaryFor(const YearMonth(2022, 3))!.title, 'MARCH SALARY ON 05.04.2022');
    expect(d.salaryFor(const YearMonth(2021, 12))!.title, 'DECEMBER SALARY ON 05.01.2022');
    for (final s in Section.values) {
      for (final n in d.notes[s]!) {
        // ignore: avoid_print
        print('${s.folder}: $n');
      }
    }
  });

  // Screenshots with the real files: SHOTS=<flutter root> REAL_DIR=<dir>.
  testWidgets('screenshots with real data', (tester) async {
    final d = realData();
    final shots = Platform.environment['SHOTS'];
    if (d == null) return;
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    if (shots != null) await loadFonts(tester, shots);
    Future<void> shot(String name) async {
      expect(tester.takeException(), isNull);
      if (shots != null) {
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/$name.png'));
      }
    }

    await tester.pumpWidget(app(d, null));
    await tester.pumpAndSettle();
    expect(find.text('December 2026'), findsOneWidget);
    await shot('home');
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    await shot('menu');

    for (final s in Section.values) {
      await tester.pumpWidget(app(d, s));
      await tester.pumpAndSettle();
      await shot(s.name);
    }
    // Weekly slip details.
    await tester.pumpWidget(app(d, Section.weeklyPayslip));
    await tester.pumpAndSettle();
    await tester.tap(find.text('MALIK').first);
    await tester.pumpAndSettle();
    await shot('weekly_slip');
    // November for the sales-type folders, December 2025 for the monthly payslip.
    await tester.pumpWidget(app(d, Section.sales));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Older month'));
    await tester.pumpAndSettle();
    await shot('sales_november');
    await tester.pumpWidget(app(d, Section.monthlyPayslip));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('the latest'));
    await tester.pumpAndSettle();
    await shot('monthly_december_2025');
    await tester.pumpWidget(app(d, Section.ledger));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('the latest'));
    await tester.pumpAndSettle();
    await shot('ledger_october');
    await tester.pumpWidget(app(d, null, company: Company.royal));
    await tester.pumpAndSettle();
    await shot('royal');
  });
}
