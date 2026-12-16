import 'package:flutter/material.dart';

import 'common.dart';
import 'format.dart';
import 'registers.dart';

/// The Sales tab: one month's Sales Register.
class SalesView extends StatefulWidget {
  const SalesView({super.key, required this.month, required this.onRefresh});
  final SalesMonth month;
  final Future<void> Function() onRefresh;

  @override
  State<SalesView> createState() => _SalesViewState();
}

class _SalesViewState extends State<SalesView> {
  final _search = TextEditingController();
  bool _byCustomer = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.month;
    final cs = Theme.of(context).colorScheme;
    final q = _search.text.trim().toUpperCase();
    final shown = m.invoices
        .where((i) =>
            q.isEmpty ||
            i.customer.toUpperCase().contains(q) ||
            i.customerCode.contains(q) ||
            i.invoiceNo.toUpperCase().contains(q) ||
            i.refNo.toUpperCase().contains(q) ||
            i.dateText.contains(q))
        .toList();

    final children = <Widget>[
      HeroAmount(
        label: 'Total sales',
        caption: '${plural(m.invoices.length, 'invoice')} · with GST',
        value: m.total,
        icon: Icons.trending_up,
      ),
      const SizedBox(height: 8),
      StatRow([
        StatTile('Taxable value', fmtMoney(m.subtotal)),
        StatTile('GST', fmtMoney(m.tax)),
        StatTile('Quantity', fmtNum(m.sumQty)),
      ]),
      if (m.totalGap.abs() > 1)
        WarningLine('The Excel Total row says ${fmtMoney(m.sheetTotal)}, but the invoices add '
            'up to ${fmtMoney(m.sumTotal)}.'),
      const SizedBox(height: 12),
      SegmentedButton<bool>(
        segments: const [
          ButtonSegment(value: false, label: Text('Invoices'), icon: Icon(Icons.receipt_long)),
          ButtonSegment(value: true, label: Text('Customers'), icon: Icon(Icons.storefront)),
        ],
        selected: {_byCustomer},
        onSelectionChanged: (s) => setState(() => _byCustomer = s.first),
      ),
      const SizedBox(height: 8),
    ];

    if (_byCustomer) {
      final parties = m.byCustomer;
      final top = parties.isEmpty ? 1 : parties.first.amount;
      for (final p in parties) {
        children.add(ShareTile(
          title: p.name,
          subtitle: '${plural(p.count, 'invoice')} · '
              '${m.total == 0 ? 0 : (p.amount * 100 / m.total).round()}% of sales',
          amount: p.amount,
          share: top == 0 ? 0 : (p.amount / top).toDouble(),
          color: SectionColors.sales,
          onTap: () => setState(() {
            _search.text = p.name;
            _byCustomer = false;
          }),
        ));
      }
    } else {
      children.add(SearchBox(
        hint: 'Search customer, invoice or ref no',
        controller: _search,
        onChanged: (_) => setState(() {}),
      ));
      String? lastDate;
      for (final i in shown) {
        if (i.dateText != lastDate) {
          lastDate = i.dateText;
          final day = shown.where((x) => x.dateText == i.dateText);
          final sum = day.fold<num>(0, (a, x) => a + (x.total ?? 0));
          children.add(DateHeader(i.dateText.isEmpty ? 'No date' : i.dateText,
              trailing: '${plural(day.length, 'invoice')} · ${fmtMoney(sum)}'));
        }
        children.add(_InvoiceTile(invoice: i, onTap: () => _show(context, m, i)));
      }
      if (shown.isEmpty) {
        children.add(const Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: Text('No invoice matches.')),
        ));
      } else if (q.isNotEmpty) {
        children.add(Padding(
          padding: const EdgeInsets.all(12),
          child: Text(
            '${plural(shown.length, 'invoice')} · '
            '${fmtMoney(shown.fold<num>(0, (a, x) => a + (x.total ?? 0)))}',
            textAlign: TextAlign.center,
            style: TextStyle(color: cs.onSurfaceVariant),
          ),
        ));
      }
    }

    return RefreshIndicator(
      onRefresh: widget.onRefresh,
      child: ListView(padding: const EdgeInsets.fromLTRB(12, 8, 12, 24), children: children),
    );
  }

  void _show(BuildContext context, SalesMonth m, SalesInvoice i) {
    showDetails(
      context,
      title: i.customer,
      subtitle: 'Invoice ${i.invoiceNo} · ${i.dateText}',
      rows: [
        ('S.No', i.sno),
        ('Invoice no', i.invoiceNo),
        ('Date', i.dateText),
        ('Customer code', i.customerCode),
        ('GSTIN', i.gstin),
        ('Boxes', i.boxes),
        ('Quantity', fmtNum(i.qty)),
        ('Ref no', i.refNo),
        ('Taxable value', fmtMoney(i.subtotal)),
        if (i.cgst != null) ('CGST', fmtMoney(i.cgst)),
        if (i.sgst != null) ('SGST', fmtMoney(i.sgst)),
        if (i.igst != null) ('IGST', fmtMoney(i.igst)),
        ('GST', fmtMoney(i.tax)),
        ('Total', fmtMoney(i.total)),
      ],
      bold: const {'Total'},
    );
  }
}

class _InvoiceTile extends StatelessWidget {
  const _InvoiceTile({required this.invoice, required this.onTap});
  final SalesInvoice invoice;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final i = invoice;
    final meta = [
      i.invoiceNo,
      if (i.qty != null) 'Qty ${fmtNum(i.qty)}',
      if (i.boxes.isNotEmpty) titleCase(i.boxes),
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
              backgroundColor: SectionColors.sales.withValues(alpha: 0.12),
              child: Text(
                i.customerCode.isEmpty ? '?' : i.customerCode.substring(0, 1),
                style: const TextStyle(
                    color: SectionColors.sales, fontWeight: FontWeight.bold, fontSize: 13),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(i.customer,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w500)),
                Text(meta, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
              ]),
            ),
            const SizedBox(width: 8),
            Text(fmtMoney(i.total), style: const TextStyle(fontWeight: FontWeight.w600)),
          ]),
        ),
      ),
    );
  }
}
