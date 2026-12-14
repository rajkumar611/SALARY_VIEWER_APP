import 'package:flutter/material.dart';

import 'data_service.dart';
import 'format.dart';
import 'report.dart';

// ---------------------------------------------------------------- Week view

class WeekView extends StatefulWidget {
  const WeekView({
    super.key,
    required this.report,
    required this.index,
    required this.onIndex,
    required this.onRefresh,
  });
  final Report report;
  final int index;
  final ValueChanged<int> onIndex;
  final Future<void> Function() onRefresh;

  @override
  State<WeekView> createState() => _WeekViewState();
}

class _WeekViewState extends State<WeekView> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final weeks = widget.report.weeks;
    final week = weeks[widget.index];
    final cs = Theme.of(context).colorScheme;
    final q = _query.trim().toUpperCase();
    final shown = week.workers.where((w) => q.isEmpty || w.key.contains(q)).toList();

    final children = <Widget>[
      // Week picker
      Row(children: [
        IconButton(
          tooltip: 'Older week',
          onPressed: widget.index > 0 ? () => widget.onIndex(widget.index - 1) : null,
          icon: const Icon(Icons.chevron_left),
        ),
        Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => _pickWeek(context),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(children: [
                Text('Week ending ${_weekLabel(week.sheetName)}',
                    style: Theme.of(context).textTheme.titleMedium,
                    textAlign: TextAlign.center),
                Text(week.range,
                    style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
                    textAlign: TextAlign.center),
              ]),
            ),
          ),
        ),
        IconButton(
          tooltip: 'Newer week',
          onPressed: widget.index < weeks.length - 1
              ? () => widget.onIndex(widget.index + 1)
              : null,
          icon: const Icon(Icons.chevron_right),
        ),
      ]),
      const SizedBox(height: 8),
      // Summary
      GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        childAspectRatio: 2.3,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        children: [
          _Stat('Total salary (balance)',
              fmtMoney(week.totalBalance ?? week.sumOf((w) => w.balance)), highlight: true),
          _Stat('Workers present', '${week.workersPresent} of ${week.workers.length}'),
          _Stat('Earned (present sal)', fmtMoney(week.sumOf((w) => w.earned))),
          _Stat('Advance + daily taken', fmtMoney(week.sumOf((w) => w.taken))),
        ],
      ),
      if (week.totalBalance != null &&
          (week.totalBalance! - week.sumOf((w) => w.balance)).abs() > 0.01)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(children: [
            Icon(Icons.warning_amber, size: 16, color: cs.error),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'Excel TOTAL row shows ${fmtMoney(week.totalBalance)}, but the '
                'workers below add up to ${fmtMoney(week.sumOf((w) => w.balance))}.',
                style: TextStyle(color: cs.error, fontSize: 13),
              ),
            ),
          ]),
        ),
      for (final n in week.notes)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(children: [
            Icon(Icons.info_outline, size: 16, color: cs.tertiary),
            const SizedBox(width: 6),
            Expanded(child: Text(titleCase(n), style: TextStyle(color: cs.tertiary))),
          ]),
        ),
      const SizedBox(height: 12),
      TextField(
        decoration: const InputDecoration(
          prefixIcon: Icon(Icons.search),
          hintText: 'Search worker',
          border: OutlineInputBorder(),
          isDense: true,
        ),
        onChanged: (v) => setState(() => _query = v),
      ),
      const SizedBox(height: 8),
    ];

    String? lastSection = '\u0000';
    for (final w in shown) {
      if (week.sections.isNotEmpty && w.section != lastSection) {
        lastSection = w.section;
        final inSection = week.workers.where((x) => x.section == w.section);
        final secTotal = inSection.fold<num>(0, (a, x) => a + (x.balance ?? 0));
        children.add(Padding(
          padding: const EdgeInsets.fromLTRB(4, 16, 4, 4),
          child: Row(children: [
            Expanded(
              child: Text(titleCase(w.section ?? 'Others'),
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(color: cs.primary, fontWeight: FontWeight.bold)),
            ),
            Text(fmtMoney(secTotal), style: TextStyle(color: cs.primary)),
          ]),
        ));
      }
      final prev = widget.report.previousRate(week, w.key);
      children.add(WorkerCard(
        w: w,
        rateUp: prev != null && w.rate != null && w.rate! > prev,
        onTap: () => showWorkerWeek(context, widget.report, week, w),
      ));
    }
    if (shown.isEmpty) {
      children.add(const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: Text('No worker matches.')),
      ));
    }

    return RefreshIndicator(
      onRefresh: widget.onRefresh,
      child: ListView(padding: const EdgeInsets.fromLTRB(12, 8, 12, 24), children: children),
    );
  }

  Future<void> _pickWeek(BuildContext context) async {
    final weeks = widget.report.weeks;
    final picked = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => ListView(
        children: [
          for (var i = weeks.length - 1; i >= 0; i--)
            ListTile(
              selected: i == widget.index,
              title: Text('Week ending ${_weekLabel(weeks[i].sheetName)}'),
              subtitle: Text(weeks[i].range),
              trailing: Text(fmtMoney(weeks[i].totalBalance)),
              onTap: () => Navigator.pop(ctx, i),
            ),
        ],
      ),
    );
    if (picked != null) widget.onIndex(picked);
  }
}

/// "04.07.2026 SAL INCREASED" -> "04.07.2026 (sal increased)"
String _weekLabel(String sheetName) {
  final m = RegExp(r'^(\d{1,2}[.\-/]\d{1,2}[.\-/]\d{2,4})\s*(.*)$').firstMatch(sheetName.trim());
  if (m == null) return sheetName;
  final date = m.group(1)!.replaceAll('-', '.').replaceAll('/', '.');
  final extra = m.group(2)!.trim();
  return extra.isEmpty ? date : '$date (${extra.toLowerCase()})';
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value, {this.highlight = false});
  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: highlight ? cs.primaryContainer : cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value,
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}

class WorkerCard extends StatelessWidget {
  const WorkerCard({super.key, required this.w, required this.onTap, this.rateUp = false});
  final WorkerWeek w;
  final VoidCallback onTap;
  final bool rateUp;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bal = w.balance;
    final absent = (w.present ?? 0) == 0 && (w.noOfDays ?? 0) == 0;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Flexible(
                    child: Text(titleCase(w.name.trim()),
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                        overflow: TextOverflow.ellipsis),
                  ),
                  if (rateUp) ...[
                    const SizedBox(width: 6),
                    _Badge('SAL ↑', cs.tertiaryContainer, cs.onTertiaryContainer),
                  ],
                  if (absent) ...[
                    const SizedBox(width: 6),
                    _Badge('Absent', cs.surfaceContainerHighest, cs.onSurfaceVariant),
                  ],
                ]),
                const SizedBox(height: 4),
                Text(
                  '${fmtMoney(w.rate)}/day · ${fmtNum(w.noOfDays)} days'
                  '${(w.dayOt ?? 0) + (w.nightOt ?? 0) > 0 ? ' (OT ${fmtNum((w.dayOt ?? 0) + (w.nightOt ?? 0))})' : ''}',
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
                ),
                Text(
                  'Earned ${fmtMoney(w.earned)} · Taken ${fmtMoney(w.taken)}',
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
                ),
              ]),
            ),
            const SizedBox(width: 8),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text('Balance', style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
              Text(fmtMoney(bal),
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: (bal ?? 0) < 0 ? cs.error : cs.primary,
                  )),
            ]),
          ]),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.text, this.bg, this.fg);
  final String text;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(6)),
        child: Text(text, style: TextStyle(fontSize: 11, color: fg)),
      );
}

/// Bottom sheet with every column of one worker's row for one week.
Future<void> showWorkerWeek(
    BuildContext context, Report report, Week week, WorkerWeek w,
    {bool showHistoryButton = true}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) {
      final cs = Theme.of(ctx).colorScheme;
      return DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.75,
        maxChildSize: 0.95,
        builder: (ctx, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            Text(titleCase(w.name.trim()), style: Theme.of(ctx).textTheme.headlineSmall),
            Text('Week ending ${_weekLabel(week.sheetName)} · ${week.range}',
                style: TextStyle(color: cs.onSurfaceVariant)),
            if (w.section != null)
              Text(titleCase(w.section!), style: TextStyle(color: cs.primary)),
            const SizedBox(height: 12),
            for (final h in w.headers.where((h) => h != Col.sl && h != Col.name))
              Container(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                decoration: BoxDecoration(
                  color: h == Col.totalSal ? cs.primaryContainer : null,
                  border: Border(bottom: BorderSide(color: cs.outlineVariant, width: 0.5)),
                ),
                child: Row(children: [
                  Expanded(child: Text(h, style: TextStyle(color: cs.onSurfaceVariant))),
                  Text(fmtCell(w[h]),
                      style: TextStyle(
                        fontWeight: h == Col.totalSal ? FontWeight.bold : FontWeight.w500,
                        color: (asNum(w[h]) ?? 0) < 0 ? cs.error : null,
                      )),
                ]),
              ),
            if (showHistoryButton) ...[
              const SizedBox(height: 16),
              FilledButton.tonalIcon(
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => WorkerHistoryPage(report: report, workerKey: w.key),
                  ));
                },
                icon: const Icon(Icons.history),
                label: const Text('See all weeks for this worker'),
              ),
            ],
          ],
        ),
      );
    },
  );
}

// ------------------------------------------------------------- Workers view

class WorkersView extends StatelessWidget {
  const WorkersView({super.key, required this.report, required this.onRefresh});
  final Report report;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final latest = report.weeks.isEmpty ? null : report.weeks.last;
    final keys = report.workerKeys;
    final cs = Theme.of(context).colorScheme;
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(vertical: 8),
        itemCount: keys.length,
        separatorBuilder: (_, _) => const Divider(height: 1),
        itemBuilder: (context, i) {
          final key = keys[i];
          final hist = report.historyOf(key);
          final last = hist.first.$2;
          final current = latest != null && latest.workers.any((w) => w.key == key);
          final days = hist.fold<num>(0, (a, e) => a + (e.$2.noOfDays ?? 0));
          final earned = hist.fold<num>(0, (a, e) => a + (e.$2.earned ?? 0));
          return ListTile(
            leading: CircleAvatar(child: Text(key.isEmpty ? '?' : key[0])),
            title: Text(titleCase(last.name.trim())),
            subtitle: Text(
              '${fmtMoney(last.rate)}/day · ${hist.length} weeks · ${fmtNum(days)} days'
              '${current ? '' : ' · not in latest week'}',
              style: TextStyle(color: current ? null : cs.outline),
            ),
            trailing: Text(fmtMoney(earned),
                style: const TextStyle(fontWeight: FontWeight.w600)),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => WorkerHistoryPage(report: report, workerKey: key),
            )),
          );
        },
      ),
    );
  }
}

class WorkerHistoryPage extends StatelessWidget {
  const WorkerHistoryPage({super.key, required this.report, required this.workerKey});
  final Report report;
  final String workerKey;

  @override
  Widget build(BuildContext context) {
    final hist = report.historyOf(workerKey);
    final cs = Theme.of(context).colorScheme;
    num sum(num? Function(WorkerWeek) f) => hist.fold<num>(0, (a, e) => a + (f(e.$2) ?? 0));
    final name = hist.isEmpty ? workerKey : titleCase(hist.first.$2.name.trim());

    return Scaffold(
      appBar: AppBar(title: Text(name)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
        children: [
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 2.3,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            children: [
              _Stat('Weeks on report', '${hist.length}'),
              _Stat('Days worked (incl. OT)', fmtNum(sum((w) => w.noOfDays))),
              _Stat('Total earned', fmtMoney(sum((w) => w.earned)), highlight: true),
              _Stat('Total balance (TOTAL SAL)', fmtMoney(sum((w) => w.balance))),
            ],
          ),
          const SizedBox(height: 12),
          for (final (week, w) in hist)
            Card(
              margin: const EdgeInsets.symmetric(vertical: 4),
              child: ListTile(
                title: Text('Week ending ${_weekLabel(week.sheetName)}'),
                subtitle: Text(
                    '${fmtMoney(w.rate)}/day · ${fmtNum(w.noOfDays)} days · '
                    'Earned ${fmtMoney(w.earned)} · Taken ${fmtMoney(w.taken)}'),
                trailing: Text(fmtMoney(w.balance),
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: (w.balance ?? 0) < 0 ? cs.error : cs.primary,
                    )),
                onTap: () =>
                    showWorkerWeek(context, report, week, w, showHistoryButton: false),
              ),
            ),
        ],
      ),
    );
  }
}

// ----------------------------------------------------------------- Settings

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
      final d = await widget.service.fetch(s);
      await widget.service.saveSettings(s);
      if (!mounted) return;
      setState(() {
        _ok = true;
        _msg = 'Connected: ${d.fileName}, ${d.report.weeks.length} weeks found.';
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
              'Excel file; it can never change it.'),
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
