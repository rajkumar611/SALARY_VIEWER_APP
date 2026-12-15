import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salary_viewer/ledger.dart';
import 'package:salary_viewer/ledger_screen.dart';

void main() {
  final path = Platform.environment['LEDGER_XLSX'];
  testWidgets('renders ledger months and an entry with real data', (tester) async {
    if (path == null) return;
    final l = parseLedger(File(path).readAsBytesSync());
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final shots = Platform.environment['SHOTS'];
    if (shots != null) {
      await tester.runAsync(() async {
        final dir = '$shots/bin/cache/artifacts/material_fonts';
        Future<ByteData> f(String p) async => ByteData.sublistView(File(p).readAsBytesSync());
        final roboto = FontLoader('Roboto')
          ..addFont(f('$dir/Roboto-Regular.ttf'))
          ..addFont(f('$dir/Roboto-Medium.ttf'))
          ..addFont(f('$dir/Roboto-Bold.ttf'));
        await roboto.load();
        final icons = FontLoader('MaterialIcons')..addFont(f('$dir/MaterialIcons-Regular.otf'));
        await icons.load();
      });
    }

    for (var i = l.months.length - 1; i >= 0; i--) {
      await tester.pumpWidget(MaterialApp(
        theme: ThemeData(colorSchemeSeed: const Color(0xFF00796B), fontFamily: 'Roboto'),
        home: Scaffold(
          appBar: AppBar(title: const Text('Ledger')),
          body: LedgerView(ledger: l, index: i, onIndex: (_) {}, onRefresh: () async {}),
          bottomNavigationBar: NavigationBar(selectedIndex: 2, destinations: const [
            NavigationDestination(icon: Icon(Icons.calendar_view_week_outlined), label: 'Weeks'),
            NavigationDestination(icon: Icon(Icons.people_outline), label: 'Workers'),
            NavigationDestination(icon: Icon(Icons.account_balance_wallet), label: 'Ledger'),
          ]),
        ),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      if (shots != null && i == l.months.length - 1) {
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/ledger.png'));
        await tester.tap(find.byType(LedgerEntryTile).first);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/ledger_entry.png'));
      }
    }
  });
}
