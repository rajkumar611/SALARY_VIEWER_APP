import 'data_service.dart';
import 'format.dart';
import 'ledger.dart';
import 'payslips.dart';
import 'registers.dart';

/// The six sub folders of "MOBILE APP - J.J GLOBAL". The app's menu uses the
/// folder names exactly, in the same order as in Google Drive.
enum Section {
  weeklyPayslip('WEEKLY PAYSLIP'),
  sales('SALES'),
  purchase('PURCHASE'),
  product('PRODUCT'),
  monthlyPayslip('MONTHLY PAYSLIP'),
  ledger('LEDGER DETAILS');

  const Section(this.folder);
  final String folder;
}

/// The companies in "MOBILE APP - J.J GLOBAL". Each has its own Drive folder
/// holding the six sub folders.
enum Company {
  jj('JJ Enterprises', 'JJ ENTERPRISES'),
  royal('Royal Enterprises', 'ROYAL ENTERPRISES');

  const Company(this.label, this.folder);
  final String label;
  final String folder;
}

/// Everything read from the six folders, with each week and month kept once.
class AppData {
  final Map<Section, LoadedFolder> folders = {};

  List<SalesMonth> sales = const [];
  List<PurchaseMonth> purchase = const [];
  List<ProductMonth> product = const [];
  List<PayWeek> weeks = const [];
  List<SalaryMonth> salaryMonths = const [];
  List<LedgerMonth> ledgerMonths = const [];

  /// Per section: files that could not be read, and repeats that were left out.
  final Map<Section, List<String>> notes = {};

  bool get hasAny => folders.isNotEmpty;

  /// True when there is something to show: a month of data or an Excel file.
  bool get hasFiles => months.isNotEmpty || folders.values.any((f) => f.files.isNotEmpty);
  bool has(Section s) => folders.containsKey(s);

  void set(Section s, LoadedFolder f) {
    folders[s] = f;
    _build(s);
  }

  // ---------------------------------------------------------------- lookup

  SalesMonth? salesFor(YearMonth? m) => sales.where((x) => x.month == m).firstOrNull;
  PurchaseMonth? purchaseFor(YearMonth? m) => purchase.where((x) => x.month == m).firstOrNull;
  ProductMonth? productFor(YearMonth? m) => product.where((x) => x.month == m).firstOrNull;
  List<PayWeek> weeksFor(YearMonth? m) => weeks.where((w) => w.month == m).toList();
  SalaryMonth? salaryFor(YearMonth? m) => salaryMonths.where((x) => x.month == m).firstOrNull;
  LedgerMonth? ledgerFor(YearMonth? m) => ledgerMonths.where((x) => x.yearMonth == m).firstOrNull;

  bool hasMonth(Section s, YearMonth m) => switch (s) {
        Section.weeklyPayslip => weeks.any((w) => w.month == m),
        Section.sales => salesFor(m) != null,
        Section.purchase => purchaseFor(m) != null,
        Section.product => productFor(m) != null,
        Section.monthlyPayslip => salaryFor(m) != null,
        Section.ledger => ledgerFor(m) != null,
      };

  /// Months that section has data for, oldest first.
  List<YearMonth> monthsOf(Section s) {
    final list = switch (s) {
      Section.weeklyPayslip => weeks.map((w) => w.month),
      Section.sales => sales.map((x) => x.month),
      Section.purchase => purchase.map((x) => x.month),
      Section.product => product.map((x) => x.month),
      Section.monthlyPayslip => salaryMonths.map((x) => x.month),
      Section.ledger => ledgerMonths.map((x) => x.yearMonth),
    };
    return list.whereType<YearMonth>().toSet().toList()..sort();
  }

  /// Every month any folder has, oldest first.
  List<YearMonth> get months =>
      {for (final s in Section.values) ...monthsOf(s)}.toList()..sort();

  /// The month to open first: the latest month of the business files
  /// (sales, purchase, product, weekly payslip), else the latest of any.
  YearMonth? get defaultMonth {
    final main = {
      for (final s in [Section.sales, Section.purchase, Section.product, Section.weeklyPayslip])
        ...monthsOf(s)
    }.toList()
      ..sort();
    if (main.isNotEmpty) return main.last;
    final all = months;
    return all.isEmpty ? null : all.last;
  }

  // ----------------------------------------------------------------- build

  void _build(Section s) {
    final f = folders[s]!;
    final notes = <String>[];
    // Newest file first, so it wins when two files cover the same month.
    final files = [...f.files]..sort((a, b) {
        final x = a.updated, y = b.updated;
        if (x == null || y == null) return 0;
        return y.compareTo(x);
      });

    T? tryRead<T>(FolderFile file, T Function() read) {
      try {
        return read();
      } catch (e) {
        notes.add('Could not read ${file.name}: ${e.toString().replaceFirst('Exception: ', '')}');
        return null;
      }
    }

    /// Keeps the first item per month (files are newest first) and notes the rest.
    List<T> onePerMonth<T>(List<(T, YearMonth?, String)> items) {
      final seen = <YearMonth, String>{};
      final out = <T>[];
      for (final (item, ym, file) in items) {
        if (ym == null) {
          notes.add('$file: could not tell which month it is for. Name the file by month, '
              'for example NOVEMBER.xlsx.');
          continue;
        }
        if (seen.containsKey(ym)) {
          notes.add('Two files for ${ym.label}: ${seen[ym]} and $file. Showing ${seen[ym]} '
              '(changed most recently).');
          continue;
        }
        seen[ym] = file;
        out.add(item);
      }
      return out;
    }

    switch (s) {
      case Section.sales:
        sales = onePerMonth([
          for (final file in files)
            if (tryRead(file, () => parseSales(file.bytes, fileName: file.name, folderYear: f.year))
                case final m?)
              (m, m.month, file.name),
        ])
          ..sort((a, b) => a.month!.compareTo(b.month!));
      case Section.purchase:
        purchase = onePerMonth([
          for (final file in files)
            if (tryRead(file,
                    () => parsePurchase(file.bytes, fileName: file.name, folderYear: f.year))
                case final m?)
              (m, m.month, file.name),
        ])
          ..sort((a, b) => a.month!.compareTo(b.month!));
      case Section.product:
        product = onePerMonth([
          for (final file in files)
            if (tryRead(file,
                    () => parseProduct(file.bytes, fileName: file.name, folderYear: f.year))
                case final m?)
              (m, m.month, file.name),
        ])
          ..sort((a, b) => a.month!.compareTo(b.month!));
      case Section.ledger:
        final all = <(LedgerMonth, YearMonth?, String)>[];
        for (final file in files) {
          final l = tryRead(file, () => parseLedger(file.bytes));
          if (l == null) continue;
          // Within one sheet a month name can repeat; the later block wins.
          for (final m in l.months.reversed) {
            all.add((m, m.yearMonth, file.name));
          }
        }
        ledgerMonths = _keepFirst(all, notes, (ym, a, b) =>
            '${ym.label} is in the ledger twice${a == b ? ' ($a)' : ' ($a and $b)'}. '
            'Showing the later one.')
          ..sort((a, b) => a.yearMonth!.compareTo(b.yearMonth!));
      case Section.weeklyPayslip:
        final all = <PayWeek>[];
        for (final file in files) {
          all.addAll(tryRead(file, () => parseWeeklyPayslips(file.bytes, fileName: file.name)) ??
              const []);
        }
        weeks = _oneWeekEach(all, notes);
      case Section.monthlyPayslip:
        final all = <(SalaryMonth, YearMonth?, String)>[];
        for (final file in files) {
          final list = tryRead(file, () => parseMonthlyPayslips(file.bytes, fileName: file.name));
          if (list == null) continue;
          // Later blocks in the workbook win over earlier ones.
          for (final m in list.reversed) {
            all.add((m, m.month, '${m.sheetName}: "${m.title}"'));
          }
        }
        // One block per month. When a month repeats, keep the one whose payday
        // is in the following month (the usual pattern); otherwise the later one.
        int fit(SalaryMonth m) => (m.paydayGap ?? 99) - 1 == 0 ? 0 : 1;
        final kept = <YearMonth, SalaryMonth>{};
        for (final (m, ym, _) in all) {
          final k = kept[ym!];
          if (k == null) {
            kept[ym] = m;
            continue;
          }
          final winner = fit(m) < fit(k) ? m : k, loser = identical(winner, m) ? k : m;
          kept[ym] = winner;
          if (!k.sameAs(m)) {
            notes.add('${ym.label} appears twice, with different figures: '
                'sheet ${winner.sheetName} "${winner.title}" and '
                'sheet ${loser.sheetName} "${loser.title}". Showing the first one. '
                'Please check the title of the second one.');
          }
        }
        salaryMonths = kept.values.toList()..sort();
    }
    this.notes[s] = notes;
  }

  /// Keeps the first item per month and notes the repeats.
  static List<T> _keepFirst<T>(List<(T, YearMonth?, String)> items, List<String> notes,
      String Function(YearMonth, String, String) message) {
    final seen = <YearMonth, String>{};
    final out = <T>[];
    for (final (item, ym, where) in items) {
      if (ym == null) continue;
      if (seen.containsKey(ym)) {
        notes.add(message(ym, where, seen[ym]!));
        continue;
      }
      seen[ym] = where;
      out.add(item);
    }
    return out;
  }

  /// One sheet per week. A sheet named with its own date ("18.07.2026") wins
  /// over a copy with another name ("Sheet25"); otherwise the newer file wins.
  static List<PayWeek> _oneWeekEach(List<PayWeek> all, List<String> notes) {
    bool named(PayWeek w) {
      final d = dateFromSheetName(w.sheetName);
      return d != null && d == w.end;
    }

    final byEnd = <DateTime, PayWeek>{};
    for (final w in all) {
      final k = byEnd[w.end];
      if (k == null) {
        byEnd[w.end] = w;
        continue;
      }
      final keepNew = named(w) && !named(k);
      final winner = keepNew ? w : k, loser = keepNew ? k : w;
      byEnd[w.end] = winner;
      notes.add('Sheet "${loser.sheetName}" is the same week as "${winner.sheetName}" '
          '(${winner.period}). Showing "${winner.sheetName}" only.');
    }
    return byEnd.values.toList()..sort();
  }
}
