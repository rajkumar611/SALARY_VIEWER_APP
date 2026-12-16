import 'package:flutter/material.dart';

import 'common.dart';
import 'data_service.dart';
import 'format.dart';
import 'home_screen.dart';
import 'jj_data.dart';
import 'ledger_screen.dart';
import 'payslip_screens.dart';
import 'product_screen.dart';
import 'purchase_screen.dart';
import 'sales_screen.dart';
import 'settings_page.dart';

export 'jj_data.dart' show AppData, Section;

void main() => runApp(const JJGlobalApp());

class JJGlobalApp extends StatelessWidget {
  const JJGlobalApp({super.key});

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF1A3C8C);
    return MaterialApp(
      title: 'JJ Global',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: seed, useMaterial3: true),
      darkTheme: ThemeData(
          colorSchemeSeed: seed, brightness: Brightness.dark, useMaterial3: true),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key, this.service, this.initialData, this.initialSection});

  /// For tests: a service and data to start with instead of loading.
  final DataService? service;
  final AppData? initialData;

  /// Null opens Home.
  final Section? initialSection;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final _service = widget.service ?? DataService();
  late final AppData _d = widget.initialData ?? AppData();
  final _errors = <Section, String>{};
  bool _loading = false;
  late Section? _section = widget.initialSection;
  YearMonth? _month;

  @override
  void initState() {
    super.initState();
    if (widget.initialData == null) _start();
  }

  Future<void> _start() async {
    for (final s in Section.values) {
      final f = await _service.loadCachedFolder(s.folder);
      if (f != null) _d.set(s, f);
    }
    if (mounted) setState(() {});
    final settings = await _service.loadSettings();
    if (!settings.isComplete) {
      if (mounted) await _openSettings();
      return;
    }
    await _refresh();
  }

  Future<void> _refresh() async {
    final settings = await _service.loadSettings();
    if (!settings.isComplete) {
      await _openSettings();
      return;
    }
    final wasDefault = _month == null || _month == _d.defaultMonth;
    setState(() {
      _loading = true;
      _errors.clear();
    });
    await Future.wait([
      for (final s in Section.values)
        () async {
          try {
            final f = await _service.fetchFolder(settings, s.folder);
            _d.set(s, f);
          } catch (e) {
            _errors[s] = e.toString().replaceFirst('Exception: ', '');
          }
          if (mounted) setState(() {});
        }(),
    ]);
    if (!mounted) return;
    setState(() {
      _loading = false;
      // Stay on the newest month after a refresh unless another was picked.
      if (wasDefault) _month = null;
    });
  }

  Future<void> _openSettings() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => SettingsPage(service: _service)),
    );
    if (saved == true) await _refresh();
  }

  void _open(Section? s) => setState(() => _section = s);

  @override
  Widget build(BuildContext context) {
    final months = _d.months;
    final month = (_month != null && months.contains(_month)) ? _month : _d.defaultMonth;
    final sec = _section;
    Widget body;
    if (!_d.hasAny) {
      body = _loading
          ? const Center(child: CircularProgressIndicator())
          : _EmptyState(
              error: _errors.values.firstOrNull, onSettings: _openSettings, onRetry: _refresh);
    } else if (sec == null) {
      body = HomeView(data: _d, month: month, onOpen: _open, onRefresh: _refresh);
    } else {
      final notes = _d.notes[sec] ?? const [];
      body = Column(children: [
        if (notes.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: FileNotes(notes),
          ),
        Expanded(child: _sectionBody(sec, month)),
      ]);
    }

    return PopScope(
      canPop: sec == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _open(null);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(sec?.folder ?? 'JJ Global'),
          actions: [
            if (_loading && _d.hasAny)
              const Padding(
                padding: EdgeInsets.all(16),
                child: SizedBox(
                    width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
              )
            else
              IconButton(
                  tooltip: 'Refresh', onPressed: _refresh, icon: const Icon(Icons.refresh)),
          ],
          bottom: !_d.hasAny || month == null
              ? null
              : PreferredSize(
                  preferredSize: const Size.fromHeight(70),
                  child: _MonthBar(
                    month: month,
                    months: months,
                    status: _statusLine(),
                    statusIsError: sec == null ? _errors.isNotEmpty : _errors[sec] != null,
                    onMonth: (m) => setState(() => _month = m),
                    hasData: (m) => [for (final s in Section.values) _d.hasMonth(s, m)],
                  ),
                ),
        ),
        drawer: _drawer(context),
        body: body,
      ),
    );
  }

  Widget _drawer(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    void go(Section? s) {
      Navigator.pop(context);
      _open(s);
    }

    return NavigationDrawer(
      selectedIndex: _section == null ? 0 : _section!.index + 1,
      onDestinationSelected: (i) {
        if (i == 0) return go(null);
        if (i <= Section.values.length) return go(Section.values[i - 1]);
        Navigator.pop(context);
        _openSettings();
      },
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(28, 20, 16, 12),
          child: Text('JJ Global',
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(color: cs.primary, fontWeight: FontWeight.bold)),
        ),
        const NavigationDrawerDestination(
            icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: Text('Home')),
        for (final s in Section.values)
          NavigationDrawerDestination(
            icon: Icon(s.icon, color: s.color),
            label: Text(s.folder),
          ),
        const Divider(indent: 28, endIndent: 28),
        const NavigationDrawerDestination(
            icon: Icon(Icons.settings_outlined), label: Text('Settings')),
      ],
    );
  }

  Widget _sectionBody(Section sec, YearMonth? month) {
    Widget missing() => _scrollable(NoFileForMonth(
          what: sec.folder,
          month: month,
          error: _d.has(sec) ? null : _errors[sec],
          latest: _d.monthsOf(sec).lastOrNull,
          onJump: (m) => setState(() => _month = m),
        ));
    final key = ValueKey('${sec.name} $month');
    switch (sec) {
      case Section.weeklyPayslip:
        final weeks = _d.weeksFor(month);
        return weeks.isEmpty
            ? missing()
            : WeeklyPayslipView(
                key: key, weeks: weeks, allWeeks: _d.weeks, onRefresh: _refresh);
      case Section.sales:
        final m = _d.salesFor(month);
        return m == null ? missing() : SalesView(key: key, month: m, onRefresh: _refresh);
      case Section.purchase:
        final m = _d.purchaseFor(month);
        return m == null ? missing() : PurchaseView(key: key, month: m, onRefresh: _refresh);
      case Section.product:
        final m = _d.productFor(month);
        return m == null ? missing() : ProductView(key: key, month: m, onRefresh: _refresh);
      case Section.monthlyPayslip:
        final m = _d.salaryFor(month);
        return m == null
            ? missing()
            : MonthlyPayslipView(key: key, month: m, all: _d.salaryMonths, onRefresh: _refresh);
      case Section.ledger:
        final m = _d.ledgerFor(month);
        return m == null ? missing() : LedgerView(key: key, month: m, onRefresh: _refresh);
    }
  }

  Widget _scrollable(Widget child) => RefreshIndicator(
        onRefresh: _refresh,
        child: LayoutBuilder(
          builder: (context, c) => SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: SizedBox(height: c.maxHeight, child: child),
          ),
        ),
      );

  String _statusLine() {
    final sec = _section;
    if (sec == null) {
      if (_errors.isNotEmpty) {
        final names = _errors.keys.map((s) => s.folder).join(', ');
        return 'Offline copy for $names · ${_errors.values.first}';
      }
      final times = [for (final f in _d.folders.values) f.updated].whereType<DateTime>().toList()
        ..sort();
      final cached = _d.folders.values.any((f) => f.fromCache);
      return 'Files updated ${_when(times.lastOrNull)}'
          '${cached && !_loading ? ' · offline copy' : ''}';
    }
    final err = _errors[sec];
    if (err != null) return 'Offline copy · $err';
    final f = _d.folders[sec];
    return 'Updated ${_when(f?.updated)}${(f?.fromCache ?? false) && !_loading ? ' · offline copy' : ''}';
  }

  String _when(DateTime? d) {
    if (d == null) return 'unknown';
    final l = d.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(l.day)}/${two(l.month)}/${l.year} ${two(l.hour)}:${two(l.minute)}';
  }
}

/// The month switcher under the title, with the "Updated ..." line.
class _MonthBar extends StatelessWidget {
  const _MonthBar({
    required this.month,
    required this.months,
    required this.status,
    required this.statusIsError,
    required this.onMonth,
    required this.hasData,
  });
  final YearMonth month;
  final List<YearMonth> months;
  final String status;
  final bool statusIsError;
  final ValueChanged<YearMonth> onMonth;
  final List<bool> Function(YearMonth) hasData;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final i = months.indexOf(month);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(children: [
        Row(children: [
          IconButton(
            tooltip: 'Older month',
            onPressed: i > 0 ? () => onMonth(months[i - 1]) : null,
            icon: const Icon(Icons.chevron_left),
          ),
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => _pick(context),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text(month.label, style: Theme.of(context).textTheme.titleMedium),
                  const Icon(Icons.arrow_drop_down),
                ]),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Newer month',
            onPressed: i >= 0 && i < months.length - 1 ? () => onMonth(months[i + 1]) : null,
            icon: const Icon(Icons.chevron_right),
          ),
        ]),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            status,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                fontSize: 12, color: statusIsError ? cs.error : cs.onSurfaceVariant),
          ),
        ),
      ]),
    );
  }

  Future<void> _pick(BuildContext context) async {
    final labels = [for (final s in Section.values) titleCase(s.folder)];
    final colors = [for (final s in Section.values) s.color];
    final picked = await showModalBottomSheet<YearMonth>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        return ListView(
          children: [
            for (final m in months.reversed)
              ListTile(
                selected: m == month,
                title: Text(m.label),
                subtitle: Wrap(spacing: 6, children: [
                  for (var k = 0; k < labels.length; k++)
                    if (hasData(m)[k])
                      Text(labels[k], style: TextStyle(fontSize: 12, color: colors[k]))

                ]),
                onTap: () => Navigator.pop(ctx, m),
              ),
          ],
        );
      },
    );
    if (picked != null) onMonth(picked);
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
              error ??
                  'Connect JJ Global to your Google Drive link to see your six folders.',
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
