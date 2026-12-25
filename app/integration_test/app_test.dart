// Runs the real app on a real operating system, including the native plugins.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zango/link/link.dart';
import 'package:zango/main.dart';
import 'package:zango/model.dart';
import 'package:zango/ui/widgets.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('every screen, the joystick and the serial port library work', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    final m = AppModel(prefs);
    await tester.pumpWidget(ZanGoApp(model: m));
    await tester.pump(const Duration(seconds: 1));

    for (final page in ['RC Car', 'Dog', 'LFR', 'Voice', 'Panel', 'Hub', 'RC Car']) {
      await tester.tap(find.text(page).last);
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull, reason: page);
    }

    final stick = tester.getCenter(find.byType(Joystick));
    final finger = await tester.startGesture(stick);
    await finger.moveTo(stick + const Offset(0, -60));
    await tester.pump(const Duration(milliseconds: 300));
    await finger.up();
    await tester.pump(const Duration(milliseconds: 300));
    expect(m.logs.map((l) => l.data).join(' '), 'F S');

    // Computers only: fails if the native serial library is missing from the app.
    if (serialSupported) expect(serialPorts(), isA<List<String>>());
    await tester.pumpWidget(const SizedBox());
  });
}
