import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zango/link/tribot.dart';
import 'package:zango/model.dart';

Future<AppModel> newModel() async {
  SharedPreferences.setMockInitialValues({});
  return AppModel(await SharedPreferences.getInstance());
}

String sent(AppModel m) => m.logs.where((l) => l.dir == 'TX').map((l) => l.data).join(' ');
Tune tune(String key) => tunes.firstWhere((t) => t.key == key);

void main() {
  test('speed bar sends the level characters', () async {
    final m = await newModel();
    m.setSpeedLevel(0);
    m.setSpeedLevel(5);
    m.setSpeedLevel(10);
    m.setSpeed('low');
    expect(sent(m), '0 5 q 3');
    m.dispose();
  });

  test('stick speed follows how far the stick is pushed', () async {
    final m = await newModel();
    m.setCarOption('stickSpeed', true);
    m.clearLogs();
    m.drive('f', power: .15);
    m.drive('f', power: .18); // same level, nothing new
    m.drive('f', power: 1);
    m.drive('s', power: 0);
    expect(sent(m), '2 F q F S'); // the direction is repeated with the new speed
    m.dispose();
  });

  test('two sticks combine into one direction', () async {
    final m = await newModel();
    m.throttle('f', 1);
    m.steer('l', 1);
    m.throttle('s', 0);
    m.steer('s', 0);
    expect(sent(m), 'F G L S');
    m.dispose();
  });

  test('line follower values are sent, read back and exported', () async {
    final m = await newModel();
    m.setTune(tune('kp'), 1.5);
    m.setTune(tune('speed'), 999); // limited to what the robot accepts
    m.lfrCommand('save');
    expect(sent(m), 'KP=1.50 SPD=255 SAVE');
    m.receive('PID:kp=2.0,kd=0.5,speed=120,spin=200');
    expect(m.tuning['kd'], .5);
    expect(m.tuning['speed'], 120);
    m.receive('IR:01100');
    expect(m.sensors.value, [0, 1, 1, 0, 0]);
    m.receive('IR:0,4095,2048');
    expect(m.sensors.value[1], 1);
    expect(m.arduinoCode(), contains('#define LFR_KP_DEFAULT 2.00'));
    m.dispose();
  });

  test('the TriBot link speaks the robot\'s web commands', () async {
    final requests = <String>[];
    final server = await HttpServer.bind('127.0.0.1', 0);
    server.listen((r) {
      final path = r.uri.path;
      if (path != '/status') requests.add('$path?${r.uri.query}');
      r.response
        ..write(path == '/status'
            ? '{"mode":"RC","speed":9,"ir":"00100"}'
            : path == '/lfr'
                ? '{"speed":160,"kp":1.0,"kd":1.0,"spin":180}'
                : '')
        ..close();
    });
    final link = await TriBotLink.connect('127.0.0.1:${server.port}');
    final lines = <String>[];
    link.incoming.listen(lines.add);
    for (final data in ['F', 'S', 'q', 'KP=1.5\n', 'SAVE\n', 'GO\n']) {
      await link.send(data);
    }
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(requests, ['/cmd?c=F', '/cmd?c=S', '/speed?v=10', '/lfr?kp=1.5', '/lfr?save=1', '/mode?m=LFR']);
    expect(lines, containsAll(['IR:00100', 'MODE: RC', 'PID:speed=160,kp=1.0,kd=1.0,spin=180']));
    await link.close();
    await server.close(force: true);
  });
}
