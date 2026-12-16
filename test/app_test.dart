import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salary_viewer/data_service.dart';
import 'package:salary_viewer/ledger.dart';
import 'package:salary_viewer/main.dart';
import 'package:salary_viewer/registers.dart';
import 'package:salary_viewer/xlsx_reader.dart';

/// Small made-up data so the screens can be checked without the real files.
AppData sampleData() {
  final sales = parseSalesSheet(
    XlsxSheet('Sheet1', [
      ['Sales Register Report From: 2026/11/01 To: 2026/11/30'],
      ['SI NO', 'INV Id', 'Date', 'Customer Code', 'Customer Name', 'Total Qty', 'Subtotal',
        'Tax', 'Total'],
      [1, 'JJ0002', '30-11-2026', 'GRT', 'GRT JEWELLERS (INDIA) PVT LTD A VERY LONG BRANCH NAME',
        46, 1000, 180, 1180],
      [2, 'JJ0001', '02-11-2026', 'VBC', 'VBC JEWELLERS', 1, 500, 90, 590],
    ]),
    fileName: 'NOVEMBER.xlsx',
  );
  final purchase = parsePurchaseSheet(
    XlsxSheet('export', [
      ['S.NO', 'Customer Name', 'Inv No', 'Inv Date', 'Sub Total', 'Tax %', 'Tax', 'Total'],
      [1, 'A.N.GLASS', 656, 46353, 46400, 0.18, 8352, 54752],
      [2, 'MSK PLYWOODS', 1600, '07/11/20526', 411950, 0.18, 74151, 48610],
    ]),
    fileName: 'NOVEMBER.xlsx',
    folderYear: 2026,
  );
  final product = parseProductSheet(
    XlsxSheet('Sheet1', [
      ['Id', 'Item Size', 'Product Name', 'Category', 'QTY', 'Item Price', 'Sub Total'],
      [1, '9X10', 'RING BOX', 'PLUS BOX', 10, 100, 1000],
      [1, null, 'BOARD', 'ANGEL ADS', 2, 300, 600],
    ]),
    fileName: 'NOVEMBER.xlsx',
  );
  final ledger = parseLedgerSheet(XlsxSheet('LEDGER DETAILS', [
    ['S.NO', 'DATE', 'DAY', 'DESCRIPTION', 'DEBIT', 'CREDIT', 'REMARK'],
    ['NOVEMBER'],
    [1, '2/11/2026', 'MONDAY', 'JJ OFFICE', null, 5000, 'DILSHAD'],
    [2, '3/11/2026', 'TUESDAY', 'TEA', 200, null, 'SALMA'],
  ]));
  return AppData()
    ..sales = LoadedSection([sales], const [], DateTime(2026, 12, 16), false)
    ..purchase = LoadedSection([purchase], const [], DateTime(2026, 12, 16), false)
    ..product = LoadedSection([product], const [], DateTime(2026, 12, 16), false)
    ..ledger = LoadedLedger(ledger, 'ledger.xlsx', DateTime(2026, 12, 16), false);
}

/// The real files, when SALES_XLSX, PURCHASE_XLSX, PRODUCT_XLSX and LEDGER_XLSX are set.
AppData? realData() {
  final e = Platform.environment;
  final s = e['SALES_XLSX'], pu = e['PURCHASE_XLSX'], pr = e['PRODUCT_XLSX'], l = e['LEDGER_XLSX'];
  if (s == null || pu == null || pr == null || l == null) return null;
  final when = DateTime(2026, 12, 16, 12, 30);
  return AppData()
    ..sales = LoadedSection(
        [parseSales(File(s).readAsBytesSync(), fileName: 'NOVEMBER.xlsx')], const [], when, false)
    ..purchase = LoadedSection(
        [parsePurchase(File(pu).readAsBytesSync(), fileName: 'NOVEMBER.xlsx', folderYear: 2026)],
        const [], when, false)
    ..product = LoadedSection(
        [parseProduct(File(pr).readAsBytesSync(), fileName: 'NOVEMBER.xlsx')], const [], when, false)
    ..ledger = LoadedLedger(parseLedger(File(l).readAsBytesSync()), 'ledger', when, false);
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

Widget app(AppData d, int tab) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
          colorSchemeSeed: const Color(0xFF1A3C8C), useMaterial3: true, fontFamily: 'Roboto'),
      home: HomePage(key: UniqueKey(), initialData: d, initialTab: tab),
    );

void main() {
  testWidgets('every tab shows its data for the month without errors', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final d = sampleData();
    await tester.pumpWidget(app(d, 0));
    await tester.pumpAndSettle();
    expect(find.text('November 2026'), findsOneWidget);
    expect(find.text('₹1,770'), findsWidgets); // sales total on Home
    expect(find.text('1 bill to check'), findsOneWidget);

    await tester.tap(find.text('Sales').last);
    await tester.pumpAndSettle();
    expect(find.text('VBC JEWELLERS'), findsOneWidget);
    await tester.tap(find.text('Customers'));
    await tester.pumpAndSettle();
    expect(find.text('GRT'), findsOneWidget);

    await tester.tap(find.text('Purchase').last);
    await tester.pumpAndSettle();
    expect(find.text('Check'), findsOneWidget);
    expect(find.text('Date to check: 07/11/20526'), findsOneWidget);
    await tester.tap(find.text('MSK PLYWOODS'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Check this row in Excel'), findsOneWidget);
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Product').last);
    await tester.pumpAndSettle();
    expect(find.text('Plus Box'), findsWidgets);

    await tester.tap(find.text('Expense').last);
    await tester.pumpAndSettle();
    expect(find.text('Locker balance'), findsOneWidget);
    expect(find.text('₹4,800'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a month with no file says so', (tester) async {
    final d = sampleData();
    d.ledger = LoadedLedger(
        parseLedgerSheet(XlsxSheet('LEDGER DETAILS', [
          ['S.NO', 'DATE', 'DAY', 'DESCRIPTION', 'DEBIT', 'CREDIT', 'REMARK'],
          ['DECEMBER'],
          [1, '1/12/2026', 'TUESDAY', 'JJ OFFICE', null, 5000, 'DILSHAD'],
        ])),
        'ledger',
        null,
        false);
    await tester.pumpWidget(app(d, 1));
    await tester.pumpAndSettle();
    expect(find.text('November 2026'), findsOneWidget);
    await tester.tap(find.byTooltip('Newer month'));
    await tester.pumpAndSettle();
    expect(find.text('December 2026'), findsOneWidget);
    expect(find.textContaining('No SALES file for December 2026'), findsOneWidget);
  });

  // Screenshots with the real files: SHOTS=<flutter root> plus the four file paths.
  testWidgets('screenshots with real data', (tester) async {
    final d = realData();
    final shots = Platform.environment['SHOTS'];
    if (d == null) return;
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    if (shots != null) await loadFonts(tester, shots);
    const names = ['home', 'sales', 'purchase', 'product', 'expense'];
    for (var t = 0; t < 5; t++) {
      await tester.pumpWidget(app(d, t));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('November 2026'), findsOneWidget);
      if (shots != null) {
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/${names[t]}.png'));
      }
    }
    // Extra views: sales by customer, products in a category, a purchase bill to check.
    await tester.pumpWidget(app(d, 1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Customers'));
    await tester.pumpAndSettle();
    if (shots != null) {
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/sales_customers.png'));
    }
    await tester.pumpWidget(app(d, 3));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ExpansionTile).first);
    await tester.pumpAndSettle();
    if (shots != null) {
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/product_open.png'));
    }
    await tester.pumpWidget(app(d, 2));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('where sub total'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('MSK PLYWOODS AGENCY'), 300,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('MSK PLYWOODS AGENCY').first);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    if (shots != null) {
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/purchase_check.png'));
    }
  });
}
