import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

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
    final base = Uri.parse(s.url.trim());
    final uri = base.replace(queryParameters: {
      ...base.queryParameters,
      'key': s.key.trim(),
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
    final b64 = body['data'] as String;
    final Uint8List bytes = base64Decode(b64);
    final report = parseReport(bytes);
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
}
