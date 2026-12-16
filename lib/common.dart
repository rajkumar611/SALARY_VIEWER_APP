import 'package:flutter/material.dart';

import 'format.dart';

const _inGreen = Color(0xFF2E7D32);
const _inGreenDark = Color(0xFF81C784);

Color moneyInColor(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark ? _inGreenDark : _inGreen;

/// Colours for the four sections, used on Home and in each tab.
class SectionColors {
  static const sales = Color(0xFF2E7D32);
  static const purchase = Color(0xFFE65100);
  static const product = Color(0xFF6A1B9A);
  static const expense = Color(0xFF00796B);
  static const weekly = Color(0xFF1565C0);
  static const monthly = Color(0xFFAD1457);
}

/// The big coloured number at the top of a section.
class HeroAmount extends StatelessWidget {
  const HeroAmount({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    this.caption,
  });
  final String label;
  final num value;
  final IconData icon;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: cs.primaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(children: [
        Icon(icon, color: cs.onPrimaryContainer),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: TextStyle(color: cs.onPrimaryContainer)),
            if (caption != null)
              Text(caption!,
                  style: TextStyle(
                      fontSize: 12, color: cs.onPrimaryContainer.withValues(alpha: 0.75))),
          ]),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(fmtMoney(value),
                style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                    color: value < 0 ? cs.error : cs.onPrimaryContainer)),
          ),
        ),
      ]),
    );
  }
}

/// A small grey box with a label and a value.
class StatTile extends StatelessWidget {
  const StatTile(this.label, this.value, {super.key, this.color, this.icon});
  final String label;
  final String value;
  final Color? color;
  final IconData? icon;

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
            if (icon != null) ...[
              Icon(icon, size: 14, color: color ?? cs.onSurfaceVariant),
              const SizedBox(width: 4),
            ],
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
            child: Text(value,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: color)),
          ),
        ],
      ),
    );
  }
}

/// A row of [StatTile]s with even widths.
class StatRow extends StatelessWidget {
  const StatRow(this.tiles, {super.key});
  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) => Row(children: [
        for (var i = 0; i < tiles.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(child: tiles[i]),
        ]
      ]);
}

/// A red line that points out something in the Excel file to check.
class WarningLine extends StatelessWidget {
  const WarningLine(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.warning_amber, size: 16, color: cs.error),
        const SizedBox(width: 6),
        Expanded(child: Text(text, style: TextStyle(color: cs.error, fontSize: 13))),
      ]),
    );
  }
}

class SearchBox extends StatelessWidget {
  const SearchBox({super.key, required this.hint, required this.controller, this.onChanged});
  final String hint;
  final TextEditingController controller;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) => TextField(
        controller: controller,
        decoration: InputDecoration(
          prefixIcon: const Icon(Icons.search),
          hintText: hint,
          border: const OutlineInputBorder(),
          isDense: true,
          suffixIcon: controller.text.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: () {
                    controller.clear();
                    onChanged?.call('');
                  },
                ),
        ),
        onChanged: onChanged,
      );
}

/// A date heading in a list, with an amount on the right.
class DateHeader extends StatelessWidget {
  const DateHeader(this.text, {super.key, this.trailing});
  final String text;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 14, 4, 2),
      child: Row(children: [
        Expanded(
          child: Text(text,
              style: Theme.of(context)
                  .textTheme
                  .titleSmall
                  ?.copyWith(color: cs.primary, fontWeight: FontWeight.bold)),
        ),
        if (trailing != null)
          Text(trailing!, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
      ]),
    );
  }
}

/// Shown when a folder has no data for the chosen month.
class NoFileForMonth extends StatelessWidget {
  const NoFileForMonth({
    super.key,
    required this.what,
    required this.month,
    this.error,
    this.latest,
    this.onJump,
  });
  final String what;
  final YearMonth? month;
  final String? error;

  /// The newest month this folder has, to offer a jump there.
  final YearMonth? latest;
  final ValueChanged<YearMonth>? onJump;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final l = latest;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(error == null ? Icons.event_busy : Icons.cloud_off, size: 48, color: cs.outline),
          const SizedBox(height: 12),
          Text(
            error ??
                'No $what data for ${month?.label ?? 'this month'} yet.\n'
                    'When the Excel file in the $what folder has it, pull down to refresh.',
            textAlign: TextAlign.center,
          ),
          if (error == null && l != null && onJump != null) ...[
            const SizedBox(height: 16),
            FilledButton.tonalIcon(
              onPressed: () => onJump!(l),
              icon: const Icon(Icons.event),
              label: Text('Show ${l.label}, the latest'),
            ),
          ],
        ]),
      ),
    );
  }
}

/// A small line under a section's summary that opens notes about the files.
class FileNotes extends StatelessWidget {
  const FileNotes(this.notes, {super.key});
  final List<String> notes;

  @override
  Widget build(BuildContext context) {
    if (notes.isEmpty) return const SizedBox.shrink();
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      onTap: () => showModalBottomSheet(
        context: context,
        showDragHandle: true,
        builder: (ctx) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            children: [
              Text('Notes about the Excel files', style: Theme.of(ctx).textTheme.titleMedium),
              const SizedBox(height: 4),
              Text('The app shows each week or month once. These were left out or need a look:',
                  style: TextStyle(color: cs.onSurfaceVariant)),
              const SizedBox(height: 8),
              for (final n in notes)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(Icons.info_outline, size: 18, color: cs.primary),
                    const SizedBox(width: 8),
                    Expanded(child: Text(n)),
                  ]),
                ),
            ],
          ),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(children: [
          Icon(Icons.info_outline, size: 16, color: cs.primary),
          const SizedBox(width: 6),
          Text('${plural(notes.length, 'note')} about the Excel files',
              style: TextStyle(color: cs.primary, fontSize: 13)),
        ]),
      ),
    );
  }
}

/// Bottom sheet listing label/value pairs: every column of one Excel row.
Future<void> showDetails(
  BuildContext context, {
  required String title,
  String? subtitle,
  required List<(String, String)> rows,
  Map<String, Color> colors = const {},
  Set<String> bold = const {},
  String? note,
}) {
  return showModalBottomSheet(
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
              Text(title, style: Theme.of(ctx).textTheme.titleLarge),
              if (subtitle != null) Text(subtitle, style: TextStyle(color: cs.onSurfaceVariant)),
              const SizedBox(height: 12),
              for (final (label, value) in rows)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                  decoration: BoxDecoration(
                    border: Border(bottom: BorderSide(color: cs.outlineVariant, width: 0.5)),
                  ),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    SizedBox(
                        width: 120,
                        child: Text(label, style: TextStyle(color: cs.onSurfaceVariant))),
                    Expanded(
                      child: Text(value.isEmpty ? '-' : value,
                          textAlign: TextAlign.right,
                          style: TextStyle(
                              color: colors[label],
                              fontWeight:
                                  bold.contains(label) ? FontWeight.bold : FontWeight.w500)),
                    ),
                  ]),
                ),
              if (note != null) WarningLine(note),
            ],
          ),
        ),
      );
    },
  );
}

/// A name with a share-of-total bar under it (customers, suppliers, categories).
class ShareTile extends StatelessWidget {
  const ShareTile({
    super.key,
    required this.title,
    required this.subtitle,
    required this.amount,
    required this.share,
    required this.color,
    this.onTap,
  });
  final String title;
  final String subtitle;
  final num amount;

  /// 0..1 of the biggest one.
  final double share;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 3),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Text(title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w500)),
              ),
              const SizedBox(width: 8),
              Text(fmtMoney(amount), style: const TextStyle(fontWeight: FontWeight.w600)),
            ]),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: share.clamp(0, 1),
                minHeight: 6,
                color: color,
                backgroundColor: cs.surfaceContainerHighest,
              ),
            ),
            const SizedBox(height: 4),
            Text(subtitle, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
          ]),
        ),
      ),
    );
  }
}

String plural(int n, String one, [String? many]) => '$n ${n == 1 ? one : (many ?? '${one}s')}';
