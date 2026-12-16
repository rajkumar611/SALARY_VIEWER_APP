import 'package:flutter/material.dart';

import 'common.dart';
import 'format.dart';
import 'ledger.dart';
import 'registers.dart';

/// The Home tab: one card per folder for the chosen month.
class HomeView extends StatelessWidget {
  const HomeView({
    super.key,
    required this.month,
    required this.sales,
    required this.purchase,
    required this.product,
    required this.expense,
    required this.onOpen,
    required this.onRefresh,
  });
  final YearMonth? month;
  final SalesMonth? sales;
  final PurchaseMonth? purchase;
  final ProductMonth? product;
  final LedgerMonth? expense;

  /// Opens tab 1 Sales, 2 Purchase, 3 Product, 4 Expense.
  final ValueChanged<int> onOpen;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final s = sales, p = purchase, pr = product, e = expense;
    final green = moneyInColor(context);
    final cs = Theme.of(context).colorScheme;
    final topCustomer = s?.byCustomer.firstOrNull;
    final topSupplier = p?.bySupplier.firstOrNull;
    final topCat = pr?.categories.firstOrNull;

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
        children: [
          _SectionCard(
            title: 'Sales',
            icon: Icons.trending_up,
            color: SectionColors.sales,
            onTap: () => onOpen(1),
            amount: s?.total,
            amountLabel: 'with GST',
            missing: s == null,
            lines: s == null
                ? const []
                : [
                    '${plural(s.invoices.length, 'invoice')} · Qty ${fmtNum(s.sumQty)}',
                    'Taxable ${fmtMoney(s.subtotal)} · GST ${fmtMoney(s.tax)}',
                    if (topCustomer != null)
                      'Top customer: ${topCustomer.name} (${fmtMoney(topCustomer.amount)})',
                  ],
          ),
          _SectionCard(
            title: 'Purchase',
            icon: Icons.shopping_cart_outlined,
            color: SectionColors.purchase,
            onTap: () => onOpen(2),
            amount: p?.total,
            amountLabel: 'with GST',
            missing: p == null,
            warning: p == null || p.notAddingUp.isEmpty
                ? null
                : '${plural(p.notAddingUp.length, 'bill')} to check',
            lines: p == null
                ? const []
                : [
                    '${plural(p.bills.length, 'bill')} from '
                        '${plural(p.bySupplier.length, 'supplier')}',
                    'Sub total ${fmtMoney(p.subtotal)} · GST ${fmtMoney(p.tax)}',
                    if (topSupplier != null)
                      'Top supplier: ${titleCase(topSupplier.name)} '
                          '(${fmtMoney(topSupplier.amount)})',
                  ],
          ),
          _SectionCard(
            title: 'Product',
            icon: Icons.category_outlined,
            color: SectionColors.product,
            onTap: () => onOpen(3),
            amount: pr?.total,
            amountLabel: 'before GST',
            missing: pr == null,
            lines: pr == null
                ? const []
                : [
                    '${plural(pr.lines.length, 'product line')} · Qty ${fmtNum(pr.sumQty)}',
                    if (topCat != null)
                      'Top category: ${titleCase(topCat.name)} (${fmtMoney(topCat.amount)})',
                  ],
          ),
          _SectionCard(
            title: 'Expense',
            icon: Icons.account_balance_wallet_outlined,
            color: SectionColors.expense,
            onTap: () => onOpen(4),
            amount: e?.balance,
            amountLabel: 'locker balance',
            missing: e == null,
            lines: const [],
            extra: e == null
                ? null
                : Row(children: [
                    Icon(Icons.south_west, size: 14, color: green),
                    const SizedBox(width: 4),
                    Text('In ${fmtMoney(e.moneyIn)}', style: TextStyle(color: green)),
                    const SizedBox(width: 16),
                    Icon(Icons.north_east, size: 14, color: cs.error),
                    const SizedBox(width: 4),
                    Text('Out ${fmtMoney(e.moneyOut)}', style: TextStyle(color: cs.error)),
                  ]),
          ),
          if (s != null && p != null) ...[
            const SizedBox(height: 8),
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
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.icon,
    required this.color,
    required this.onTap,
    required this.amount,
    required this.amountLabel,
    required this.missing,
    required this.lines,
    this.extra,
    this.warning,
  });
  final String title;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final num? amount;
  final String amountLabel;
  final bool missing;
  final List<String> lines;
  final Widget? extra;
  final String? warning;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 5),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: color.withValues(alpha: 0.14),
                child: Icon(icon, size: 20, color: color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(title,
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w600)),
              ),
              if (!missing)
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(fmtMoney(amount),
                      style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: (amount ?? 0) < 0 ? cs.error : null)),
                  Text(amountLabel,
                      style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
                ]),
              Icon(Icons.chevron_right, color: cs.outline),
            ]),
            if (missing)
              Padding(
                padding: const EdgeInsets.only(left: 48, top: 4),
                child: Text('No file for this month yet',
                    style: TextStyle(color: cs.onSurfaceVariant)),
              ),
            if (lines.isNotEmpty || extra != null || warning != null)
              Padding(
                padding: const EdgeInsets.only(left: 48, top: 6),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (final l in lines)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Text(l,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
                    ),
                  ?extra,
                  if (warning != null)
                    Row(children: [
                      Icon(Icons.warning_amber, size: 14, color: cs.error),
                      const SizedBox(width: 4),
                      Text(warning!, style: TextStyle(fontSize: 13, color: cs.error)),
                    ]),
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
      margin: const EdgeInsets.symmetric(vertical: 5),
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
