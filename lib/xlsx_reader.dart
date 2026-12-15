import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

/// A minimal, read-only .xlsx reader. It returns the cached cell values
/// (numbers or text) of every sheet, in workbook order. It never writes.
class XlsxSheet {
  XlsxSheet(this.name, this.rows);
  final String name;

  /// rows[r][c], 0-based. Missing cells are null. Values are num or String.
  final List<List<Object?>> rows;
}

/// [only], if given, picks which sheets to read by name (others are skipped).
List<XlsxSheet> readXlsx(Uint8List bytes, {bool Function(String name)? only}) {
  final archive = ZipDecoder().decodeBytes(bytes);

  String? readText(String path) {
    final f = archive.findFile(path);
    if (f == null) return null;
    return utf8.decode(f.content as List<int>);
  }

  // Shared strings.
  final shared = <String>[];
  final ssXml = readText('xl/sharedStrings.xml');
  if (ssXml != null) {
    final doc = XmlDocument.parse(ssXml);
    for (final si in doc.findAllElements('si')) {
      // Plain <t> or rich text runs <r><t>; skip phonetic runs <rPh>.
      final buf = StringBuffer();
      for (final t in si.findAllElements('t')) {
        if (t.parentElement?.name.local == 'rPh') continue;
        buf.write(t.innerText);
      }
      shared.add(buf.toString());
    }
  }

  // Sheet names -> relationship ids -> file paths.
  final wb = XmlDocument.parse(readText('xl/workbook.xml')!);
  final rels = XmlDocument.parse(readText('xl/_rels/workbook.xml.rels')!);
  final relTarget = <String, String>{};
  for (final r in rels.findAllElements('Relationship')) {
    var target = r.getAttribute('Target')!;
    if (target.startsWith('/')) {
      target = target.substring(1);
    } else {
      target = 'xl/$target';
    }
    relTarget[r.getAttribute('Id')!] = target;
  }

  final result = <XlsxSheet>[];
  for (final s in wb.findAllElements('sheet')) {
    final name = s.getAttribute('name') ?? '';
    if (only != null && !only(name)) continue;
    final rid = s.attributes
        .firstWhere((a) => a.name.local == 'id' && a.name.prefix == 'r')
        .value;
    final path = relTarget[rid];
    final xml = path == null ? null : readText(path);
    if (xml == null) continue;
    result.add(XlsxSheet(name, _readSheet(xml, shared)));
  }
  return result;
}

List<List<Object?>> _readSheet(String xml, List<String> shared) {
  final doc = XmlDocument.parse(xml);
  final rows = <List<Object?>>[];
  for (final row in doc.findAllElements('row')) {
    final rIndex = int.parse(row.getAttribute('r')!) - 1;
    while (rows.length <= rIndex) {
      rows.add(<Object?>[]);
    }
    final cells = rows[rIndex];
    for (final c in row.findElements('c')) {
      final ref = c.getAttribute('r')!;
      final col = _colIndex(ref);
      final type = c.getAttribute('t');
      Object? value;
      if (type == 'inlineStr') {
        value = c.findAllElements('t').map((t) => t.innerText).join();
      } else {
        final v = c.getElement('v')?.innerText;
        if (v == null) continue;
        switch (type) {
          case 's':
            value = shared[int.parse(v)];
            break;
          case 'str':
          case 'e':
            value = v;
            break;
          case 'b':
            value = v == '1' ? 'TRUE' : 'FALSE';
            break;
          default:
            final n = num.tryParse(v);
            value = n == null ? v : (n == n.roundToDouble() && !v.contains('E') ? n.toInt() : n);
        }
      }
      while (cells.length <= col) {
        cells.add(null);
      }
      cells[col] = value;
    }
  }
  return rows;
}

int _colIndex(String ref) {
  var n = 0;
  for (final ch in ref.codeUnits) {
    if (ch < 65 || ch > 90) break;
    n = n * 26 + (ch - 64);
  }
  return n - 1;
}
