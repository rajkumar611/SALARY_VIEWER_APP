import 'package:flutter/material.dart';

import 'common.dart';
import 'format.dart';
import 'registers.dart';

/// The Product tab: what was sold in the month, grouped by category.
class ProductView extends StatefulWidget {
  const ProductView({super.key, required this.month, required this.onRefresh});
  final ProductMonth month;
  final Future<void> Function() onRefresh;

  @override
  State<ProductView> createState() => _ProductViewState();
}

class _ProductViewState extends State<ProductView> {
  final _search = TextEditingController();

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
    final cats = m.categories;
    final top = cats.isEmpty ? 1 : cats.first.amount;

    final children = <Widget>[
      HeroAmount(
        label: 'Products sold',
        caption: '${plural(m.lines.length, 'line')} · before GST',
        value: m.total,
        icon: Icons.category_outlined,
      ),
      const SizedBox(height: 8),
      StatRow([
        StatTile('Quantity', fmtNum(m.sumQty)),
        StatTile('Categories', fmtNum(cats.length)),
        StatTile('Top category', cats.isEmpty ? '-' : titleCase(cats.first.name)),
      ]),
      if (m.totalGap.abs() > 1)
        WarningLine('The Excel Total row says ${fmtMoney(m.sheetTotal)}, but the lines add '
            'up to ${fmtMoney(m.sumAmount)}.'),
      const SizedBox(height: 12),
      SearchBox(
        hint: 'Search product, size or category',
        controller: _search,
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 4),
    ];

    if (q.isEmpty) {
      for (final c in cats) {
        children.add(Card(
          margin: const EdgeInsets.symmetric(vertical: 3),
          clipBehavior: Clip.antiAlias,
          child: ExpansionTile(
            shape: const Border(),
            title: Row(children: [
              Expanded(
                child: Text(titleCase(c.name),
                    style: const TextStyle(fontWeight: FontWeight.w500)),
              ),
              Text(fmtMoney(c.amount), style: const TextStyle(fontWeight: FontWeight.w600)),
            ]),
            subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: top == 0 ? 0 : (c.amount / top).toDouble().clamp(0, 1),
                  minHeight: 6,
                  color: SectionColors.product,
                  backgroundColor: cs.surfaceContainerHighest,
                ),
              ),
              const SizedBox(height: 4),
              Text('${plural(c.lines.length, 'product')} · Qty ${fmtNum(c.qty)}',
                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
            ]),
            children: [
              for (final l in c.lines) _LineTile(line: l, onTap: () => _show(context, l)),
            ],
          ),
        ));
      }
    } else {
      final shown = m.lines
          .where((l) =>
              l.name.toUpperCase().contains(q) ||
              l.size.toUpperCase().contains(q) ||
              l.category.toUpperCase().contains(q))
          .toList()
        ..sort((a, b) => (b.amount ?? 0).compareTo(a.amount ?? 0));
      for (final l in shown) {
        children.add(Card(
          margin: const EdgeInsets.symmetric(vertical: 3),
          child: _LineTile(line: l, showCategory: true, onTap: () => _show(context, l)),
        ));
      }
      children.add(Padding(
        padding: const EdgeInsets.all(12),
        child: Text(
          shown.isEmpty
              ? 'No product matches.'
              : '${plural(shown.length, 'line')} · Qty '
                  '${fmtNum(shown.fold<num>(0, (a, x) => a + (x.qty ?? 0)))} · '
                  '${fmtMoney(shown.fold<num>(0, (a, x) => a + (x.amount ?? 0)))}',
          textAlign: TextAlign.center,
          style: TextStyle(color: cs.onSurfaceVariant),
        ),
      ));
    }

    return RefreshIndicator(
      onRefresh: widget.onRefresh,
      child: ListView(padding: const EdgeInsets.fromLTRB(12, 8, 12, 24), children: children),
    );
  }

  void _show(BuildContext context, ProductLine l) {
    showDetails(
      context,
      title: l.name,
      subtitle: titleCase(l.category),
      rows: [
        ('Id', l.id),
        ('Item size', l.size),
        ('Product', l.name),
        ('Category', l.category),
        ('Quantity', fmtNum(l.qty)),
        ('Item price', fmtMoney(l.price)),
        ('Sub total', fmtMoney(l.amount)),
      ],
      bold: const {'Sub total'},
    );
  }
}

class _LineTile extends StatelessWidget {
  const _LineTile({required this.line, required this.onTap, this.showCategory = false});
  final ProductLine line;
  final VoidCallback onTap;
  final bool showCategory;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final l = line;
    final meta = [
      if (showCategory) titleCase(l.category),
      if (l.size.isNotEmpty) l.size,
      '${fmtNum(l.qty)} × ${fmtMoney(l.price)}',
    ].join(' · ');
    return ListTile(
      dense: true,
      onTap: onTap,
      title: Text(l.name, style: const TextStyle(fontWeight: FontWeight.w500)),
      subtitle: Text(meta, style: TextStyle(color: cs.onSurfaceVariant)),
      trailing: Text(fmtMoney(l.amount), style: const TextStyle(fontWeight: FontWeight.w600)),
    );
  }
}
