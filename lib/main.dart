import 'package:flutter/material.dart';

import 'data_service.dart';
import 'ledger_screen.dart';
import 'screens.dart';

void main() => runApp(const SalaryApp());

class SalaryApp extends StatelessWidget {
  const SalaryApp({super.key});

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF00796B);
    return MaterialApp(
      title: 'JJ Accounts',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: seed, useMaterial3: true),
      darkTheme: ThemeData(
          colorSchemeSeed: seed, brightness: Brightness.dark, useMaterial3: true),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _service = DataService();
  LoadedReport? _data;
  String? _error;
  bool _loading = true;
  int _tab = 0;
  int? _weekIndex;
  LoadedLedger? _ledger;
  String? _ledgerError;
  bool _ledgerLoading = true;
  int? _monthIndex;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    final cached = await _service.loadCached();
    if (cached != null && mounted) setState(() => _data = cached);
    final cachedLedger = await _service.loadCachedLedger();
    if (cachedLedger != null && mounted) setState(() => _ledger = cachedLedger);
    final s = await _service.loadSettings();
    if (!s.isComplete) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _ledgerLoading = false;
      });
      await _openSettings();
      return;
    }
    await _refresh();
  }

  Future<void> _refresh() async {
    final s = await _service.loadSettings();
    if (!s.isComplete) {
      await _openSettings();
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    await Future.wait([_refreshSalary(s), _refreshLedger(s)]);
  }

  Future<void> _refreshSalary(Settings s) async {
    try {
      final d = await _service.fetch(s);
      if (!mounted) return;
      setState(() {
        final keepLatest = _weekIndex == null ||
            _data == null ||
            _weekIndex == _data!.report.weeks.length - 1;
        _data = d;
        if (keepLatest || _weekIndex! >= d.report.weeks.length) _weekIndex = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _refreshLedger(Settings s) async {
    setState(() {
      _ledgerLoading = true;
      _ledgerError = null;
    });
    try {
      final d = await _service.fetchLedger(s);
      if (!mounted) return;
      setState(() {
        final keepLatest = _monthIndex == null ||
            _ledger == null ||
            _monthIndex == _ledger!.ledger.months.length - 1;
        _ledger = d;
        if (keepLatest || _monthIndex! >= d.ledger.months.length) _monthIndex = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _ledgerError = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _ledgerLoading = false);
    }
  }

  Future<void> _openSettings() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => SettingsPage(service: _service)),
    );
    if (saved == true) await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final ledger = _ledger;
    final onLedger = _tab == 2;
    final hasAny = data != null || ledger != null;
    Widget body;
    if (onLedger) {
      if (ledger == null) {
        body = _ledgerLoading
            ? const Center(child: CircularProgressIndicator())
            : _EmptyState(
                error: _ledgerError ?? 'No ledger data yet.',
                onSettings: _openSettings,
                onRetry: _refresh);
      } else if (ledger.ledger.months.isEmpty) {
        body = const Center(child: Text('No months found in the LEDGER DETAILS sheet.'));
      } else {
        final months = ledger.ledger.months;
        final idx = (_monthIndex ?? months.length - 1).clamp(0, months.length - 1);
        body = LedgerView(
          ledger: ledger.ledger,
          index: idx,
          onIndex: (i) => setState(() => _monthIndex = i),
          onRefresh: _refresh,
        );
      }
    } else if (data == null) {
      body = _loading
          ? const Center(child: CircularProgressIndicator())
          : _EmptyState(error: _error, onSettings: _openSettings, onRetry: _refresh);
    } else if (data.report.weeks.isEmpty) {
      body = const Center(child: Text('No weekly sheets found in the file.'));
    } else {
      final weeks = data.report.weeks;
      final idx = (_weekIndex ?? weeks.length - 1).clamp(0, weeks.length - 1);
      body = _tab == 0
          ? WeekView(
              report: data.report,
              index: idx,
              onIndex: (i) => setState(() => _weekIndex = i),
              onRefresh: _refresh,
            )
          : WorkersView(report: data.report, onRefresh: _refresh);
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(onLedger ? 'Ledger' : 'Weekly Salary'),
        actions: [
          if ((_loading || _ledgerLoading) && hasAny)
            const Padding(
              padding: EdgeInsets.all(16),
              child: SizedBox(
                  width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else
            IconButton(
                tooltip: 'Refresh', onPressed: _refresh, icon: const Icon(Icons.refresh)),
          IconButton(
              tooltip: 'Settings',
              onPressed: _openSettings,
              icon: const Icon(Icons.settings_outlined)),
        ],
        bottom: (onLedger ? ledger == null : data == null)
            ? null
            : PreferredSize(
                preferredSize: const Size.fromHeight(22),
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    _statusLine(onLedger),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: (onLedger ? _ledgerError : _error) != null
                          ? Theme.of(context).colorScheme.error
                          : Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
      ),
      body: body,
      bottomNavigationBar: !hasAny
          ? null
          : NavigationBar(
              selectedIndex: _tab,
              onDestinationSelected: (i) => setState(() => _tab = i),
              destinations: const [
                NavigationDestination(
                    icon: Icon(Icons.calendar_view_week_outlined),
                    selectedIcon: Icon(Icons.calendar_view_week),
                    label: 'Weeks'),
                NavigationDestination(
                    icon: Icon(Icons.people_outline),
                    selectedIcon: Icon(Icons.people),
                    label: 'Workers'),
                NavigationDestination(
                    icon: Icon(Icons.account_balance_wallet_outlined),
                    selectedIcon: Icon(Icons.account_balance_wallet),
                    label: 'Ledger'),
              ],
            ),
    );
  }

  String _statusLine(bool onLedger) {
    final error = onLedger ? _ledgerError : _error;
    if (error != null) return 'Offline copy · $error';
    final updated = onLedger ? _ledger?.updated : _data?.updated;
    final fromCache = onLedger ? _ledger?.fromCache ?? false : _data?.fromCache ?? false;
    final loading = onLedger ? _ledgerLoading : _loading;
    return 'Updated ${_when(updated)}${fromCache && !loading ? ' · offline copy' : ''}';
  }

  String _when(DateTime? d) {
    if (d == null) return 'unknown';
    final l = d.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(l.day)}/${two(l.month)}/${l.year} ${two(l.hour)}:${two(l.minute)}';
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({this.error, required this.onSettings, required this.onRetry});
  final String? error;
  final VoidCallback onSettings;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(error == null ? Icons.link : Icons.cloud_off,
                size: 56, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 16),
            Text(
              error ?? 'Connect the app to your Google Drive link to see the salary report.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            Wrap(spacing: 12, children: [
              FilledButton.icon(
                  onPressed: onSettings,
                  icon: const Icon(Icons.settings),
                  label: const Text('Settings')),
              if (error != null)
                OutlinedButton.icon(
                    onPressed: onRetry,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Try again')),
            ]),
          ],
        ),
      ),
    );
  }
}

