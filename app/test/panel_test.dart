import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zango/main.dart';
import 'package:zango/model.dart';
import 'package:zango/panels.dart';
import 'package:zango/ui/widgets.dart';

Future<AppModel> newModel() async {
  SharedPreferences.setMockInitialValues({});
  return AppModel(await SharedPreferences.getInstance());
}

String sent(AppModel m) => m.logs.where((l) => l.dir == 'TX').map((l) => l.data).join(' ');

Future<void> openPanel(WidgetTester tester, AppModel m, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ZanGoApp(model: m));
  await tester.tap(find.text(size.height < 520 ? 'My Panel' : 'Panel').last);
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  test('the robot code to copy is in the app and answers every command', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final code = await rootBundle.loadString('assets/zango_lfr_code.ino');
    for (final word in ['KP', 'KI', 'KD', 'SPD', 'SPIN', 'GO', 'STOP', 'SAVE', 'RESET', 'GET']) {
      expect(code, contains('"$word"'));
    }
  });

  test('readings are understood in the usual formats', () {
    expect(parseReadings('temp:25.5, Hum=60'), {'temp': '25.5', 'hum': '60'});
    expect(parseReadings('{"A0":512,"door":true,"x":[1]}'), {'a0': '512', 'door': 'true'});
    expect(parseReadings('A0:1\nA1:2;A2:3'), {'a0': '1', 'a1': '2', 'a2': '3'});
    expect(parseReadings('hello world'), isEmpty);
    expect(parseReadings('{broken'), isEmpty);
    expect(readingNumber('ON'), 1);
    expect(readingNumber('nan'), isNull);
  });

  test('a panel keeps its widgets, their setup and their order', () async {
    final m = await newModel();
    m.addItem(PanelItem('button', values: {'name': 'Pump', 'on': 'P1'}));
    m.addItem(PanelItem('line'));
    m.moveItem(m.board.items[1], m.board.items[0]);
    final again = AppModel(await SharedPreferences.getInstance());
    expect(again.board.items.map((i) => i.type), ['line', 'button']);
    expect(again.board.items[1]['on'], 'P1');
    again.addBoard();
    again.removeBoard();
    expect(again.boards.length, 1);
    m.dispose();
    again.dispose();
  });

  test('history is limited', () async {
    final m = await newModel();
    for (var i = 0; i < 200; i++) {
      m.receive('temp:$i');
    }
    expect(m.history['temp']!.length, Panels.historyLength);
    expect(m.history['temp']!.last, 199);
    m.dispose();
  });

  testWidgets('buttons and switches send the chosen data, graphs show readings', (tester) async {
    final m = await newModel();
    m.addItem(PanelItem('button', values: {'on': 'P1', 'off': 'P0'}));
    m.addItem(PanelItem('switch'));
    m.addItem(PanelItem('value'));
    await openPanel(tester, m, const Size(390, 844));
    m.clearLogs();
    await tester.tap(find.byIcon(Icons.touch_app));
    await tester.tap(find.byType(Switch));
    await tester.pump();
    expect(sent(m), 'P1 P0 A');
    m.receive('temp:31');
    await tester.pump();
    expect(find.text('31 °C'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    m.dispose();
  });

  testWidgets('widgets can be added by tapping and by dragging', (tester) async {
    final m = await newModel();
    await openPanel(tester, m, const Size(390, 844));
    await tester.tap(find.text('Start empty'));
    await tester.pump();
    await tester.tap(find.text('Button'));
    await tester.pump();
    final drag = await tester.startGesture(tester.getCenter(find.text('Switch')));
    await drag.moveBy(const Offset(0, 40));
    await tester.pump();
    await drag.moveTo(const Offset(195, 600));
    await tester.pump();
    await drag.up();
    await tester.pump();
    expect(m.board.items.map((i) => i.type), ['button', 'switch']);
    await tester.pumpWidget(const SizedBox());
    m.dispose();
  });

  for (final entry in {'small phone': const Size(320, 640), 'sideways phone': const Size(800, 360), 'small sideways phone': const Size(640, 340), 'laptop': const Size(1366, 768)}.entries) {
    testWidgets('every panel widget fits a ${entry.key}', (tester) async {
      final m = await newModel();
      for (final type in kinds.keys) {
        m.addItem(PanelItem(type));
      }
      m.receive('temp:20,hum:55,motion:1,A0:10,A1:20,A2:30');
      m.receive('temp:21,hum:56,motion:0,A0:30,A1:20,A2:10');
      await openPanel(tester, m, entry.value);
      for (var i = 0; i < 6; i++) {
        expect(tester.takeException(), isNull);
        await tester.drag(find.byType(SingleChildScrollView).last, const Offset(0, -300), warnIfMissed: false);
        await tester.pump();
      }
      await tester.tap(find.text('Edit'));
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      m.dispose();
    });
  }

  testWidgets('sideways there is no bottom bar, only the controller', (tester) async {
    tester.view.physicalSize = const Size(800, 360);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final m = await newModel();
    await tester.pumpWidget(ZanGoApp(model: m));
    expect(find.text('Hub'), findsNothing);
    await tester.tap(find.text('RC Car'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('2 Sticks'), findsOneWidget);
    expect(find.text('Stick speed'), findsNothing);
    expect(find.byType(Joystick), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    m.dispose();
  });
}
