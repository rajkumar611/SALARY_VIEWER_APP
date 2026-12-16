import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'ledger.dart';
import 'format.dart';
import 'registers.dart';

class Settings {
  Settings(this.url, this.key);
  final String url;
  final String key;
  bool get isComplete => url.trim().isNotEmpty && key.trim().isNotEmpty;
}

/// All the monthly files of one folder (SALES, PURCHASE or PRODUCT).
class LoadedSection<T> {
  LoadedSection(this.months, this.problems, this.updated, this.fromCache);

  /// Oldest month first.
  final List<T> months;

  /// Files that could not be read, with the reason.
  final List<String> problems;

  /// Latest change to any file in the folder.
  final DateTime? updated;
  final bool fromCache;
}

class LoadedLedger {
  LoadedLedger(this.ledger, this.fileName, this.updated, this.fromCache);
  final Ledger ledger;
  final String fileName;
  final DateTime? updated;
  final bool fromCache;
}

/// Fetches the Excel files from the user's Google Apps Script link and keeps
/// the last good copy on the phone so the app works offline. Read-only.
class DataService {
  static const _kUrl = 'script_url';
  static const _kKey = 'secret_key';

  Future<Settings> loadSettings() async {
    final p = await SharedPreferences.getInstance();
    // The old weekly salary copy is no longer shown; free its space.
    for (final k in const ['cached_xlsx_b64', 'cached_name', 'cached_updated']) {
      if (p.containsKey(k)) await p.remove(k);
    }
    return Settings(p.getString(_kUrl) ?? '', p.getString(_kKey) ?? '');
  }

  Future<void> saveSettings(Settings s) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_kUrl, s.url.trim());
    await p.setString(_kKey, s.key.trim());
  }

  // ------------------------------------------- Sales, Purchase, Product

  static String _kSection(String section) => 'cached_section_$section';

  Future<LoadedSection<SalesMonth>?> loadCachedSales() => _cached('sales', parseSales);
  Future<LoadedSection<PurchaseMonth>?> loadCachedPurchase() =>
      _cached('purchase', parsePurchase);
  Future<LoadedSection<ProductMonth>?> loadCachedProduct() => _cached('product', parseProduct);

  Future<LoadedSection<SalesMonth>> fetchSales(Settings s) => _fetch(s, 'sales', parseSales);
  Future<LoadedSection<PurchaseMonth>> fetchPurchase(Settings s) =>
      _fetch(s, 'purchase', parsePurchase);
  Future<LoadedSection<ProductMonth>> fetchProduct(Settings s) =>
      _fetch(s, 'product', parseProduct);

  Future<LoadedSection<T>?> _cached<T>(String section, _Parser<T> parse) async {
    final p = await SharedPreferences.getInstance();
    final json = p.getString(_kSection(section));
    if (json == null) return null;
    try {
      return _parseSection(jsonDecode(json) as Map<String, dynamic>, parse, true);
    } catch (_) {
      return null;
    }
  }

  /// Asks the script for every file in one folder with `?section=sales` etc.
  Future<LoadedSection<T>> _fetch<T>(Settings s, String section, _Parser<T> parse) async {
    final body = await _get(s, null, section: section);
    if (body['section'] != section) {
      throw Exception('The Google script needs the JJ Global update. '
          'Paste the new script and deploy a new version.');
    }
    final loaded = _parseSection(body, parse, false);
    final p = await SharedPreferences.getInstance();
    await p.setString(_kSection(section), jsonEncode(body));
    return loaded;
  }

  LoadedSection<T> _parseSection<T>(
      Map<String, dynamic> body, _Parser<T> parse, bool fromCache) {
    final year = int.tryParse(body['year']?.toString().trim() ?? '');
    final months = <T>[];
    final problems = <String>[];
    DateTime? latest;
    for (final f in (body['files'] as List? ?? const [])) {
      final m = f as Map<String, dynamic>;
      final name = m['name']?.toString() ?? '';
      final updated = DateTime.tryParse(m['updated']?.toString() ?? '');
      if (updated != null && (latest == null || updated.isAfter(latest))) latest = updated;
      try {
        months.add(parse(base64Decode(m['data'] as String), fileName: name, folderYear: year));
      } catch (e) {
        problems.add('$name: ${e.toString().replaceFirst('Exception: ', '')}');
      }
    }
    YearMonth? ym(T x) => switch (x) {
          SalesMonth m => m.month,
          PurchaseMonth m => m.month,
          ProductMonth m => m.month,
          _ => null,
        };
    months.sort((a, b) {
      final x = ym(a), y = ym(b);
      if (x == null || y == null) return x == null ? (y == null ? 0 : -1) : 1;
      return x.compareTo(y);
    });
    return LoadedSection(months, problems, latest, fromCache);
  }

  // ------------------------------------------------------------ Ledger

  static const _kLedgerData = 'cached_ledger_xlsx_b64';
  static const _kLedgerName = 'cached_ledger_name';
  static const _kLedgerUpdated = 'cached_ledger_updated';

  Future<LoadedLedger?> loadCachedLedger() async {
    final p = await SharedPreferences.getInstance();
    final b64 = p.getString(_kLedgerData);
    if (b64 == null) return null;
    try {
      return LoadedLedger(
        parseLedger(base64Decode(b64)),
        p.getString(_kLedgerName) ?? '',
        DateTime.tryParse(p.getString(_kLedgerUpdated) ?? ''),
        true,
      );
    } catch (_) {
      return null;
    }
  }

  /// Asks the script for the ledger file with `?file=ledger`.
  Future<LoadedLedger> fetchLedger(Settings s) async {
    final body = await _get(s, 'ledger');
    if (body['file'] != 'ledger') {
      // An older script ignores ?file=ledger and sends the salary file.
      throw Exception('The Google script needs the update for the Ledger tab. '
          'Paste the new script and deploy a new version.');
    }
    final b64 = body['data'] as String;
    final ledger = parseLedger(base64Decode(b64));
    final p = await SharedPreferences.getInstance();
    await p.setString(_kLedgerData, b64);
    await p.setString(_kLedgerName, body['name']?.toString() ?? '');
    await p.setString(_kLedgerUpdated, body['updated']?.toString() ?? '');
    return LoadedLedger(
      ledger,
      body['name']?.toString() ?? '',
      DateTime.tryParse(body['updated']?.toString() ?? ''),
      false,
    );
  }

  Future<Map<String, dynamic>> _get(Settings s, String? file, {String? section}) async {
    final base = Uri.parse(s.url.trim());
    final uri = base.replace(queryParameters: {
      ...base.queryParameters,
      'key': s.key.trim(),
      'file': ?file,
      'section': ?section,
    });
    final res = await http.get(uri).timeout(const Duration(seconds: 60));
    if (res.statusCode != 200) {
      throw Exception('The Google link answered with error ${res.statusCode}. '
          'Check the link in Settings.');
    }
    final Map<String, dynamic> body;
    try {
      body = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {
      throw Exception('The Google link did not send any data. Make sure it '
          'is the Web app URL ending in /exec, deployed with access "Anyone".');
    }
    if (body['error'] != null) throw Exception(body['error'].toString());
    return body;
  }
}

typedef _Parser<T> = T Function(Uint8List bytes, {String fileName, int? folderYear});
