import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zango/main.dart';
import 'package:zango/model.dart';
import 'package:zango/ui/widgets.dart';

Future<AppModel> newModel() async {
  SharedPreferences.setMockInitialValues({});
  return AppModel(await SharedPreferences.getInstance());
}

String sent(AppModel m) => m.logs.where((l) => l.dir == 'TX').map((l) => l.data).join(' ');

/// Taps through to a page: the bottom bar, or (sideways, where there is no
/// bar) back to the Hub and then its tile.
Future<void> go(WidgetTester tester, String page) async {
  const titles = {'LFR': 'Line Follower', 'Voice': 'Voice Assistant', 'Panel': 'My Panel', 'Dog': 'Robo Dog'};
  final back = find.byTooltip('Back to Hub');
  if (find.text('Hub').evaluate().isNotEmpty) {
    await tester.tap(find.text(page).last);
  } else {
    if (back.evaluate().isNotEmpty) {
      await tester.tap(back);
      await tester.pump(const Duration(milliseconds: 400));
    }
    if (page != 'Hub') await tester.tap(find.text(titles[page] ?? page).last);
  }
  await tester.pump(const Duration(milliseconds: 400));
}

const pages = ['RC Car', 'Dog', 'LFR', 'Voice', 'Panel', 'Hub'];

void main() {
  test('joystick positions map to directions', () {
    expect(directionFor(0, 0, 8), 's');
    expect(directionFor(0, -1, 8), 'f');
    expect(directionFor(.7, -.7, 8), 'fr');
    expect(directionFor(-.7, .7, 8), 'bl');
    expect(directionFor(1, .1, 4), 'r');
    expect(directionFor(0, 1, 4), 'b');
  });

  test('a finger on a boundary does not flicker', () {
    // Just past the line between forward and forward-right.
    expect(directionFor(.3, -.66, 8), 'fr');
    expect(directionFor(.3, -.66, 8, previous: 'f'), 'f');
    expect(directionFor(.6, -.6, 8, previous: 'f'), 'fr');
  });

  testWidgets('a robot that is not moving redraws nothing', (tester) async {
    final m = await newModel();
    await tester.pumpWidget(ZanGoApp(model: m));
    for (final page in ['RC Car', 'Dog']) {
      await go(tester, page);
      await tester.pumpAndSettle();
      expect(tester.binding.hasScheduledFrame, isFalse, reason: page);
    }
    await tester.pumpWidget(const SizedBox());
    m.dispose();
  });

  test('dog tricks switch the firmware to auto mode and walking switches back', () async {
    final m = await newModel();
    m.trick('dance');
    m.dogWalk('f');
    m.dogWalk('s');
    expect(sent(m), 'M 3 M F S');
    m.receive('MODE: AUTONOMOUS\r\n');
    expect(m.dogMode, 'auto');
    m.dispose();
  });

  test('voice commands reach the right device', () async {
    final m = await newModel();
    expect(m.runVoice('light on'), isNotNull);
    expect(m.runVoice('turn off all'), isNotNull);
    expect(m.runVoice('headlights on'), isNotNull);
    expect(m.runVoice('purple banana'), isNull);
    expect(sent(m), 'A a e p W');
    m.dispose();
  });

  test('changed button data is used and saved', () async {
    final m = await newModel();
    m.setCommand('car', 'f', '7');
    m.drive('f');
    m.stopAll();
    expect(sent(m), '7 S');
    m.resetCommands('car');
    expect(m.commands['car']!['f'], 'F');
    m.dispose();
  });

  const sizes = {
    'small phone': Size(320, 640),
    'phone': Size(390, 844),
    'sideways phone': Size(844, 390),
    'small sideways phone': Size(640, 360),
    'tablet': Size(768, 1024),
    'laptop': Size(1366, 768),
    'smallest desktop window': Size(380, 600),
    'full HD monitor': Size(1920, 1080),
    '4K monitor': Size(3840, 2160),
  };
  for (final entry in sizes.entries) {
    testWidgets('every screen fits a ${entry.key}', (tester) async {
      tester.view.physicalSize = entry.value;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final m = await newModel();
      await tester.pumpWidget(ZanGoApp(model: m));
      await tester.pump();
      for (final monitor in [false, true]) {
        if (m.monitorOpen != monitor) m.toggleMonitor();
        for (final page in pages) {
          await go(tester, page);
          expect(tester.takeException(), isNull, reason: '$page, monitor $monitor');
        }
      }
      await tester.pumpWidget(const SizedBox());
      m.dispose();
    });
  }

  for (final entry in {'small phone': const Size(360, 640), 'sideways phone': const Size(844, 390)}.entries) {
    testWidgets('large system font fits a ${entry.key}', (tester) async {
      tester.view.physicalSize = entry.value;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      final m = await newModel();
      await tester.pumpWidget(ZanGoApp(model: m));
      m.toggleMonitor();
      for (final page in pages) {
        await go(tester, page);
        expect(tester.takeException(), isNull, reason: page);
      }
      await tester.pumpWidget(const SizedBox());
      m.dispose();
    });
  }

  const options = ['twoSticks', 'speedBar', 'buttonPad'];
  for (final entry in {...sizes, 'sideways small': const Size(640, 340)}.entries) {
    testWidgets('every car control mode fits a ${entry.key}', (tester) async {
      tester.view.physicalSize = entry.value;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final m = await newModel();
      await tester.pumpWidget(ZanGoApp(model: m));
      await go(tester, 'RC Car');
      for (var mode = 0; mode < 8; mode++) {
        for (var i = 0; i < 3; i++) {
          final on = mode & (1 << i) != 0;
          options[i] == 'buttonPad' ? m.setButtonPad(on) : m.setCarOption(options[i], on);
        }
        for (final monitor in [false, true]) {
          if (m.monitorOpen != monitor) m.toggleMonitor();
          await tester.pump(const Duration(milliseconds: 100));
          expect(tester.takeException(), isNull, reason: 'mode $mode, monitor $monitor');
        }
      }
      await tester.pumpWidget(const SizedBox());
      m.dispose();
    });
  }

  testWidgets('the car is drawn at every speed', (tester) async {
    final m = await newModel();
    await tester.pumpWidget(ZanGoApp(model: m));
    await tester.tap(find.text('RC Car').last);
    await tester.pump(const Duration(milliseconds: 400));
    m.setCarOption('speedBar', true);
    for (var level = 0; level <= 10; level++) {
      m.setSpeedLevel(level);
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.takeException(), isNull, reason: 'speed level $level');
    }
    await tester.pumpWidget(const SizedBox());
    m.dispose();
  });

  testWidgets('both thumbs can drive with two sticks', (tester) async {
    final m = await newModel();
    m.setCarOption('twoSticks', true);
    await tester.pumpWidget(ZanGoApp(model: m));
    await tester.tap(find.text('RC Car').last);
    await tester.pump(const Duration(milliseconds: 400));
    m.clearLogs();
    final throttle = tester.getCenter(find.byKey(const ValueKey('throttle')));
    final steer = tester.getCenter(find.byKey(const ValueKey('steer')));
    final left = await tester.startGesture(throttle);
    final right = await tester.startGesture(steer);
    await left.moveTo(throttle + const Offset(0, -60));
    await right.moveTo(steer + const Offset(-60, 0));
    await left.up();
    await right.up();
    await tester.pump();
    expect(sent(m), 'F G L S');
    await tester.pumpWidget(const SizedBox());
    m.dispose();
  });

  testWidgets('arrow buttons drive while held, two fingers turn', (tester) async {
    final m = await newModel();
    m.setButtonPad(true);
    await tester.pumpWidget(ZanGoApp(model: m));
    await go(tester, 'RC Car');
    m.clearLogs();
    final pad = tester.getRect(find.byType(DPad));
    final third = pad.width / 3;
    final up = pad.center - Offset(0, third), left = pad.center - Offset(third, 0);
    final one = await tester.startGesture(up);
    final two = await tester.startGesture(left);
    await two.up();
    await one.moveTo(pad.center + Offset(0, third)); // slide to Back
    await one.up();
    // A corner presses both arrows at once.
    final corner = await tester.startGesture(pad.center + Offset(third, -third));
    await corner.up();
    await tester.pump();
    expect(sent(m), 'F G F B S I S');
    await tester.pumpWidget(const SizedBox());
    m.dispose();
  });

  testWidgets('leaving while a button is held stops the robot', (tester) async {
    final m = await newModel();
    m.setButtonPad(true);
    await tester.pumpWidget(ZanGoApp(model: m));
    await go(tester, 'Dog');
    m.clearLogs();
    final pad = tester.getRect(find.byType(DPad));
    final held = await tester.startGesture(pad.center - Offset(0, pad.height / 3));
    await go(tester, 'Hub');
    await held.up();
    expect(sent(m), startsWith('F S'));
    expect(sent(m), endsWith('S'));
    await tester.pumpWidget(const SizedBox());
    m.dispose();
  });

  testWidgets('dragging the joystick drives, letting go stops', (tester) async {
    final m = await newModel();
    await tester.pumpWidget(ZanGoApp(model: m));
    await tester.tap(find.text('RC Car').last);
    await tester.pump(const Duration(milliseconds: 400));
    final stick = tester.getCenter(find.byType(Joystick));
    final finger = await tester.startGesture(stick);
    await finger.moveTo(stick + const Offset(0, -60));
    await finger.moveTo(stick + const Offset(60, 0));
    await finger.up();
    await tester.pump();
    expect(sent(m), 'F R S');
    await tester.pumpWidget(const SizedBox());
    m.dispose();
  });
}
