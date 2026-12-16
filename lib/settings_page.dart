import 'package:flutter/material.dart';

import 'data_service.dart';
import 'jj_data.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.service});
  final DataService service;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _url = TextEditingController();
  final _key = TextEditingController();
  bool _hide = true;
  bool _testing = false;
  String? _msg;
  bool _ok = false;

  @override
  void initState() {
    super.initState();
    widget.service.loadSettings().then((s) {
      _url.text = s.url;
      _key.text = s.key;
    });
  }

  Future<void> _saveAndTest() async {
    final s = Settings(_url.text, _key.text);
    if (!s.isComplete) {
      setState(() {
        _ok = false;
        _msg = 'Please fill in both the link and the key.';
      });
      return;
    }
    setState(() {
      _testing = true;
      _msg = null;
    });
    try {
      final d = await widget.service.fetchFolder(s, Company.jj.folder, 'SALES');
      await widget.service.saveSettings(s);
      if (!mounted) return;
      setState(() {
        _ok = true;
        _msg = 'Connected: ${d.files.length} Excel '
            '${d.files.length == 1 ? 'file' : 'files'} found in ${Company.jj.label} > SALES.';
      });
      await Future<void>.delayed(const Duration(milliseconds: 900));
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _ok = false;
        _msg = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
              'Paste the Google Apps Script web app link (it ends in /exec) and '
              'the secret key you put in the script. The app only reads the '
              'Excel files in your MOBILE APP - J.J GLOBAL folder; it can never change them.'),
          const SizedBox(height: 16),
          TextField(
            controller: _url,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              labelText: 'Web app link',
              hintText: 'https://script.google.com/macros/s/.../exec',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _key,
            obscureText: _hide,
            decoration: InputDecoration(
              labelText: 'Secret key',
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                icon: Icon(_hide ? Icons.visibility : Icons.visibility_off),
                onPressed: () => setState(() => _hide = !_hide),
              ),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _testing ? null : _saveAndTest,
            icon: _testing
                ? const SizedBox(
                    width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.check),
            label: const Text('Save and connect'),
          ),
          if (_msg != null) ...[
            const SizedBox(height: 12),
            Text(_msg!, style: TextStyle(color: _ok ? cs.primary : cs.error)),
          ],
        ],
      ),
    );
  }
}
