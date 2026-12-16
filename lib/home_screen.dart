import 'package:flutter/material.dart';

import 'common.dart';
import 'format.dart';
import 'jj_data.dart';

/// Icon and colour for each folder.
extension SectionLook on Section {
  IconData get icon => switch (this) {
        Section.weeklyPayslip => Icons.badge_outlined,
        Section.sales => Icons.trending_up,
        Section.purchase => Icons.shopping_cart_outlined,
        Section.product => Icons.category_outlined,
        Section.monthlyPayslip => Icons.account_balance_outlined,
        Section.ledger => Icons.account_balance_wallet_outlined,
      };

  Color get color => switch (this) {
        Section.weeklyPayslip => SectionColors.weekly,
        Section.sales => SectionColors.sales,
        Section.purchase => SectionColors.purchase,
        Section.product => SectionColors.product,
        Section.monthlyPayslip => SectionColors.monthly,
        Section.ledger => SectionColors.expense,
      };
}

/// The Home screen: one tile per folder for the chosen month.
class HomeView extends StatelessWidget {
  const HomeView({
    super.key,
    required this.data,
    required this.month,
    required this.onOpen,
    required this.onRefresh,
  });
  final AppData data;
  final YearMonth? month;
  final ValueChanged<Section> onOpen;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final s = data.salesFor(month), p = data.purchaseFor(month);
    final tiles = [for (final sec in Section.values) _tile(context, sec)];
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
        children: [
          for (var i = 0; i < tiles.length; i += 2)
            IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Expanded(child: tiles[i]),
                const SizedBox(width: 8),
                Expanded(child: i + 1 < tiles.length ? tiles[i + 1] : const SizedBox()),
              ]),
            ),
          if (s != null && p != null) ...[
            const SizedBox(height: 4),
            _Compare(sales: s.total, purchase: p.total),
          ],
          const SizedBox(height: 16),
          Text(
            'View only. The app reads the Excel files in your Google Drive and never '
            'changes them.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  Widget _tile(BuildContext context, Section sec) {
    final m = month;
    num? amount;
    String caption = '';
    final lines = <String>[];
    String? warning;
    switch (sec) {
      case Section.weeklyPayslip:
        final weeks = data.weeksFor(m);
        if (weeks.isNotEmpty) {
          amount = weeks.fold<num>(0, (a, w) => a + w.totalNet);
          caption = 'net salary';
          lines.add(plural(weeks.length, 'week'));
          lines.add('Latest: ${fmtDate(weeks.last.end)}');
        }
      case Section.sales:
        final x = data.salesFor(m);
        if (x != null) {
          amount = x.total;
          caption = 'with GST';
          lines.add(plural(x.invoices.length, 'invoice'));
          final top = x.byCustomer.firstOrNull;
          if (top != null) lines.add('Top: ${top.name}');
        }
      case Section.purchase:
        final x = data.purchaseFor(m);
        if (x != null) {
          amount = x.total;
          caption = 'with GST';
          lines.add(plural(x.bills.length, 'bill'));
          if (x.notAddingUp.isNotEmpty) warning = '${plural(x.notAddingUp.length, 'bill')} to check';
        }
      case Section.product:
        final x = data.productFor(m);
        if (x != null) {
          amount = x.total;
          caption = 'before GST';
          lines.add('Qty ${fmtNum(x.sumQty)}');
          final top = x.categories.firstOrNull;
          if (top != null) lines.add('Top: ${titleCase(top.name)}');
        }
      case Section.monthlyPayslip:
        final x = data.salaryFor(m);
        if (x != null) {
          amount = x.totalSalary;
          caption = 'total salary';
          lines.add(plural(x.rows.length, 'person', 'people'));
          if (x.paidOn.isNotEmpty) lines.add('Paid on ${x.paidOn}');
        }
      case Section.ledger:
        final x = data.ledgerFor(m);
        if (x != null) {
          amount = x.balance;
          caption = 'locker balance';
          lines.add('In ${fmtMoney(x.moneyIn)}');
          lines.add('Out ${fmtMoney(x.moneyOut)}');
        }
    }
    final latest = data.monthsOf(sec).lastOrNull;
    return _SectionTile(
      section: sec,
      amount: amount,
      caption: caption,
      lines: amount == null
          ? [
              !data.has(sec)
                  ? 'Not loaded yet'
                  : latest == null
                      ? 'No data yet'
                      : 'No data for this month. Latest: ${latest.short}',
            ]
          : lines,
      warning: warning,
      onTap: () => onOpen(sec),
    );
  }
}

class _SectionTile extends StatelessWidget {
  const _SectionTile({
    required this.section,
    required this.amount,
    required this.caption,
    required this.lines,
    required this.onTap,
    this.warning,
  });
  final Section section;
  final num? amount;
  final String caption;
  final List<String> lines;
  final VoidCallback onTap;
  final String? warning;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final c = section.color;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: c.withValues(alpha: 0.14),
                child: Icon(section.icon, size: 18, color: c),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(section.folder,
                    maxLines: 2,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              ),
            ]),
            const SizedBox(height: 10),
            if (amount != null) ...[
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(fmtMoney(amount),
                    style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: amount! < 0 ? cs.error : null)),
              ),
              Text(caption, style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
              const SizedBox(height: 6),
            ],
            for (final l in lines)
              Text(l,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
            if (warning != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Row(children: [
                  Icon(Icons.warning_amber, size: 13, color: cs.error),
                  const SizedBox(width: 3),
                  Flexible(
                    child: Text(warning!,
                        style: TextStyle(fontSize: 12, color: cs.error),
                        overflow: TextOverflow.ellipsis),
                  ),
                ]),
              ),
          ]),
        ),
      ),
    );
  }
}

/// Two bars: sales against purchases for the month.
class _Compare extends StatelessWidget {
  const _Compare({required this.sales, required this.purchase});
  final num sales;
  final num purchase;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final top = sales > purchase ? sales : purchase;
    Widget bar(String label, num v, Color c) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(children: [
            SizedBox(width: 72, child: Text(label, style: const TextStyle(fontSize: 13))),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: top == 0 ? 0 : (v / top).toDouble(),
                  minHeight: 10,
                  color: c,
                  backgroundColor: cs.surfaceContainerHighest,
                ),
              ),
            ),
            SizedBox(
              width: 110,
              child: Text(fmtMoney(v),
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            ),
          ]),
        );
    final diff = sales - purchase;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Sales and purchases (with GST)',
              style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
          const SizedBox(height: 4),
          bar('Sales', sales, SectionColors.sales),
          bar('Purchase', purchase, SectionColors.purchase),
          const SizedBox(height: 4),
          Text(
            diff >= 0
                ? 'Sales were ${fmtMoney(diff)} more than purchases.'
                : 'Purchases were ${fmtMoney(-diff)} more than sales.',
            style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
          ),
        ]),
      ),
    );
  }
}
