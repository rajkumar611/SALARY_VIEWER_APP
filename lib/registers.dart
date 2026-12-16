import 'dart:typed_data';

import 'format.dart';
import 'xlsx_reader.dart';

/// Monthly Excel files from the SALES, PURCHASE and PRODUCT folders.
/// Each file has one sheet: a title, a header row, one row per line and a
/// Total row at the bottom. Columns are found by their header text, so a
/// column moved or added later still reads correctly.

// ------------------------------------------------------------------ helpers

String _key(Object? v) =>
    asText(v).toUpperCase().replaceAll(RegExp(r'[^A-Z0-9%]'), '');

class _Table {
  _Table(this.rows, this.headerRow, this.cols);
  final List<List<Object?>> rows;
  final int headerRow;

  /// Normalised header text -> column index.
  final Map<String, int> cols;

  int col(List<String> names) {
    for (final n in names) {
      final c = cols[_key(n)];
      if (c != null) return c;
    }
    return -1;
  }

  /// Columns whose header starts with [prefix], e.g. every "CGST..." column.
  List<int> colsStarting(String prefix) =>
      [for (final e in cols.entries) if (e.key.startsWith(_key(prefix))) e.value];
}

Object? _at(List<Object?> r, int c) => c >= 0 && c < r.length ? r[c] : null;

/// Finds the header row: the first row that has every one of [must].
_Table? _findTable(List<List<Object?>> rows, List<String> must) {
  for (var r = 0; r < rows.length && r < 30; r++) {
    final cols = <String, int>{};
    for (var c = 0; c < rows[r].length; c++) {
      final k = _key(rows[r][c]);
      if (k.isNotEmpty) cols.putIfAbsent(k, () => c);
    }
    if (must.every((m) => cols.containsKey(_key(m)))) return _Table(rows, r, cols);
  }
  return null;
}

/// True for the "Total" row under the data.
bool _isTotalRow(List<Object?> r) {
  for (final v in r) {
    if (v is String && v.trim().toUpperCase() == 'TOTAL') return true;
  }
  return false;
}

/// The title row, e.g. "Sales Register Report From: 2026/11/01 To: 2026/11/30".
String _title(List<List<Object?>> rows, int before) {
  final parts = <String>[];
  for (var r = 0; r < before; r++) {
    final t = rows[r].map(asText).where((s) => s.isNotEmpty).join(' ');
    if (t.isNotEmpty) parts.add(t);
  }
  return parts.join(' · ');
}

/// A cell holding a date: an Excel serial number, "30-11-2026", "27/11/2026"
/// or "2026/11/01". Returns the date (or null) and the text to show.
(DateTime?, String) readDate(Object? v) {
  final n = v is num ? v : null;
  if (n != null && n > 20000 && n < 80000) {
    final d = DateTime(1899, 12, 30).add(Duration(days: n.floor()));
    return (d, fmtDate(d));
  }
  final raw = asText(v);
  var m = RegExp(r'^(\d{4})[./\-](\d{1,2})[./\-](\d{1,2})').firstMatch(raw);
  if (m != null) {
    final d = _valid(int.parse(m.group(1)!), int.parse(m.group(2)!), int.parse(m.group(3)!));
    if (d != null) return (d, fmtDate(d));
  }
  m = RegExp(r'^(\d{1,2})[./\-](\d{1,2})[./\-](\d{2,4})$').firstMatch(raw);
  if (m != null) {
    var y = int.parse(m.group(3)!);
    if (y < 100) y += 2000;
    final d = _valid(y, int.parse(m.group(2)!), int.parse(m.group(1)!));
    if (d != null) return (d, fmtDate(d));
  }
  return (null, raw);
}

DateTime? _valid(int y, int m, int d) {
  if (y < 2000 || y > 2100 || m < 1 || m > 12 || d < 1 || d > 31) return null;
  final dt = DateTime(y, m, d);
  return dt.month == m && dt.day == d ? dt : null;
}

/// Works out which month a file is for: from the file name ("NOVEMBER.xlsx"),
/// else the "From: 2026/11/01" in the title, else the most common row date.
YearMonth? _monthOf(String fileName, String title, List<DateTime?> dates, int? folderYear) {
  final from = RegExp(r'(\d{4})[/\-](\d{1,2})[/\-]\d{1,2}').firstMatch(title);
  final fromYm = from == null
      ? null
      : YearMonth(int.parse(from.group(1)!), int.parse(from.group(2)!));
  final counts = <YearMonth, int>{};
  for (final d in dates.whereType<DateTime>()) {
    final ym = YearMonth(d.year, d.month);
    counts[ym] = (counts[ym] ?? 0) + 1;
  }
  final common = counts.isEmpty
      ? null
      : counts.entries.reduce((a, b) => b.value > a.value ? b : a).key;
  final byName = monthFromName(fileName);
  if (byName != null) {
    final year = fromYm?.year ?? common?.year ?? folderYear ?? DateTime.now().year;
    return YearMonth(year, byName);
  }
  return fromYm ?? common;
}

XlsxSheet _firstSheet(Uint8List bytes) {
  final sheets = readXlsx(bytes);
  if (sheets.isEmpty) throw Exception('The file has no sheets.');
  return sheets.first;
}

// -------------------------------------------------------------------- Sales

/// The sales export glues the branch onto the company name:
/// "GRT JEWELLERS (INDIA) PVT LTDTAMBARAM" -> "GRT JEWELLERS (INDIA) PVT LTD, TAMBARAM".
String splitBranch(String name) => name
    .replaceAllMapped(
        RegExp(r'(\bLTD|\bLIMITED|\bSONS|\bJEWELLERS|\bPRINTERS|\))(?=[A-Z])'),
        (m) => '${m.group(1)}, ')
    .trim();

class SalesInvoice {
  SalesInvoice({
    required this.sno,
    required this.invoiceNo,
    required this.date,
    required this.dateText,
    required this.customerCode,
    required this.customer,
    required this.gstin,
    required this.boxes,
    required this.qty,
    required this.refNo,
    required this.subtotal,
    required this.cgst,
    required this.sgst,
    required this.igst,
    required this.tax,
    required this.total,
  });
  final String sno;
  final String invoiceNo;
  final DateTime? date;
  final String dateText;
  final String customerCode;
  final String customer;
  final String gstin;
  final String boxes;
  final num? qty;
  final String refNo;
  final num? subtotal;
  final num? cgst;
  final num? sgst;
  final num? igst;
  final num? tax;
  final num? total;
}

class SalesMonth {
  SalesMonth({
    required this.month,
    required this.fileName,
    required this.title,
    required this.invoices,
    required this.sheetSubtotal,
    required this.sheetTax,
    required this.sheetTotal,
  });
  final YearMonth? month;
  final String fileName;
  final String title;

  /// Newest first.
  final List<SalesInvoice> invoices;

  /// From the sheet's Total row, if present.
  final num? sheetSubtotal;
  final num? sheetTax;
  final num? sheetTotal;

  num get sumSubtotal => invoices.fold<num>(0, (a, e) => a + (e.subtotal ?? 0));
  num get sumTax => invoices.fold<num>(0, (a, e) => a + (e.tax ?? 0));
  num get sumTotal => invoices.fold<num>(0, (a, e) => a + (e.total ?? 0));
  num get sumQty => invoices.fold<num>(0, (a, e) => a + (e.qty ?? 0));

  num get total => sheetTotal ?? sumTotal;
  num get subtotal => sheetSubtotal ?? sumSubtotal;
  num get tax => sheetTax ?? sumTax;

  /// Excel Total row minus the sum of the rows (0 when they agree).
  num get totalGap => sheetTotal == null ? 0 : sheetTotal! - sumTotal;

  /// Customer code -> invoices and amount, biggest first.
  List<PartyTotal> get byCustomer =>
      _group(invoices, (i) => i.customerCode.isEmpty ? i.customer : i.customerCode,
          (i) => i.total ?? 0);
}

SalesMonth parseSales(Uint8List bytes, {String fileName = '', int? folderYear}) =>
    parseSalesSheet(_firstSheet(bytes), fileName: fileName, folderYear: folderYear);

SalesMonth parseSalesSheet(XlsxSheet sheet, {String fileName = '', int? folderYear}) {
  final t = _findTable(sheet.rows, ['Customer Name', 'Total']) ??
      (throw Exception('Could not find the header row (Customer Name ... Total).'));
  final rows = t.rows;
  final cNo = t.col(['SI NO', 'SL NO', 'S.NO', 'S NO']);
  final cInv = t.col(['INV Id', 'Invoice No', 'Inv No', 'INV ID']);
  final cDate = t.col(['Date', 'Inv Date']);
  final cCode = t.col(['Customer Code']);
  final cName = t.col(['Customer Name']);
  final cGst = t.col(['GSTIN']);
  final cBox = t.col(['NO.OF BOXS', 'NO.OF BOXES', 'Boxes']);
  final cQty = t.col(['Total Qty', 'Qty']);
  final cRef = t.col(['Ref No']);
  final cSub = t.col(['Subtotal', 'Sub Total']);
  final cTax = t.col(['Tax']);
  final cTotal = t.col(['Total']);
  final cgstCols = t.colsStarting('CGST');
  final sgstCols = t.colsStarting('SGST');
  final igstCols = t.colsStarting('IGST');
  num? sumOf(List<Object?> r, List<int> cs) {
    num? s;
    for (final c in cs) {
      final v = asNum(_at(r, c));
      if (v != null) s = (s ?? 0) + v;
    }
    return s;
  }

  final list = <SalesInvoice>[];
  num? sSub, sTax, sTotal;
  for (var r = t.headerRow + 1; r < rows.length; r++) {
    final row = rows[r];
    if (_isTotalRow(row)) {
      sSub = asNum(_at(row, cSub));
      sTax = asNum(_at(row, cTax));
      sTotal = asNum(_at(row, cTotal));
      break;
    }
    final name = asText(_at(row, cName));
    final total = asNum(_at(row, cTotal));
    if (name.isEmpty && total == null) continue;
    final (date, dateText) = readDate(_at(row, cDate));
    list.add(SalesInvoice(
      sno: asText(_at(row, cNo)),
      invoiceNo: asText(_at(row, cInv)),
      date: date,
      dateText: dateText,
      customerCode: asText(_at(row, cCode)).toUpperCase(),
      customer: splitBranch(name),
      gstin: asText(_at(row, cGst)).replaceAll(RegExp(r'\.$'), ''),
      boxes: asText(_at(row, cBox)) == '0' ? '' : asText(_at(row, cBox)),
      qty: asNum(_at(row, cQty)),
      refNo: asText(_at(row, cRef)).replaceAll(RegExp(r'\.$'), ''),
      subtotal: asNum(_at(row, cSub)),
      cgst: sumOf(row, cgstCols),
      sgst: sumOf(row, sgstCols),
      igst: sumOf(row, igstCols),
      tax: asNum(_at(row, cTax)),
      total: total,
    ));
  }
  _newestFirst(list, (i) => i.date);
  final title = _title(rows, t.headerRow);
  return SalesMonth(
    month: _monthOf(fileName, title, [for (final i in list) i.date], folderYear),
    fileName: fileName,
    title: title,
    invoices: list,
    sheetSubtotal: sSub,
    sheetTax: sTax,
    sheetTotal: sTotal,
  );
}

// ----------------------------------------------------------------- Purchase

class PurchaseBill {
  PurchaseBill({
    required this.sno,
    required this.supplier,
    required this.gstin,
    required this.invoiceNo,
    required this.date,
    required this.dateText,
    required this.hsn,
    required this.subtotal,
    required this.taxRate,
    required this.tax,
    required this.total,
  });
  final String sno;
  final String supplier;
  final String gstin;
  final String invoiceNo;
  final DateTime? date;
  final String dateText;
  final String hsn;
  final num? subtotal;

  /// 0.18 for 18%.
  final num? taxRate;
  final num? tax;
  final num? total;

  /// Sub total + tax minus total. Not 0 means the row doesn't add up.
  num get gap => (subtotal ?? 0) + (tax ?? 0) - (total ?? 0);
  bool get addsUp => subtotal == null || tax == null || total == null || gap.abs() <= 1.5;

  String get taxRateText {
    final r = taxRate;
    if (r == null) return '-';
    final pct = r <= 1 ? r * 100 : r;
    return '${fmtNum(num.parse(pct.toStringAsFixed(2)))}%';
  }
}

class PurchaseMonth {
  PurchaseMonth({
    required this.month,
    required this.fileName,
    required this.title,
    required this.bills,
    required this.sheetSubtotal,
    required this.sheetTax,
    required this.sheetTotal,
  });
  final YearMonth? month;
  final String fileName;
  final String title;

  /// Newest first.
  final List<PurchaseBill> bills;
  final num? sheetSubtotal;
  final num? sheetTax;
  final num? sheetTotal;

  num get sumSubtotal => bills.fold<num>(0, (a, e) => a + (e.subtotal ?? 0));
  num get sumTax => bills.fold<num>(0, (a, e) => a + (e.tax ?? 0));
  num get sumTotal => bills.fold<num>(0, (a, e) => a + (e.total ?? 0));

  num get total => sheetTotal ?? sumTotal;
  num get subtotal => sheetSubtotal ?? sumSubtotal;
  num get tax => sheetTax ?? sumTax;
  num get totalGap => sheetTotal == null ? 0 : sheetTotal! - sumTotal;

  List<PurchaseBill> get notAddingUp => bills.where((b) => !b.addsUp).toList();

  List<PartyTotal> get bySupplier => _group(bills, (b) => b.supplier, (b) => b.total ?? 0);
}

PurchaseMonth parsePurchase(Uint8List bytes, {String fileName = '', int? folderYear}) =>
    parsePurchaseSheet(_firstSheet(bytes), fileName: fileName, folderYear: folderYear);

PurchaseMonth parsePurchaseSheet(XlsxSheet sheet, {String fileName = '', int? folderYear}) {
  final t = _findTable(sheet.rows, ['Inv No', 'Total']) ??
      (throw Exception('Could not find the header row (Inv No ... Total).'));
  final rows = t.rows;
  final cNo = t.col(['S.NO', 'SI NO', 'SL NO', 'S NO']);
  final cName = t.col(['Supplier Name', 'Party Name', 'Customer Name', 'Name']);
  final cGst = t.col(['GSTIN']);
  final cInv = t.col(['Inv No', 'Invoice No']);
  final cDate = t.col(['Inv Date', 'Date']);
  final cHsn = t.col(['Hsn Code', 'HSN']);
  final cSub = t.col(['Sub Total', 'Subtotal']);
  final cRate = t.col(['Tax %', 'Tax Rate']);
  final cTax = t.col(['Tax']);
  final cTotal = t.col(['Total']);

  final list = <PurchaseBill>[];
  num? sSub, sTax, sTotal;
  for (var r = t.headerRow + 1; r < rows.length; r++) {
    final row = rows[r];
    if (_isTotalRow(row)) {
      sSub = asNum(_at(row, cSub));
      sTax = asNum(_at(row, cTax));
      sTotal = asNum(_at(row, cTotal));
      break;
    }
    final name = asText(_at(row, cName));
    final total = asNum(_at(row, cTotal));
    if (name.isEmpty && total == null) continue;
    final (date, dateText) = readDate(_at(row, cDate));
    list.add(PurchaseBill(
      sno: asText(_at(row, cNo)),
      supplier: name,
      gstin: asText(_at(row, cGst)),
      invoiceNo: asText(_at(row, cInv)),
      date: date,
      dateText: dateText,
      hsn: asText(_at(row, cHsn)),
      subtotal: asNum(_at(row, cSub)),
      taxRate: asNum(_at(row, cRate)),
      tax: asNum(_at(row, cTax)),
      total: total,
    ));
  }
  _newestFirst(list, (b) => b.date);
  final title = _title(rows, t.headerRow);
  return PurchaseMonth(
    month: _monthOf(fileName, title, [for (final b in list) b.date], folderYear),
    fileName: fileName,
    title: title,
    bills: list,
    sheetSubtotal: sSub,
    sheetTax: sTax,
    sheetTotal: sTotal,
  );
}

// ------------------------------------------------------------------ Product

class ProductLine {
  ProductLine({
    required this.id,
    required this.size,
    required this.name,
    required this.category,
    required this.qty,
    required this.price,
    required this.amount,
  });
  final String id;
  final String size;
  final String name;
  final String category;
  final num? qty;
  final num? price;
  final num? amount;
}

class ProductCategory {
  ProductCategory(this.name, this.lines);
  final String name;

  /// Biggest amount first.
  final List<ProductLine> lines;
  num get amount => lines.fold<num>(0, (a, e) => a + (e.amount ?? 0));
  num get qty => lines.fold<num>(0, (a, e) => a + (e.qty ?? 0));
}

class ProductMonth {
  ProductMonth({
    required this.month,
    required this.fileName,
    required this.title,
    required this.lines,
    required this.sheetTotal,
  });
  final YearMonth? month;
  final String fileName;
  final String title;

  /// In sheet order.
  final List<ProductLine> lines;
  final num? sheetTotal;

  num get sumAmount => lines.fold<num>(0, (a, e) => a + (e.amount ?? 0));
  num get sumQty => lines.fold<num>(0, (a, e) => a + (e.qty ?? 0));
  num get total => sheetTotal ?? sumAmount;
  num get totalGap => sheetTotal == null ? 0 : sheetTotal! - sumAmount;

  /// Categories, biggest amount first.
  List<ProductCategory> get categories {
    final map = <String, List<ProductLine>>{};
    for (final l in lines) {
      final k = l.category.isEmpty ? 'OTHER' : l.category.toUpperCase();
      map.putIfAbsent(k, () => []).add(l);
    }
    final out = [
      for (final e in map.entries)
        ProductCategory(e.key, e.value..sort((a, b) => (b.amount ?? 0).compareTo(a.amount ?? 0)))
    ];
    out.sort((a, b) => b.amount.compareTo(a.amount));
    return out;
  }

  /// Top lines by amount.
  List<ProductLine> top(int n) {
    final s = [...lines]..sort((a, b) => (b.amount ?? 0).compareTo(a.amount ?? 0));
    return s.take(n).toList();
  }
}

ProductMonth parseProduct(Uint8List bytes, {String fileName = '', int? folderYear}) =>
    parseProductSheet(_firstSheet(bytes), fileName: fileName, folderYear: folderYear);

ProductMonth parseProductSheet(XlsxSheet sheet, {String fileName = '', int? folderYear}) {
  final t = _findTable(sheet.rows, ['Product Name']) ??
      (throw Exception('Could not find the header row (Product Name ...).'));
  final rows = t.rows;
  final cId = t.col(['Id', 'S.NO', 'SI NO']);
  final cSize = t.col(['Item Size', 'Size']);
  final cName = t.col(['Product Name']);
  final cCat = t.col(['Category']);
  final cQty = t.col(['QTY', 'Quantity']);
  final cPrice = t.col(['Item Price', 'Price', 'Rate']);
  final cAmt = t.col(['Sub Total', 'Subtotal', 'Amount', 'Total']);

  final list = <ProductLine>[];
  num? sTotal;
  for (var r = t.headerRow + 1; r < rows.length; r++) {
    final row = rows[r];
    if (_isTotalRow(row)) {
      sTotal = asNum(_at(row, cAmt));
      break;
    }
    final name = asText(_at(row, cName));
    final amt = asNum(_at(row, cAmt));
    if (name.isEmpty && amt == null) continue;
    list.add(ProductLine(
      id: asText(_at(row, cId)),
      size: asText(_at(row, cSize)),
      name: name,
      category: asText(_at(row, cCat)),
      qty: asNum(_at(row, cQty)),
      price: asNum(_at(row, cPrice)),
      amount: amt,
    ));
  }
  final title = _title(rows, t.headerRow);
  return ProductMonth(
    month: _monthOf(fileName, title, const [], folderYear),
    fileName: fileName,
    title: title,
    lines: list,
    sheetTotal: sTotal,
  );
}

// ------------------------------------------------------------------- shared

class PartyTotal {
  PartyTotal(this.name, this.count, this.amount);
  final String name;
  final int count;
  final num amount;
}

List<PartyTotal> _group<T>(List<T> xs, String Function(T) key, num Function(T) amount) {
  final count = <String, int>{};
  final sum = <String, num>{};
  for (final x in xs) {
    final k = key(x);
    count[k] = (count[k] ?? 0) + 1;
    sum[k] = (sum[k] ?? 0) + amount(x);
  }
  final out = [for (final k in sum.keys) PartyTotal(k, count[k]!, sum[k]!)];
  out.sort((a, b) => b.amount.compareTo(a.amount));
  return out;
}

/// Stable sort, newest date first; rows without a date keep their place at the end.
void _newestFirst<T>(List<T> xs, DateTime? Function(T) date) {
  final indexed = [for (var i = 0; i < xs.length; i++) (i, xs[i])];
  indexed.sort((a, b) {
    final da = date(a.$2), db = date(b.$2);
    if (da == null && db == null) return a.$1 - b.$1;
    if (da == null) return 1;
    if (db == null) return -1;
    final c = db.compareTo(da);
    return c != 0 ? c : a.$1 - b.$1;
  });
  xs
    ..clear()
    ..addAll(indexed.map((e) => e.$2));
}
