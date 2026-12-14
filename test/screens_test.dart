import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salary_viewer/report.dart';
import 'package:salary_viewer/screens.dart';

void main() {
  final path = Platform.environment['XLSX'];
  testWidgets('renders week, workers and history with real data', (tester) async {
    if (path == null) return;
    final r = parseReport(File(path).readAsBytesSync());
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final shots = Platform.environment['SHOTS'] != null;
    if (shots) {
      await tester.runAsync(() async {
        const dir = '/opt/flutter/bin/cache/artifacts/material_fonts';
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

    for (final i in [r.weeks.length - 1, 0, 24]) {
      await tester.pumpWidget(MaterialApp(
        theme: ThemeData(colorSchemeSeed: const Color(0xFF00796B), fontFamily: 'Roboto'),
        home: Scaffold(
          appBar: AppBar(title: const Text('Weekly Salary')),
          body: WeekView(report: r, index: i, onIndex: (_) {}, onRefresh: () async {}),
        ),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      if (shots && i == r.weeks.length - 1) {
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/week.png'));
      }
    }
    // Open a worker's week sheet.
    await tester.tap(find.text('Malik').first);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    if (shots) await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/sheet.png'));
    await tester.dragUntilVisible(find.text('See all weeks for this worker'),
        find.byType(DraggableScrollableSheet), const Offset(0, -200));
    await tester.pumpAndSettle();
    await tester.tap(find.text('See all weeks for this worker'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    if (shots) await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/history.png'));

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: WorkersView(report: r, onRefresh: () async {})),
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
