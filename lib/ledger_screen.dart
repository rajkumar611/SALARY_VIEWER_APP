import 'package:flutter/material.dart';

import 'format.dart';
import 'ledger.dart';

const _inGreen = Color(0xFF2E7D32);
const _inGreenDark = Color(0xFF81C784);

Color moneyInColor(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark ? _inGreenDark : _inGreen;

/// The Ledger tab: one month of the LEDGER DETAILS sheet at a time.
class LedgerView extends StatefulWidget {
  const LedgerView({
    super.key,
    required this.ledger,
    required this.index,
    required this.onIndex,
    required this.onRefresh,
  });
  final Ledger ledger;
  final int index;
  final ValueChanged<int> onIndex;
  final Future<void> Function() onRefresh;

  @override
  State<LedgerView> createState() => _LedgerViewState();
}

class _LedgerViewState extends State<LedgerView> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final months = widget.ledger.months;
    final m = months[widget.index];
    final cs = Theme.of(context).colorScheme;
    final green = moneyInColor(context);
    final q = _query.trim().toUpperCase();
    // Newest first.
    final shown = m.entries.reversed
        .where((e) =>
            q.isEmpty ||
            e.description.toUpperCase().contains(q) ||
            e.remark.toUpperCase().contains(q) ||
            e.dateText.contains(q))
        .toList();
    final diff = m.lockerBalance == null ? 0 : m.lockerBalance! - (m.moneyIn - m.moneyOut);

    final children = <Widget>[
      Row(children: [
        IconButton(
          tooltip: 'Older month',
          onPressed: widget.index > 0 ? () => widget.onIndex(widget.index - 1) : null,
          icon: const Icon(Icons.chevron_left),
        ),
        Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => _pickMonth(context),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(children: [
                Text(m.label,
                    style: Theme.of(context).textTheme.titleMedium,
                    textAlign: TextAlign.center),
                Text('${m.entries.length} entries',
                    style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
                    textAlign: TextAlign.center),
              ]),
            ),
          ),
        ),
        IconButton(
          tooltip: 'Newer month',
          onPressed: widget.index < months.length - 1
              ? () => widget.onIndex(widget.index + 1)
              : null,
          icon: const Icon(Icons.chevron_right),
        ),
      ]),
      const SizedBox(height: 8),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: cs.primaryContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(children: [
          Icon(Icons.lock_outline, color: cs.onPrimaryContainer),
          const SizedBox(width: 12),
          Expanded(
            child: Text('Locker balance',
                style: TextStyle(color: cs.onPrimaryContainer)),
          ),
          Text(fmtMoney(m.balance),
              style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                  color: m.balance < 0 ? cs.error : cs.onPrimaryContainer)),
        ]),
      ),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(child: _Amount('Money in (credit)', m.moneyIn, green, Icons.south_west)),
        const SizedBox(width: 8),
        Expanded(child: _Amount('Money out (debit)', m.moneyOut, cs.error, Icons.north_east)),
      ]),
      if (diff.abs() > 0.01)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(children: [
            Icon(Icons.warning_amber, size: 16, color: cs.error),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'Excel shows a locker balance of ${fmtMoney(m.lockerBalance)}, but '
                'money in minus money out is ${fmtMoney(m.moneyIn - m.moneyOut)}.',
                style: TextStyle(color: cs.error, fontSize: 13),
              ),
            ),
          ]),
        ),
      const SizedBox(height: 12),
      TextField(
        decoration: const InputDecoration(
          prefixIcon: Icon(Icons.search),
          hintText: 'Search description or name',
          border: OutlineInputBorder(),
          isDense: true,
        ),
        onChanged: (v) => setState(() => _query = v),
      ),
      const SizedBox(height: 4),
    ];

    String? lastDate;
    for (final e in shown) {
      if (e.dateText != lastDate) {
        lastDate = e.dateText;
        final sameDay = shown.where((x) => x.dateText == e.dateText);
        final dayIn = sameDay.fold<num>(0, (a, x) => a + (x.credit ?? 0));
        final dayOut = sameDay.fold<num>(0, (a, x) => a + (x.debit ?? 0));
        children.add(Padding(
          padding: const EdgeInsets.fromLTRB(4, 14, 4, 2),
          child: Row(children: [
            Expanded(
              child: Text(
                [e.dateText, if (e.day.isNotEmpty) titleCase(e.day)].join(' · '),
                style: Theme.of(context)
                    .textTheme
                    .titleSmall
                    ?.copyWith(color: cs.primary, fontWeight: FontWeight.bold),
              ),
            ),
            if (dayIn > 0)
              Text('+${fmtMoney(dayIn)}  ', style: TextStyle(color: green, fontSize: 12)),
            if (dayOut > 0)
              Text('−${fmtMoney(dayOut)}', style: TextStyle(color: cs.error, fontSize: 12)),
          ]),
        ));
      }
      children.add(LedgerEntryTile(entry: e, onTap: () => showLedgerEntry(context, m, e)));
    }
    if (shown.isEmpty) {
      children.add(const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: Text('No entry matches.')),
      ));
    }

    return RefreshIndicator(
      onRefresh: widget.onRefresh,
      child: ListView(padding: const EdgeInsets.fromLTRB(12, 8, 12, 24), children: children),
    );
  }

  Future<void> _pickMonth(BuildContext context) async {
    final months = widget.ledger.months;
    final picked = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => ListView(
        children: [
          for (var i = months.length - 1; i >= 0; i--)
            ListTile(
              selected: i == widget.index,
              title: Text(months[i].label),
              subtitle: Text('${months[i].entries.length} entries'),
              trailing: Text(fmtMoney(months[i].balance)),
              onTap: () => Navigator.pop(ctx, i),
            ),
        ],
      ),
    );
    if (picked != null) widget.onIndex(picked);
  }
}

class _Amount extends StatelessWidget {
  const _Amount(this.label, this.value, this.color, this.icon);
  final String label;
  final num value;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 4),
            Expanded(
              child: Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
            ),
          ]),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(fmtMoney(value),
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: color)),
          ),
        ],
      ),
    );
  }
}

class LedgerEntryTile extends StatelessWidget {
  const LedgerEntryTile({super.key, required this.entry, required this.onTap});
  final LedgerEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final green = moneyInColor(context);
    final e = entry;
    final isIn = (e.credit ?? 0) != 0;
    final isOut = (e.debit ?? 0) != 0;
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
              backgroundColor: (isIn ? green : cs.error).withValues(alpha: 0.12),
              child: Icon(isIn ? Icons.south_west : Icons.north_east,
                  size: 16, color: isIn ? green : cs.error),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(e.description.isEmpty ? '-' : e.description,
                    style: const TextStyle(fontWeight: FontWeight.w500)),
                if (e.remark.isNotEmpty)
                  Text(titleCase(e.remark),
                      style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
              ]),
            ),
            const SizedBox(width: 8),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              if (isIn)
                Text('+${fmtMoney(e.credit)}',
                    style: TextStyle(fontWeight: FontWeight.w600, color: green)),
              if (isOut)
                Text('−${fmtMoney(e.debit)}',
                    style: TextStyle(fontWeight: FontWeight.w600, color: cs.error)),
              if (!isIn && !isOut) Text('-', style: TextStyle(color: cs.outline)),
              Text('Bal ${fmtMoney(e.balance)}',
                  style: TextStyle(
                      fontSize: 12,
                      color: e.balance < 0 ? cs.error : cs.onSurfaceVariant)),
            ]),
          ]),
        ),
      ),
    );
  }
}

/// Bottom sheet with every column of one ledger line.
Future<void> showLedgerEntry(BuildContext context, LedgerMonth m, LedgerEntry e) {
  return showModalBottomSheet(
    context: context,
    showDragHandle: true,
    builder: (ctx) {
      final cs = Theme.of(ctx).colorScheme;
      Widget row(String label, String value, {Color? color, bool bold = false}) => Container(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: cs.outlineVariant, width: 0.5)),
            ),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(
                  width: 110,
                  child: Text(label, style: TextStyle(color: cs.onSurfaceVariant))),
              Expanded(
                child: Text(value,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                        color: color,
                        fontWeight: bold ? FontWeight.bold : FontWeight.w500)),
              ),
            ]),
          );
      return SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            Text(e.description.isEmpty ? '-' : e.description,
                style: Theme.of(ctx).textTheme.titleLarge),
            Text(m.label, style: TextStyle(color: cs.onSurfaceVariant)),
            const SizedBox(height: 12),
            row('S.No', fmtCell(e.sno)),
            row('Date', e.dateText.isEmpty ? '-' : e.dateText),
            row('Day', e.day.isEmpty ? '-' : titleCase(e.day)),
            row('Debit (out)', fmtMoney(e.debit),
                color: e.debit == null ? null : cs.error, bold: e.debit != null),
            row('Credit (in)', fmtMoney(e.credit),
                color: e.credit == null ? null : moneyInColor(ctx), bold: e.credit != null),
            row('Carry forward', fmtMoney(e.balance),
                color: e.balance < 0 ? cs.error : null, bold: true),
            if (!e.balanceFromSheet)
              Padding(
                padding: const EdgeInsets.only(top: 4, left: 4),
                child: Text('Worked out by the app: not filled in the sheet.',
                    style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
              ),
            row('Remark', e.remark.isEmpty ? '-' : titleCase(e.remark)),
          ],
        ),
      );
    },
  );
}
