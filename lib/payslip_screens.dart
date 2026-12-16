import 'package:flutter/material.dart';

import 'common.dart';
import 'format.dart';
import 'payslips.dart';

// =========================================================== WEEKLY PAYSLIP

/// The WEEKLY PAYSLIP section: the weeks that end in the chosen month.
class WeeklyPayslipView extends StatefulWidget {
  const WeeklyPayslipView({
    super.key,
    required this.weeks,
    required this.allWeeks,
    required this.onRefresh,
  });

  /// Weeks of the month, oldest first.
  final List<PayWeek> weeks;

  /// Every week, for a worker's history.
  final List<PayWeek> allWeeks;
  final Future<void> Function() onRefresh;

  @override
  State<WeeklyPayslipView> createState() => _WeeklyPayslipViewState();
}

class _WeeklyPayslipViewState extends State<WeeklyPayslipView> {
  final _search = TextEditingController();
  late int _week = widget.weeks.length - 1;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final w = widget.weeks[_week.clamp(0, widget.weeks.length - 1)];
    final q = _search.text.trim().toUpperCase();
    final shown = w.slips.where((s) => q.isEmpty || s.name.toUpperCase().contains(q)).toList();

    final children = <Widget>[
      if (widget.weeks.length > 1)
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (var i = 0; i < widget.weeks.length; i++)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text('Week ending ${_dm(widget.weeks[i].end)}'),
                    selected: i == _week,
                    onSelected: (_) => setState(() => _week = i),
                  ),
                ),
            ],
          ),
        ),
      const SizedBox(height: 8),
      HeroAmount(
        label: 'Net salary for the week',
        caption: '${w.period.isEmpty ? w.label : titleCase(w.period)} · '
            '${plural(w.slips.length, 'worker')}',
        value: w.totalNet,
        icon: Icons.badge_outlined,
      ),
      const SizedBox(height: 8),
      StatRow([
        StatTile('Salary + OT', fmtMoney(w.totalSalary)),
        StatTile('Daily wages', fmtMoney(w.totalDailyWages)),
        StatTile('Advance cut', fmtMoney(w.totalAdvanceCut)),
      ]),
      const SizedBox(height: 12),
      SearchBox(
        hint: 'Search worker',
        controller: _search,
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 4),
      for (final s in shown)
        _SlipTile(
          slip: s,
          onTap: () => showWeeklySlip(context, w, s, widget.allWeeks),
        ),
      if (shown.isEmpty)
        const Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: Text('No worker matches.')),
        ),
      Padding(
        padding: const EdgeInsets.all(12),
        child: Text('Sheet "${w.sheetName}"',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
      ),
    ];

    return RefreshIndicator(
      onRefresh: widget.onRefresh,
      child: ListView(padding: const EdgeInsets.fromLTRB(12, 8, 12, 24), children: children),
    );
  }
}

String _dm(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';

class _SlipTile extends StatelessWidget {
  const _SlipTile({required this.slip, required this.onTap});
  final WeeklySlip slip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final s = slip;
    final net = s.netSalary ?? 0;
    final meta = [
      if (s.daysWorked != null) '${fmtNum(s.daysWorked)} days',
      if ((s.dailyWagesTotal ?? 0) != 0) 'wages ${fmtMoney(s.dailyWagesTotal)}',
      if ((s.balanceAdvance ?? 0) != 0) 'bal adv ${fmtMoney(s.balanceAdvance)}',
    ].join(' · ');
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 3),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Row(children: [
            CircleAvatar(
              radius: 16,
              backgroundColor: SectionColors.weekly.withValues(alpha: 0.12),
              child: Text(s.name.isEmpty ? '?' : s.name.substring(0, 1),
                  style: const TextStyle(
                      color: SectionColors.weekly, fontWeight: FontWeight.bold, fontSize: 13)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.name, style: const TextStyle(fontWeight: FontWeight.w500)),
                if (meta.isNotEmpty)
                  Text(meta, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
              ]),
            ),
            const SizedBox(width: 8),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(fmtMoney(s.netSalary),
                  style: TextStyle(
                      fontWeight: FontWeight.w600, color: net < 0 ? cs.error : null)),
              Text('net', style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
            ]),
          ]),
        ),
      ),
    );
  }
}

/// One worker's slip, laid out like the Excel slip.
Future<void> showWeeklySlip(
    BuildContext context, PayWeek w, WeeklySlip s, List<PayWeek> allWeeks) {
  return showModalBottomSheet(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) {
      final cs = Theme.of(ctx).colorScheme;
      Widget line(String label, String value, {bool bold = false, Color? color}) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 4),
            child: Row(children: [
              Expanded(child: Text(label, style: TextStyle(color: cs.onSurfaceVariant))),
              Text(value,
                  style: TextStyle(
                      fontWeight: bold ? FontWeight.bold : FontWeight.w500, color: color)),
            ]),
          );
      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.88),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            children: [
              Text(s.name, style: Theme.of(ctx).textTheme.titleLarge),
              Text('Weekly pay slip · ${w.period.isEmpty ? fmtDate(w.end) : titleCase(w.period)}',
                  style: TextStyle(color: cs.onSurfaceVariant)),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: cs.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(children: [
                  Expanded(
                      child: Text('Net salary',
                          style: TextStyle(color: cs.onPrimaryContainer, fontSize: 16))),
                  Text(fmtMoney(s.netSalary),
                      style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w600,
                          color: (s.netSalary ?? 0) < 0 ? cs.error : cs.onPrimaryContainer)),
                ]),
              ),
              const SizedBox(height: 8),
              line('Daily salary', fmtMoney(s.dailySalary)),
              line('Night salary', fmtMoney(s.nightSalary)),
              line('OT salary', fmtMoney(s.otSalary)),
              line('Salary + OT', fmtMoney(s.salaryPlusOt), bold: true),
              if ((s.saturdayExtra ?? 0) != 0) line('L Sat extra', fmtMoney(s.saturdayExtra)),
              if ((s.pending ?? 0) != 0) line('Pending', fmtMoney(s.pending)),
              const Divider(),
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 4, 4, 2),
                child: Text('Daily wages taken',
                    style: TextStyle(fontWeight: FontWeight.w600, color: cs.primary)),
              ),
              for (final (day, amount) in s.days) line(day, amount == null ? '-' : fmtMoney(amount)),
              line('Total', fmtMoney(s.dailyWagesTotal), bold: true),
              const Divider(),
              line('Days worked', fmtNum(s.daysWorked)),
              if ((s.nightDays ?? 0) != 0) line('Night shifts', fmtNum(s.nightDays)),
              if ((s.otDays ?? 0) != 0) line('OT', fmtNum(s.otDays)),
              const Divider(),
              line('Total advance', fmtMoney(s.totalAdvance)),
              line('Advance cut this week', fmtMoney(s.advance)),
              line('Balance advance', fmtMoney(s.balanceAdvance), bold: true),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                icon: const Icon(Icons.history),
                label: const Text('All weeks of this worker'),
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => WorkerWeeksPage(name: s.name, weeks: allWeeks)));
                },
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Every week of one worker, newest first.
class WorkerWeeksPage extends StatelessWidget {
  const WorkerWeeksPage({super.key, required this.name, required this.weeks});
  final String name;
  final List<PayWeek> weeks;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final key = _personKey(name);
    final rows = <(PayWeek, WeeklySlip)>[
      for (final w in weeks.reversed)
        for (final s in w.slips)
          if (_personKey(s.name) == key) (w, s),
    ];
    final net = rows.fold<num>(0, (a, r) => a + (r.$2.netSalary ?? 0));
    final wages = rows.fold<num>(0, (a, r) => a + (r.$2.dailyWagesTotal ?? 0));
    final days = rows.fold<num>(0, (a, r) => a + (r.$2.daysWorked ?? 0));
    return Scaffold(
      appBar: AppBar(title: Text(name)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
        children: [
          StatRow([
            StatTile('Weeks', fmtNum(rows.length)),
            StatTile('Days', fmtNum(days)),
            StatTile('Wages taken', fmtMoney(wages)),
          ]),
          const SizedBox(height: 8),
          StatRow([
            StatTile('Net salary, all weeks', fmtMoney(net)),
            StatTile('Balance advance now',
                fmtMoney(rows.isEmpty ? null : rows.first.$2.balanceAdvance)),
          ]),
          const SizedBox(height: 8),
          for (final (w, s) in rows)
            Card(
              margin: const EdgeInsets.symmetric(vertical: 3),
              child: ListTile(
                onTap: () => showWeeklySlip(context, w, s, weeks),
                title: Text('Week ending ${fmtDate(w.end)}'),
                subtitle: Text(
                    '${fmtNum(s.daysWorked)} days · wages ${fmtMoney(s.dailyWagesTotal)} · '
                    'bal adv ${fmtMoney(s.balanceAdvance)}',
                    style: TextStyle(color: cs.onSurfaceVariant)),
                trailing: Text(fmtMoney(s.netSalary),
                    style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: (s.netSalary ?? 0) < 0 ? cs.error : null)),
              ),
            ),
        ],
      ),
    );
  }
}

String _personKey(String name) => name.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');

// ========================================================== MONTHLY PAYSLIP

/// The MONTHLY PAYSLIP section: one month's salary list.
class MonthlyPayslipView extends StatefulWidget {
  const MonthlyPayslipView({
    super.key,
    required this.month,
    required this.all,
    required this.onRefresh,
  });
  final SalaryMonth month;
  final List<SalaryMonth> all;
  final Future<void> Function() onRefresh;

  @override
  State<MonthlyPayslipView> createState() => _MonthlyPayslipViewState();
}

class _MonthlyPayslipViewState extends State<MonthlyPayslipView> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final m = widget.month;
    final q = _search.text.trim().toUpperCase();
    final shown =
        m.rows.where((r) => q.isEmpty || r.name.toUpperCase().contains(q) || r.bank.toUpperCase().contains(q));

    final children = <Widget>[
      HeroAmount(
        label: 'Total salary',
        caption: '${plural(m.rows.length, 'person', 'people')} · '
            '${m.paidOn.isEmpty ? titleCase(m.title) : 'paid on ${m.paidOn}'}',
        value: m.totalSalary,
        icon: Icons.account_balance_outlined,
      ),
      const SizedBox(height: 8),
      StatRow([
        StatTile('Wages taken', fmtMoney(m.totalWages)),
        StatTile('Advance cut', fmtMoney(m.totalAdvance)),
        StatTile('To pay', fmtMoney(m.totalPay)),
      ]),
      const SizedBox(height: 12),
      SearchBox(
        hint: 'Search name or bank',
        controller: _search,
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 4),
    ];
    String? group;
    for (final r in shown) {
      if (r.group != group) {
        group = r.group;
        final inGroup = m.rows.where((x) => x.group == r.group);
        children.add(DateHeader(r.group.isEmpty ? 'Salary list' : titleCase(r.group),
            trailing: '${plural(inGroup.length, 'person', 'people')} · '
                '${fmtMoney(inGroup.fold<num>(0, (a, x) => a + (x.salary ?? 0)))}'));
      }
      children.add(_SalaryTile(row: r, onTap: () => _show(context, m, r)));
    }
    if (shown.isEmpty) {
      children.add(const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: Text('No one matches.')),
      ));
    }
    children.add(Padding(
      padding: const EdgeInsets.all(12),
      child: Text('Sheet "${m.sheetName}" · ${m.title}',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
    ));

    return RefreshIndicator(
      onRefresh: widget.onRefresh,
      child: ListView(padding: const EdgeInsets.fromLTRB(12, 8, 12, 24), children: children),
    );
  }

  void _show(BuildContext context, SalaryMonth m, SalaryRow r) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.85),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              children: [
                Text(r.name, style: Theme.of(ctx).textTheme.titleLarge),
                Text('${m.month.label} salary${r.group.isEmpty ? '' : ' · ${titleCase(r.group)}'}',
                    style: TextStyle(color: cs.onSurfaceVariant)),
                const SizedBox(height: 12),
                for (final (label, value) in [('S.No', r.sno), ...r.cells])
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                    decoration: BoxDecoration(
                      border: Border(bottom: BorderSide(color: cs.outlineVariant, width: 0.5)),
                    ),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      SizedBox(
                          width: 130,
                          child: Text(titleCase(label),
                              style: TextStyle(color: cs.onSurfaceVariant))),
                      Expanded(
                        child: Text(_cellText(label, value),
                            textAlign: TextAlign.right,
                            style: const TextStyle(fontWeight: FontWeight.w500)),
                      ),
                    ]),
                  ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  icon: const Icon(Icons.history),
                  label: const Text('All months of this person'),
                  onPressed: () {
                    Navigator.pop(ctx);
                    Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => PersonMonthsPage(name: r.name, months: widget.all)));
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Money columns get ₹; days, OT and text stay as they are.
String _cellText(String label, Object? v) {
  if (v == null || asText(v).isEmpty) return '-';
  final n = asNum(v);
  if (n == null) return asText(v);
  final l = label.toUpperCase();
  final plain = l.contains('DAY') || l == 'OT' || l.contains('S.NO');
  return plain ? fmtNum(n) : fmtMoney(n);
}

class _SalaryTile extends StatelessWidget {
  const _SalaryTile({required this.row, required this.onTap});
  final SalaryRow row;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final r = row;
    final meta = [
      if (r.perDay != null) '${fmtMoney(r.perDay)}/day',
      if (r.days != null) '${fmtNum(r.days)} days',
      if ((r.wages ?? 0) != 0) 'wages ${fmtMoney(r.wages)}',
    ].join(' · ');
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 3),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(r.name, style: const TextStyle(fontWeight: FontWeight.w500)),
                if (meta.isNotEmpty)
                  Text(meta, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
              ]),
            ),
            const SizedBox(width: 8),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(fmtMoney(r.salary), style: const TextStyle(fontWeight: FontWeight.w600)),
              Text('pay ${fmtMoney(r.pay)}',
                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
            ]),
          ]),
        ),
      ),
    );
  }
}

/// One person's salary in every month, newest first.
class PersonMonthsPage extends StatelessWidget {
  const PersonMonthsPage({super.key, required this.name, required this.months});
  final String name;
  final List<SalaryMonth> months;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final key = _personKey(name);
    final rows = <(SalaryMonth, SalaryRow)>[
      for (final m in months.reversed)
        for (final r in m.rows)
          if (_personKey(r.name) == key) (m, r),
    ];
    final total = rows.fold<num>(0, (a, r) => a + (r.$2.salary ?? 0));
    return Scaffold(
      appBar: AppBar(title: Text(name)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
        children: [
          StatRow([
            StatTile('Months', fmtNum(rows.length)),
            StatTile('Salary, all months', fmtMoney(total)),
          ]),
          const SizedBox(height: 8),
          for (final (m, r) in rows)
            Card(
              margin: const EdgeInsets.symmetric(vertical: 3),
              child: ListTile(
                title: Text(m.month.label),
                subtitle: Text(
                    '${fmtMoney(r.perDay)}/day · ${fmtNum(r.days)} days · '
                    'bal adv ${fmtMoney(r.balanceAdvance)}',
                    style: TextStyle(color: cs.onSurfaceVariant)),
                trailing: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(fmtMoney(r.salary), style: const TextStyle(fontWeight: FontWeight.w600)),
                    Text('pay ${fmtMoney(r.pay)}',
                        style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
