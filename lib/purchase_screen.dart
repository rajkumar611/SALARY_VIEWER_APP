import 'package:flutter/material.dart';

import 'common.dart';
import 'format.dart';
import 'registers.dart';

/// The Purchase tab: one month's purchase bills.
class PurchaseView extends StatefulWidget {
  const PurchaseView({super.key, required this.month, required this.onRefresh});
  final PurchaseMonth month;
  final Future<void> Function() onRefresh;

  @override
  State<PurchaseView> createState() => _PurchaseViewState();
}

class _PurchaseViewState extends State<PurchaseView> {
  final _search = TextEditingController();
  bool _bySupplier = false;
  bool _onlyCheck = false;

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
    final check = m.notAddingUp;
    final shown = m.bills
        .where((b) =>
            (!_onlyCheck || !b.addsUp) &&
            (q.isEmpty ||
                b.supplier.toUpperCase().contains(q) ||
                b.invoiceNo.toUpperCase().contains(q) ||
                b.hsn.contains(q) ||
                b.dateText.contains(q)))
        .toList();

    final children = <Widget>[
      HeroAmount(
        label: 'Total purchases',
        caption: '${plural(m.bills.length, 'bill')} · '
            '${plural(m.bySupplier.length, 'supplier')} · with GST',
        value: m.total,
        icon: Icons.shopping_cart_outlined,
      ),
      const SizedBox(height: 8),
      StatRow([
        StatTile('Sub total', fmtMoney(m.subtotal)),
        StatTile('GST', fmtMoney(m.tax)),
      ]),
      if (m.totalGap.abs() > 1)
        WarningLine('The Excel TOTAL row says ${fmtMoney(m.sheetTotal)}, but the bills add '
            'up to ${fmtMoney(m.sumTotal)}.'),
      if (check.isNotEmpty)
        InkWell(
          onTap: () => setState(() {
            _onlyCheck = !_onlyCheck;
            _bySupplier = false;
          }),
          child: WarningLine(
              '${plural(check.length, 'bill')} where sub total + GST is not the total. '
              '${_onlyCheck ? 'Tap to show all bills.' : 'Tap to see them.'}'),
        ),
      const SizedBox(height: 12),
      SegmentedButton<bool>(
        segments: const [
          ButtonSegment(value: false, label: Text('Bills'), icon: Icon(Icons.receipt_long)),
          ButtonSegment(value: true, label: Text('Suppliers'), icon: Icon(Icons.local_shipping)),
        ],
        selected: {_bySupplier},
        onSelectionChanged: (s) => setState(() => _bySupplier = s.first),
      ),
      const SizedBox(height: 8),
    ];

    if (_bySupplier) {
      final parties = m.bySupplier;
      final top = parties.isEmpty ? 1 : parties.first.amount;
      for (final p in parties) {
        children.add(ShareTile(
          title: p.name,
          subtitle: '${plural(p.count, 'bill')} · '
              '${m.total == 0 ? 0 : (p.amount * 100 / m.total).round()}% of purchases',
          amount: p.amount,
          share: top == 0 ? 0 : (p.amount / top).toDouble(),
          color: SectionColors.purchase,
          onTap: () => setState(() {
            _search.text = p.name;
            _bySupplier = false;
            _onlyCheck = false;
          }),
        ));
      }
    } else {
      children.add(SearchBox(
        hint: 'Search supplier, bill no or HSN',
        controller: _search,
        onChanged: (_) => setState(() {}),
      ));
      String? lastDate;
      for (final b in shown) {
        if (b.dateText != lastDate) {
          lastDate = b.dateText;
          final day = shown.where((x) => x.dateText == b.dateText);
          final sum = day.fold<num>(0, (a, x) => a + (x.total ?? 0));
          children.add(DateHeader(
              b.date == null ? 'Date to check: ${b.dateText}' : b.dateText,
              trailing: '${plural(day.length, 'bill')} · ${fmtMoney(sum)}'));
        }
        children.add(_BillTile(bill: b, onTap: () => _show(context, b)));
      }
      if (shown.isEmpty) {
        children.add(const Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: Text('No bill matches.')),
        ));
      } else if (q.isNotEmpty) {
        children.add(Padding(
          padding: const EdgeInsets.all(12),
          child: Text(
            '${plural(shown.length, 'bill')} · '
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

  void _show(BuildContext context, PurchaseBill b) {
    showDetails(
      context,
      title: b.supplier,
      subtitle: 'Bill ${b.invoiceNo} · ${b.dateText}',
      rows: [
        ('S.No', b.sno),
        ('Supplier', b.supplier),
        ('GSTIN', b.gstin),
        ('Bill no', b.invoiceNo),
        ('Date', b.dateText),
        ('HSN code', b.hsn),
        ('Sub total', fmtMoney(b.subtotal)),
        ('GST rate', b.taxRateText),
        ('GST', fmtMoney(b.tax)),
        ('Total', fmtMoney(b.total)),
      ],
      bold: const {'Total'},
      note: b.addsUp
          ? (b.date == null ? 'The date in Excel looks wrong: "${b.dateText}".' : null)
          : 'Sub total + GST is ${fmtMoney((b.subtotal ?? 0) + (b.tax ?? 0))}, '
              'but the Total column says ${fmtMoney(b.total)}. Check this row in Excel.',
    );
  }
}

class _BillTile extends StatelessWidget {
  const _BillTile({required this.bill, required this.onTap});
  final PurchaseBill bill;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final b = bill;
    final meta = ['Bill ${b.invoiceNo}', 'GST ${b.taxRateText}'].join(' · ');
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
              backgroundColor: SectionColors.purchase.withValues(alpha: 0.12),
              child: const Icon(Icons.inventory_2_outlined,
                  size: 16, color: SectionColors.purchase),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(b.supplier,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w500)),
                Text(meta, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
              ]),
            ),
            const SizedBox(width: 8),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(fmtMoney(b.total), style: const TextStyle(fontWeight: FontWeight.w600)),
              if (!b.addsUp)
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.warning_amber, size: 12, color: cs.error),
                  const SizedBox(width: 2),
                  Text('Check', style: TextStyle(fontSize: 12, color: cs.error)),
                ]),
            ]),
          ]),
        ),
      ),
    );
  }
}
