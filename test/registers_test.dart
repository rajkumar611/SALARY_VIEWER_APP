import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:salary_viewer/format.dart';
import 'package:salary_viewer/registers.dart';
import 'package:salary_viewer/xlsx_reader.dart';

void main() {
  test('reads dates in every style the files use', () {
    expect(readDate(46356).$2, '30/11/2026'); // Excel serial
    expect(readDate('30-11-2026').$2, '30/11/2026');
    expect(readDate('07/11/2026').$2, '07/11/2026');
    expect(readDate('2026/11/01').$2, '01/11/2026');
    final (bad, text) = readDate('07/11/20526');
    expect(bad, null);
    expect(text, '07/11/20526');
  });

  test('splits the branch off customer names', () {
    expect(splitBranch('GRT JEWELLERS (INDIA) PVT LTDTAMBARAM'),
        'GRT JEWELLERS (INDIA) PVT LTD, TAMBARAM');
    expect(splitBranch('G.R.THANGAMALIGAI & SONSCOATS ROAD'), 'G.R.THANGAMALIGAI & SONS, COATS ROAD');
    expect(splitBranch('G.R.THANGA MALIGAI (FIRM)USMAN ROAD'), 'G.R.THANGA MALIGAI (FIRM), USMAN ROAD');
    expect(splitBranch('VBC JEWELLERSCHENNAI'), 'VBC JEWELLERS, CHENNAI');
    expect(splitBranch('GRT JEWELLERS (INDIA) PVT LTD'), 'GRT JEWELLERS (INDIA) PVT LTD');
  });

  test('month from file name', () {
    expect(monthFromName('NOVEMBER.xlsx'), 11);
    expect(monthFromName('Dec.xlsx'), 12);
    expect(monthFromName('SALES'), null);
  });

  test('parses a sales register', () {
    final s = parseSalesSheet(
      XlsxSheet('Sheet1', [
        ['JJ Enterprises'],
        ['Sales Register Report From: 2026/11/01 To: 2026/11/30'],
        ['SI NO', 'INV Id', 'Date', 'Customer Code', 'Customer Name', 'GSTIN', 'NO.OF BOXS',
          'Total Qty', 'Ref No', 'Subtotal', 'CGST2.5%', 'SGST2.5%', 'CGST9%', 'SGST9%',
          'IGST 18%', 'Tax', 'Total'],
        [1, '2026-27/JJ0002', '30-11-2026', 'GRT', 'GRT JEWELLERS  ', '33AAA', '1 BOX',
          46, 7300275588, 1000, null, null, 90, 90, null, 180, 1180],
        [2, '2026-27/JJ0001', '02-11-2026', 'VBC', 'VBC JEWELLERS', '29BBB', 0, 1,
          '7300274471.', 500, null, null, null, null, 90, 90, 590],
        [null, null, null, null, null, null, null, null, 'Total', 1500, 0, 0, 90, 90, 90, 270,
          1770],
      ]),
      fileName: 'NOVEMBER.xlsx',
    );
    expect(s.month, const YearMonth(2026, 11));
    expect(s.invoices.length, 2);
    expect(s.invoices.first.customer, 'GRT JEWELLERS');
    expect(s.invoices.first.cgst, 90);
    expect(s.invoices.last.refNo, '7300274471');
    expect(s.invoices.last.boxes, '');
    expect(s.invoices.last.igst, 90);
    expect(s.total, 1770);
    expect(s.totalGap, 0);
    expect(s.byCustomer.first.name, 'GRT');
  });

  test('parses purchases and flags rows that do not add up', () {
    final p = parsePurchaseSheet(
      XlsxSheet('export', [
        ['NOVEMBER 2026 PURCHASE DETAILS'],
        ['S.NO', 'Customer Name', 'GSTIN', 'Inv No', 'Inv Date', 'Hsn Code', 'Sub Total',
          'Tax %', 'Tax', 'Total'],
        [1, 'A.N.GLASS', '33C', 656, 46353, 4411, 46400, 0.18, 8352, 54752],
        [2, 'MSK PLYWOODS', '33A', 1600, 46344, 4411, 411950, 0.18, 74151, 48610],
        ['TOTAL', null, null, null, null, null, 458350, null, 82503, 103362],
      ]),
      fileName: 'NOVEMBER.xlsx',
      folderYear: 2026,
    );
    expect(p.month, const YearMonth(2026, 11));
    expect(p.bills.length, 2);
    expect(p.bills.first.dateText, '27/11/2026');
    expect(p.notAddingUp.single.supplier, 'MSK PLYWOODS');
    expect(p.bills.first.taxRateText, '18%');
    expect(p.total, 103362);
  });

  test('parses the product report into categories', () {
    final p = parseProductSheet(
      XlsxSheet('Sheet1', [
        ['JJ Enterprises'],
        ['Product Report From: 2026/11/01 To: 2026/11/30'],
        ['Id', 'Item Size', 'Product Name', 'Category', 'QTY', 'Item Price', 'Sub Total'],
        [1, '9X10', 'RING BOX', 'PLUS BOX', 10, 100, 1000],
        [2, '9X10', 'CHAIN BOX', 'PLUS BOX', 5, 100, 500],
        [1, null, 'BOARD', 'ANGEL ADS', 2, 300, 600],
        [null, null, null, null, null, 'Total', 2100],
      ]),
      fileName: 'NOVEMBER.xlsx',
    );
    expect(p.month, const YearMonth(2026, 11));
    expect(p.lines.length, 3);
    expect(p.categories.first.name, 'PLUS BOX');
    expect(p.categories.first.amount, 1500);
    expect(p.total, 2100);
    expect(p.totalGap, 0);
  });

  // Real files, when given: SALES_XLSX=... PURCHASE_XLSX=... PRODUCT_XLSX=...
  test('real November files', () {
    final s = Platform.environment['SALES_XLSX'];
    final pu = Platform.environment['PURCHASE_XLSX'];
    final pr = Platform.environment['PRODUCT_XLSX'];
    if (s == null || pu == null || pr == null) return;
    final sales = parseSales(File(s).readAsBytesSync(), fileName: 'NOVEMBER.xlsx');
    expect(sales.month, const YearMonth(2026, 11));
    expect(sales.invoices.length, 100);
    expect(sales.totalGap.abs() < 1, true);
    final purchase = parsePurchase(File(pu).readAsBytesSync(), fileName: 'NOVEMBER.xlsx');
    expect(purchase.bills.length, 59);
    expect(purchase.totalGap.abs() < 1, true);
    final product = parseProduct(File(pr).readAsBytesSync(), fileName: 'NOVEMBER.xlsx');
    expect(product.lines.length, 126);
    expect(product.totalGap.abs() < 1, true);
    // ignore: avoid_print
    print('sales ${sales.total} purchase ${purchase.total} (${purchase.notAddingUp.length} to '
        'check) product ${product.total} in ${product.categories.length} categories');
  });
}
