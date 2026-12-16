import 'package:flutter/material.dart';

import 'common.dart';
import 'data_service.dart';
import 'format.dart';
import 'home_screen.dart';
import 'ledger.dart';
import 'ledger_screen.dart';
import 'product_screen.dart';
import 'purchase_screen.dart';
import 'registers.dart';
import 'sales_screen.dart';
import 'settings_page.dart';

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

/// Everything the app has loaded, so tabs and tests can share it.
class AppData {
  LoadedSection<SalesMonth>? sales;
  LoadedSection<PurchaseMonth>? purchase;
  LoadedSection<ProductMonth>? product;
  LoadedLedger? ledger;

  bool get hasAny => sales != null || purchase != null || product != null || ledger != null;

  SalesMonth? salesFor(YearMonth? m) => sales?.months.where((x) => x.month == m).lastOrNull;
  PurchaseMonth? purchaseFor(YearMonth? m) =>
      purchase?.months.where((x) => x.month == m).lastOrNull;
  ProductMonth? productFor(YearMonth? m) => product?.months.where((x) => x.month == m).lastOrNull;
  LedgerMonth? expenseFor(YearMonth? m) =>
      ledger?.ledger.months.where((x) => x.yearMonth == m).lastOrNull;

  /// Every month that has at least one file, oldest first.
  List<YearMonth> get months {
    final set = <YearMonth>{
      ...?sales?.months.map((x) => x.month).whereType<YearMonth>(),
      ...?purchase?.months.map((x) => x.month).whereType<YearMonth>(),
      ...?product?.months.map((x) => x.month).whereType<YearMonth>(),
      ...?ledger?.ledger.months.map((x) => x.yearMonth).whereType<YearMonth>(),
    };
    return set.toList()..sort();
  }

  /// The month to open first: the latest one with a sales, purchase or
  /// product file, else the latest ledger month.
  YearMonth? get defaultMonth {
    final monthly = <YearMonth>[
      ...?sales?.months.map((x) => x.month).whereType<YearMonth>(),
      ...?purchase?.months.map((x) => x.month).whereType<YearMonth>(),
      ...?product?.months.map((x) => x.month).whereType<YearMonth>(),
    ]..sort();
    if (monthly.isNotEmpty) return monthly.last;
    final all = months;
    return all.isEmpty ? null : all.last;
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key, this.service, this.initialData, this.initialTab = 0});

  /// For tests: a service and data to start with instead of loading.
  final DataService? service;
  final AppData? initialData;
  final int initialTab;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final _service = widget.service ?? DataService();
  late final AppData _d = widget.initialData ?? AppData();
  final _errors = <int, String>{};
  bool _loading = false;
  late int _tab = widget.initialTab;
  YearMonth? _month;

  static const _titles = ['JJ Global', 'Sales', 'Purchase', 'Product', 'Expense'];
  static const _folders = ['', 'SALES', 'PURCHASE', 'PRODUCT', 'EXPENSE'];

  @override
  void initState() {
    super.initState();
    if (widget.initialData == null) _start();
  }

  Future<void> _start() async {
    _d.sales = await _service.loadCachedSales();
    _d.purchase = await _service.loadCachedPurchase();
    _d.product = await _service.loadCachedProduct();
    _d.ledger = await _service.loadCachedLedger();
    if (mounted) setState(() {});
    final s = await _service.loadSettings();
    if (!s.isComplete) {
      if (mounted) await _openSettings();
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
    final wasDefault = _month == null || _month == _d.defaultMonth;
    setState(() {
      _loading = true;
      _errors.clear();
    });
    Future<void> run(int tab, Future<void> Function() f) async {
      try {
        await f();
      } catch (e) {
        _errors[tab] = e.toString().replaceFirst('Exception: ', '');
      }
      if (mounted) setState(() {});
    }

    await Future.wait([
      run(1, () async => _d.sales = await _service.fetchSales(s)),
      run(2, () async => _d.purchase = await _service.fetchPurchase(s)),
      run(3, () async => _d.product = await _service.fetchProduct(s)),
      run(4, () async => _d.ledger = await _service.fetchLedger(s)),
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

  @override
  Widget build(BuildContext context) {
    final months = _d.months;
    final month = (_month != null && months.contains(_month)) ? _month : _d.defaultMonth;
    Widget body;
    if (!_d.hasAny) {
      body = _loading
          ? const Center(child: CircularProgressIndicator())
          : _EmptyState(
              error: _errors.values.firstOrNull, onSettings: _openSettings, onRetry: _refresh);
    } else {
      body = _tabBody(month);
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[_tab]),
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
          IconButton(
              tooltip: 'Settings',
              onPressed: _openSettings,
              icon: const Icon(Icons.settings_outlined)),
        ],
        bottom: !_d.hasAny || month == null
            ? null
            : PreferredSize(
                preferredSize: const Size.fromHeight(70),
                child: _MonthBar(
                  month: month,
                  months: months,
                  status: _statusLine(),
                  statusIsError: _tab == 0 ? _errors.isNotEmpty : _errors[_tab] != null,
                  onMonth: (m) => setState(() => _month = m),
                  hasFile: _hasFiles,
                ),
              ),
      ),
      body: body,
      bottomNavigationBar: !_d.hasAny
          ? null
          : NavigationBar(
              selectedIndex: _tab,
              onDestinationSelected: (i) => setState(() => _tab = i),
              labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
              destinations: const [
                NavigationDestination(
                    icon: Icon(Icons.home_outlined),
                    selectedIcon: Icon(Icons.home),
                    label: 'Home'),
                NavigationDestination(
                    icon: Icon(Icons.trending_up), label: 'Sales'),
                NavigationDestination(
                    icon: Icon(Icons.shopping_cart_outlined),
                    selectedIcon: Icon(Icons.shopping_cart),
                    label: 'Purchase'),
                NavigationDestination(
                    icon: Icon(Icons.category_outlined),
                    selectedIcon: Icon(Icons.category),
                    label: 'Product'),
                NavigationDestination(
                    icon: Icon(Icons.account_balance_wallet_outlined),
                    selectedIcon: Icon(Icons.account_balance_wallet),
                    label: 'Expense'),
              ],
            ),
    );
  }

  /// Which folders have a file for [m]: Sales, Purchase, Product, Expense.
  List<bool> _hasFiles(YearMonth m) => [
        _d.salesFor(m) != null,
        _d.purchaseFor(m) != null,
        _d.productFor(m) != null,
        _d.expenseFor(m) != null,
      ];

  Widget _tabBody(YearMonth? month) {
    final missing = NoFileForMonth(
        what: _folders[_tab],
        month: month,
        error: _errorIfEmpty(_tab));
    switch (_tab) {
      case 1:
        final m = _d.salesFor(month);
        return m == null
            ? _scrollable(missing)
            : SalesView(key: ValueKey(month), month: m, onRefresh: _refresh);
      case 2:
        final m = _d.purchaseFor(month);
        return m == null
            ? _scrollable(missing)
            : PurchaseView(key: ValueKey(month), month: m, onRefresh: _refresh);
      case 3:
        final m = _d.productFor(month);
        return m == null
            ? _scrollable(missing)
            : ProductView(key: ValueKey(month), month: m, onRefresh: _refresh);
      case 4:
        final m = _d.expenseFor(month);
        return m == null
            ? _scrollable(missing)
            : LedgerView(key: ValueKey(month), month: m, onRefresh: _refresh);
      default:
        return HomeView(
          month: month,
          sales: _d.salesFor(month),
          purchase: _d.purchaseFor(month),
          product: _d.productFor(month),
          expense: _d.expenseFor(month),
          onOpen: (t) => setState(() => _tab = t),
          onRefresh: _refresh,
        );
    }
  }

  /// The load error for a tab, but only when there is nothing at all to show.
  String? _errorIfEmpty(int tab) {
    final hasData = switch (tab) {
      1 => _d.sales != null,
      2 => _d.purchase != null,
      3 => _d.product != null,
      4 => _d.ledger != null,
      _ => true,
    };
    return hasData ? null : _errors[tab];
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
    if (_tab == 0) {
      if (_errors.isNotEmpty) {
        final names = _errors.keys.map((t) => _titles[t]).join(', ');
        return 'Offline copy for $names · ${_errors.values.first}';
      }
      final times = <DateTime?>[
        _d.sales?.updated,
        _d.purchase?.updated,
        _d.product?.updated,
        _d.ledger?.updated,
      ].whereType<DateTime>().toList()
        ..sort();
      final cached = [_d.sales?.fromCache, _d.purchase?.fromCache, _d.product?.fromCache,
        _d.ledger?.fromCache].contains(true);
      return 'Files updated ${_when(times.lastOrNull)}'
          '${cached && !_loading ? ' · offline copy' : ''}';
    }
    final err = _errors[_tab];
    if (err != null) return 'Offline copy · $err';
    final (updated, fromCache, problems) = switch (_tab) {
      1 => (_d.sales?.updated, _d.sales?.fromCache, _d.sales?.problems),
      2 => (_d.purchase?.updated, _d.purchase?.fromCache, _d.purchase?.problems),
      3 => (_d.product?.updated, _d.product?.fromCache, _d.product?.problems),
      _ => (_d.ledger?.updated, _d.ledger?.fromCache, null),
    };
    if (problems != null && problems.isNotEmpty) {
      return 'Could not read ${problems.first}';
    }
    return 'Updated ${_when(updated)}${(fromCache ?? false) && !_loading ? ' · offline copy' : ''}';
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
    required this.hasFile,
  });
  final YearMonth month;
  final List<YearMonth> months;
  final String status;
  final bool statusIsError;
  final ValueChanged<YearMonth> onMonth;
  final List<bool> Function(YearMonth) hasFile;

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
    const labels = ['Sales', 'Purchase', 'Product', 'Expense'];
    const colors = [
      SectionColors.sales,
      SectionColors.purchase,
      SectionColors.product,
      SectionColors.expense,
    ];
    final picked = await showModalBottomSheet<YearMonth>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        return ListView(
          children: [
            for (final m in months.reversed)
              ListTile(
                selected: m == month,
                title: Text(m.label),
                subtitle: Wrap(spacing: 6, children: [
                  for (var k = 0; k < 4; k++)
                    if (hasFile(m)[k])
                      Text(labels[k], style: TextStyle(fontSize: 12, color: colors[k]))
                    else
                      Text(labels[k],
                          style: TextStyle(
                              fontSize: 12,
                              color: cs.outlineVariant,
                              decoration: TextDecoration.lineThrough)),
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
                  'Connect JJ Global to your Google Drive link to see Sales, Purchase, '
                      'Product and Expense.',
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
