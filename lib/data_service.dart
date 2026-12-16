import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class Settings {
  Settings(this.url, this.key);
  final String url;
  final String key;
  bool get isComplete => url.trim().isNotEmpty && key.trim().isNotEmpty;
}

/// One Excel file from a Drive folder.
class FolderFile {
  FolderFile(this.name, this.updated, this.bytes);
  final String name;
  final DateTime? updated;
  final Uint8List bytes;
}

/// Every Excel file in one sub folder (SALES, WEEKLY PAYSLIP, ...).
class LoadedFolder {
  LoadedFolder(this.files, this.year, this.fromCache);
  final List<FolderFile> files;

  /// The year from the parent folder name ("2026"), if any.
  final int? year;
  final bool fromCache;

  DateTime? get updated {
    DateTime? latest;
    for (final f in files) {
      final u = f.updated;
      if (u != null && (latest == null || u.isAfter(latest))) latest = u;
    }
    return latest;
  }
}

/// Fetches the Excel files from the user's Google Apps Script link and keeps
/// the last good copy on the phone so the app works offline. Read-only.
class DataService {
  static const _kUrl = 'script_url';
  static const _kKey = 'secret_key';

  /// Copies kept by older versions of the app; removed to free space.
  static const _oldKeys = [
    'cached_xlsx_b64', 'cached_name', 'cached_updated',
    'cached_ledger_xlsx_b64', 'cached_ledger_name', 'cached_ledger_updated',
    'cached_section_sales', 'cached_section_purchase', 'cached_section_product',
  ];

  Future<Settings> loadSettings() async {
    final p = await SharedPreferences.getInstance();
    for (final k in [..._oldKeys, ...p.getKeys().where((k) => k.startsWith('cached_folder_'))]) {
      if (p.containsKey(k)) await p.remove(k);
    }
    return Settings(p.getString(_kUrl) ?? '', p.getString(_kKey) ?? '');
  }

  Future<void> saveSettings(Settings s) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_kUrl, s.url.trim());
    await p.setString(_kKey, s.key.trim());
  }

  static String _kFolder(String company, String folder) => 'cached_$company/$folder';
  static const _kCompany = 'company';

  /// The company picked last time, by its Drive folder name.
  Future<String?> loadCompany() async =>
      (await SharedPreferences.getInstance()).getString(_kCompany);

  Future<void> saveCompany(String company) async =>
      (await SharedPreferences.getInstance()).setString(_kCompany, company);

  Future<LoadedFolder?> loadCachedFolder(String company, String folder) async {
    final p = await SharedPreferences.getInstance();
    final json = p.getString(_kFolder(company, folder));
    if (json == null) return null;
    try {
      return _parse(jsonDecode(json) as Map<String, dynamic>, true);
    } catch (_) {
      return null;
    }
  }

  /// Asks the script for every Excel file in one company's folder:
  /// `?company=JJ ENTERPRISES&folder=SALES`. A folder that isn't in Drive yet
  /// comes back with no files.
  Future<LoadedFolder> fetchFolder(Settings s, String company, String folder) async {
    final body = await _get(s, {'company': company, 'folder': folder});
    if (body['folder'] != folder || body['company'] != company) {
      throw Exception('The Google script needs the JJ Global update. '
          'Paste the new script and deploy a new version.');
    }
    final loaded = _parse(body, false);
    final p = await SharedPreferences.getInstance();
    try {
      await p.setString(_kFolder(company, folder), jsonEncode(body));
    } catch (_) {
      // Phone storage full (web browsers allow ~5 MB): still show the data.
    }
    return loaded;
  }

  LoadedFolder _parse(Map<String, dynamic> body, bool fromCache) {
    final files = <FolderFile>[
      for (final f in (body['files'] as List? ?? const []))
        FolderFile(
          (f as Map<String, dynamic>)['name']?.toString() ?? '',
          DateTime.tryParse(f['updated']?.toString() ?? ''),
          base64Decode(f['data'] as String),
        ),
    ];
    final year = RegExp(r'\b(20\d\d)\b').firstMatch(body['year']?.toString() ?? '');
    return LoadedFolder(files, year == null ? null : int.parse(year.group(1)!), fromCache);
  }

  Future<Map<String, dynamic>> _get(Settings s, Map<String, String> params) async {
    final base = Uri.parse(s.url.trim());
    final uri = base.replace(queryParameters: {
      ...base.queryParameters,
      'key': s.key.trim(),
      ...params,
    });
    final res = await http.get(uri).timeout(const Duration(seconds: 90));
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
