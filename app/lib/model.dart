import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'link/link.dart';

/// Button -> data. Car defaults follow the "Bluetooth RC Car" app,
/// dog defaults follow the ZAN-Quad firmware.
const Map<String, Map<String, String>> defaultCommands = {
  'car': {
    'f': 'F', 'b': 'B', 'l': 'L', 'r': 'R', 'fl': 'G', 'fr': 'I', 'bl': 'H', 'br': 'J', 's': 'S',
    'low': '3', 'med': '6', 'turbo': 'q',
    'frontOn': 'W', 'frontOff': 'w', 'rearOn': 'U', 'rearOff': 'u',
    'hornOn': 'V', 'hornOff': 'v', 'hazardOn': 'X', 'hazardOff': 'x',
  },
  'dog': {
    'f': 'F', 'b': 'B', 'l': 'L', 'r': 'R', 's': 'S', 'mode': 'M',
    'sit': '1', 'wave': '2', 'dance': '3',
    'crouch': '4', 'bow': '5', 'moon': '6', 'spin': '7', 'bounce': '8',
  },
  'voice': {
    'lightOn': 'A', 'lightOff': 'a', 'fanOn': 'E', 'fanOff': 'e', 'plugOn': 'P', 'plugOff': 'p',
  },
};

const Map<String, String> commandNames = {
  'f': 'Forward', 'b': 'Backward', 'l': 'Left', 'r': 'Right',
  'fl': 'Forward left', 'fr': 'Forward right', 'bl': 'Back left', 'br': 'Back right', 's': 'Stop',
  'low': 'Speed Low', 'med': 'Speed Med', 'turbo': 'Speed Turbo',
  'frontOn': 'Headlights on', 'frontOff': 'Headlights off',
  'rearOn': 'Back light on', 'rearOff': 'Back light off',
  'hornOn': 'Horn on', 'hornOff': 'Horn off',
  'hazardOn': 'Blinkers on', 'hazardOff': 'Blinkers off',
  'mode': 'Switch mode', 'sit': 'Sit', 'wave': 'Wave', 'dance': 'Dance',
  'crouch': 'Crouch', 'bow': 'Play Bow', 'moon': 'Moonwalk', 'spin': 'Spin', 'bounce': 'Happy Bounce',
  'lightOn': 'Light on', 'lightOff': 'Light off', 'fanOn': 'Fan on', 'fanOff': 'Fan off',
  'plugOn': 'Plug on', 'plugOff': 'Plug off',
};

/// Tricks that the current ZAN-Quad firmware does not have yet.
const Set<String> needsFirmware = {'crouch', 'bow', 'moon', 'spin', 'bounce'};

/// Joystick position (screen coordinates, -1..1) -> direction key.
/// A finger resting on a boundary keeps the [previous] direction, so the robot
/// does not flicker between two commands.
String directionFor(double x, double y, int ways, {String previous = 's', double deadZone = .39}) {
  if (math.sqrt(x * x + y * y) < (previous == 's' ? deadZone : deadZone * .8)) return 's';
  const eight = ['r', 'br', 'b', 'bl', 'l', 'fl', 'f', 'fr'];
  const four = ['r', 'b', 'l', 'f'];
  final list = ways == 8 ? eight : four;
  final step = 2 * math.pi / ways;
  final angle = math.atan2(y, x);
  final held = list.indexOf(previous);
  if (held >= 0) {
    final off = math.atan2(math.sin(angle - held * step), math.cos(angle - held * step));
    if (off.abs() <= step / 2 + .12) return previous;
  }
  return list[((angle / step).round() + ways) % ways];
}

class LogLine {
  LogLine(this.dir, this.data, this.label) : time = DateTime.now();
  final String dir; // TX, RX or SYS
  final String data;
  final String label;
  final DateTime time;
}

class CustomMove {
  CustomMove(this.name, this.data);
  final String name;
  final String data;
  Map<String, String> toJson() => {'name': name, 'data': data};
}

class AppModel extends ChangeNotifier {
  AppModel(this._prefs) {
    _load();
  }

  final SharedPreferences _prefs;

  late Map<String, Map<String, String>> commands;
  List<CustomMove> customMoves = [];
  bool monitorOpen = false;
  bool leftHanded = false;

  Link? link;
  StreamSubscription<String>? _incoming;
  final List<LogLine> logs = [];

  /// Changes when [logs] changes; only the Serial Monitor listens to it.
  final ValueNotifier<int> logTick = ValueNotifier(0);
  Future<void> _sendQueue = Future.value();

  // RC car
  String carDir = 's';
  String speed = 'med';
  bool horn = false;
  final Map<String, bool> lamps = {'front': false, 'rear': false, 'hazard': false};

  // Robo dog
  String dogDir = 's';
  String dogMode = 'manual';
  String posture = 'stand';
  String pose = '';
  String poseTitle = 'Standing Ready';
  String poseSub = '4 servos balanced';
  Timer? _poseTimer;

  // Smart home
  final Map<String, bool> devices = {'light': false, 'fan': false, 'plug': false};

  Timer? _pulse;

  void _load() {
    commands = {for (final g in defaultCommands.entries) g.key: {...g.value}};
    try {
      final saved = jsonDecode(_prefs.getString('commands') ?? '{}') as Map<String, dynamic>;
      for (final g in commands.entries) {
        final values = saved[g.key] as Map<String, dynamic>? ?? {};
        for (final k in g.value.keys.toList()) {
          if (values[k] is String) g.value[k] = values[k] as String;
        }
      }
      customMoves = [
        for (final m in jsonDecode(_prefs.getString('moves') ?? '[]') as List)
          CustomMove(m['name'] as String, m['data'] as String),
      ];
    } catch (_) {
      // Unreadable settings: keep the defaults.
    }
    monitorOpen = _prefs.getBool('monitor') ?? false;
    leftHanded = _prefs.getBool('lefty') ?? false;
  }

  // ---------- connection ----------
  bool get connected => link != null;

  Future<void> attach(Link next) async {
    await disconnect(silent: true);
    link = next;
    dogMode = 'manual';
    _incoming = next.incoming.listen(
      receive,
      onError: (Object e) => _lost(next, '$e'),
      onDone: () => _lost(next, 'Connection closed'),
    );
    addLog('SYS', 'Connected to ${next.name}', next.kind.label);
    notifyListeners();
  }

  void _lost(Link which, String why) {
    if (link != which) return;
    link = null;
    _incoming?.cancel();
    stopAll();
    addLog('SYS', 'Connection lost', why);
    notifyListeners();
  }

  Future<void> disconnect({bool silent = false}) async {
    final old = link;
    if (old == null) return;
    stopAll();
    await _sendQueue;
    link = null;
    await _incoming?.cancel();
    try {
      await old.close();
    } catch (_) {}
    if (!silent) addLog('SYS', 'Disconnected', old.name);
    notifyListeners();
  }

  void send(String data, String label) {
    notifyListeners(); // every button press that sends also changes the screen
    if (data.isEmpty) return;
    final target = link;
    addLog('TX', data, target == null ? '$label · offline' : label);
    if (target == null) return;
    // One write at a time, so that bytes arrive in the order they were pressed.
    _sendQueue = _sendQueue.then((_) => target.send(data)).catchError((Object e) {
      addLog('SYS', 'Send failed', '$e');
    });
  }

  void receive(String text) {
    final line = text.trim();
    if (line.isEmpty) return;
    // The dog firmware announces its mode; follow it.
    if (line.contains('MODE: AUTONOMOUS')) dogMode = 'auto';
    if (line.contains('MODE: MANUAL')) dogMode = 'manual';
    if (line.contains('MODE:')) notifyListeners();
    addLog('RX', line, '');
  }

  void addLog(String dir, String data, String label) {
    logs.add(LogLine(dir, data, label));
    if (logs.length > 200) logs.removeAt(0);
    logTick.value++;
  }

  void clearLogs() {
    logs.clear();
    logTick.value++;
  }

  // ---------- settings ----------
  void setCommand(String group, String key, String value) {
    commands[group]![key] = value;
    _prefs.setString('commands', jsonEncode(commands));
    notifyListeners();
  }

  void resetCommands(String group) {
    commands[group] = {...defaultCommands[group]!};
    _prefs.setString('commands', jsonEncode(commands));
    notifyListeners();
  }

  void toggleMonitor() {
    monitorOpen = !monitorOpen;
    _prefs.setBool('monitor', monitorOpen);
    notifyListeners();
  }

  void toggleHand() {
    leftHanded = !leftHanded;
    _prefs.setBool('lefty', leftHanded);
    notifyListeners();
  }

  void addMove(String name, String data) {
    customMoves.add(CustomMove(name, data));
    _saveMoves();
  }

  void removeMove(int index) {
    customMoves.removeAt(index);
    _saveMoves();
  }

  void _saveMoves() {
    _prefs.setString('moves', jsonEncode([for (final m in customMoves) m.toJson()]));
    notifyListeners();
  }

  String _cmd(String group, String key) => commands[group]![key]!;

  // ---------- RC car ----------
  void drive(String d) {
    if (d == carDir) return;
    carDir = d;
    send(_cmd('car', d), commandNames[d]!);
  }

  /// Always sends Stop, even if the app thinks the car is already stopped.
  void stopCar() {
    carDir = 's';
    send(_cmd('car', 's'), commandNames['s']!);
  }

  void setSpeed(String value) {
    speed = value;
    send(_cmd('car', value), commandNames[value]!);
  }

  void setLamp(String lamp, bool on) {
    lamps[lamp] = on;
    final key = '$lamp${on ? 'On' : 'Off'}';
    send(_cmd('car', key), commandNames[key]!);
  }

  void setHorn(bool on) {
    if (horn == on) return;
    horn = on;
    final key = on ? 'hornOn' : 'hornOff';
    send(_cmd('car', key), commandNames[key]!);
  }

  // ---------- Robo dog ----------
  void _dogModeTo(String mode) {
    if (dogMode == mode) return;
    send(_cmd('dog', 'mode'), commandNames['mode']!);
    dogMode = mode;
  }

  void _setPose(String title, String sub, String name, [Duration? backAfter]) {
    _poseTimer?.cancel();
    poseTitle = title;
    poseSub = sub;
    pose = name;
    if (backAfter != null) {
      _poseTimer = Timer(backAfter, () {
        _setPose('Standing Ready', '4 servos balanced', '');
      });
    }
    notifyListeners();
  }

  void dogStop() {
    dogDir = 's';
    posture = 'stand';
    send(_cmd('dog', 's'), commandNames['s']!);
    _setPose('Standing Ready', 'All servos stopped', '');
  }

  void dogWalk(String d) {
    if (d == 's') return dogStop();
    dogDir = d;
    posture = '';
    _dogModeTo('manual');
    send(_cmd('dog', d), commandNames[d]!);
    _setPose('Walking: ${commandNames[d]}', 'Let go to stop', 'walk');
  }

  void setPosture(String name) {
    if (name == 'stand') return dogStop();
    _dogModeTo('auto');
    send(_cmd('dog', name), commandNames[name]!);
    posture = name;
    _setPose(commandNames[name]!, 'Holding pose', name);
  }

  void trick(String name) {
    const lengths = {'wave': 3000, 'sit': 2500, 'dance': 3500, 'moon': 3000, 'spin': 2500, 'bounce': 2500};
    _dogModeTo('auto');
    send(_cmd('dog', name), commandNames[name]!);
    posture = '';
    _setPose('Doing: ${commandNames[name]}!', 'Playing sequence', name,
        Duration(milliseconds: lengths[name]!));
  }

  void customTrick(CustomMove move) {
    _dogModeTo('auto');
    send(move.data, move.name);
    posture = '';
    _setPose('Doing: ${move.name}!', 'Custom move', 'bounce', const Duration(seconds: 2));
  }

  // ---------- Smart home ----------
  void setDevice(String device, bool on) {
    devices[device] = on;
    final key = '$device${on ? 'On' : 'Off'}';
    send(_cmd('voice', key), commandNames[key]!);
  }

  void allDevicesOff() {
    for (final d in devices.keys) {
      setDevice(d, false);
    }
  }

  // ---------- voice ----------
  /// Runs a spoken command and returns what was done, or null if not understood.
  String? runVoice(String text) {
    final s = text.toLowerCase();
    bool has(String pattern) => RegExp(pattern).hasMatch(s);
    final on = has(r'\bon\b'), off = has(r'\boff\b');

    if (has(r'\bstop\b')) {
      _pulse?.cancel();
      stopCar();
      dogStop();
      return 'All robots stopped safely.';
    }
    if (has(r'head ?lights?') && on != off) {
      setLamp('front', on);
      return 'Headlights turned ${on ? 'on' : 'off'}!';
    }
    if (on != off && has(r'\b(lights?|fan|plug|all|everything)\b')) {
      final all = has(r'\b(all|everything)\b');
      final picked = devices.keys.where((d) => all || has('\\b$d')).toList();
      for (final d in picked) {
        setDevice(d, on);
      }
      return '${picked.length > 1 ? 'Everything' : picked.first} turned ${on ? 'on' : 'off'}!';
    }
    for (final t in ['dance', 'sit', 'wave']) {
      if (has('\\b$t\\b')) {
        trick(t);
        return 'Robo Dog: ${commandNames[t]}!';
      }
    }
    final d = has('forward')
        ? 'f'
        : has(r'back|reverse')
            ? 'b'
            : has('left')
                ? 'l'
                : has('right')
                    ? 'r'
                    : null;
    if (d == null) return null;
    _pulse?.cancel();
    if (has(r'\bdog\b')) {
      dogWalk(d);
      _pulse = Timer(const Duration(milliseconds: 1500), dogStop);
      return 'Robo Dog is walking!';
    }
    drive(d);
    notifyListeners();
    _pulse = Timer(const Duration(milliseconds: 1500), () => drive('s'));
    return 'RC Car is moving ${commandNames[d]!.toLowerCase()}!';
  }

  /// Safety: called when leaving a screen, backgrounding the app or losing the link.
  void stopAll() {
    _pulse?.cancel();
    if (horn) setHorn(false);
    if (carDir != 's') drive('s');
    if (dogDir != 's') dogStop();
    notifyListeners();
  }

  @override
  void dispose() {
    _pulse?.cancel();
    _poseTimer?.cancel();
    _incoming?.cancel();
    super.dispose();
  }
}
