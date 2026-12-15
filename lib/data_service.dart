import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'ledger.dart';
import 'report.dart';

class Settings {
  Settings(this.url, this.key);
  final String url;
  final String key;
  bool get isComplete => url.trim().isNotEmpty && key.trim().isNotEmpty;
}

class LoadedReport {
  LoadedReport(this.report, this.fileName, this.updated, this.fromCache);
  final Report report;
  final String fileName;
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

/// Fetches the Excel file from the user's Google Apps Script link and keeps
/// the last good copy on the phone so the app works offline. Read-only.
class DataService {
  static const _kUrl = 'script_url';
  static const _kKey = 'secret_key';
  static const _kData = 'cached_xlsx_b64';
  static const _kName = 'cached_name';
  static const _kUpdated = 'cached_updated';

  Future<Settings> loadSettings() async {
    final p = await SharedPreferences.getInstance();
    return Settings(p.getString(_kUrl) ?? '', p.getString(_kKey) ?? '');
  }

  Future<void> saveSettings(Settings s) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_kUrl, s.url.trim());
    await p.setString(_kKey, s.key.trim());
  }

  Future<LoadedReport?> loadCached() async {
    final p = await SharedPreferences.getInstance();
    final b64 = p.getString(_kData);
    if (b64 == null) return null;
    try {
      return LoadedReport(
        parseReport(base64Decode(b64)),
        p.getString(_kName) ?? '',
        DateTime.tryParse(p.getString(_kUpdated) ?? ''),
        true,
      );
    } catch (_) {
      return null;
    }
  }

  Future<LoadedReport> fetch(Settings s) async {
    final body = await _get(s, null);
    final b64 = body['data'] as String;
    final report = parseReport(base64Decode(b64));
    final p = await SharedPreferences.getInstance();
    await p.setString(_kData, b64);
    await p.setString(_kName, body['name']?.toString() ?? '');
    await p.setString(_kUpdated, body['updated']?.toString() ?? '');
    return LoadedReport(
      report,
      body['name']?.toString() ?? '',
      DateTime.tryParse(body['updated']?.toString() ?? ''),
      false,
    );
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

  Future<Map<String, dynamic>> _get(Settings s, String? file) async {
    final base = Uri.parse(s.url.trim());
    final uri = base.replace(queryParameters: {
      ...base.queryParameters,
      'key': s.key.trim(),
      'file': ?file,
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
      throw Exception('The Google link did not send report data. Make sure it '
          'is the Web app URL ending in /exec, deployed with access "Anyone".');
    }
    if (body['error'] != null) throw Exception(body['error'].toString());
    return body;
  }
}
