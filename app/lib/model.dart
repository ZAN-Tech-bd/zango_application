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
    'levels': '0123456789q',
  },
  'lfr': {
    'go': 'GO', 'halt': 'STOP', 'cal': 'CAL', 'get': 'GET', 'save': 'SAVE', 'reset': 'RESET',
    'kp': 'KP=', 'ki': 'KI=', 'kd': 'KD=', 'speed': 'SPD=', 'spinSpeed': 'SPIN=',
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
  'levels': 'Speed 0% to 100%',
  'go': 'Start line following', 'halt': 'Stop line following', 'cal': 'Calibrate sensors',
  'get': 'Read values', 'save': 'Save in robot', 'reset': 'Default values',
  'kp': 'Kp', 'ki': 'Ki', 'kd': 'Kd', 'speed': 'Speed', 'spinSpeed': 'Spin speed',
};

/// One tunable line follower number. The ranges match the ZAN TriBot firmware.
class Tune {
  const Tune(this.key, this.name, this.min, this.max, this.step, this.initial, this.digits, this.code);
  final String key, name, code;
  final double min, max, step, initial;
  final int digits;
  String format(double v) => v.toStringAsFixed(digits);
}

const tunes = [
  Tune('kp', 'Kp  (turn power)', 0, 3, .1, 1, 2, 'LFR_KP_DEFAULT'),
  Tune('ki', 'Ki  (drift fix)', 0, 1, .01, 0, 2, 'LFR_KI_DEFAULT'),
  Tune('kd', 'Kd  (smoothing)', 0, 3, .1, 1, 2, 'LFR_KD_DEFAULT'),
  Tune('speed', 'Speed', 60, 255, 5, 160, 0, 'LFR_SPEED_DEFAULT'),
  Tune('spin', 'Spin when line is lost', 80, 255, 5, 180, 0, 'LFR_SPIN_DEFAULT'),
];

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

  /// 0 (stopped) to 10 (full speed). Low, Med and Turbo are 3, 6 and 10.
  int speedLevel = 6;
  static const presets = {'low': 3, 'med': 6, 'turbo': 10};
  String get speed => presets.entries.where((e) => e.value == speedLevel).map((e) => e.key).firstOrNull ?? '';
  bool twoSticks = false;
  bool speedBar = false;

  /// The further the stick is pushed, the faster the car goes.
  bool stickSpeed = false;
  int? stickLevel; // level last sent because of the stick
  String _throttle = '', _steer = '';
  double _throttlePower = 0, _steerPower = 0;

  // Line follower
  final Map<String, double> tuning = {for (final t in tunes) t.key: t.initial};
  bool lfrRunning = false;

  /// Sensor readings from the robot, each 0..1 (1 = on the line).
  final ValueNotifier<List<double>> sensors = ValueNotifier(const []);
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
    twoSticks = _prefs.getBool('twoSticks') ?? false;
    speedBar = _prefs.getBool('speedBar') ?? false;
    stickSpeed = _prefs.getBool('stickSpeed') ?? false;
    for (final t in tunes) {
      tuning[t.key] = (_prefs.getDouble('lfr.${t.key}') ?? t.initial).clamp(t.min, t.max);
    }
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
    addLog('TX', data.trim(), target == null ? '$label · offline' : label);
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
    if (line.startsWith('MODE: ')) {
      final following = line.endsWith('LFR');
      if (following != lfrRunning && (following || line.endsWith('RC'))) lfrRunning = following;
    }
    if (line.startsWith('IR:')) _readSensors(line.substring(3));
    if (line.startsWith('PID:')) _readTuning(line.substring(4));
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
  /// [power] is how far the stick is pushed (0..1), used with [stickSpeed].
  void drive(String d, {double? power}) {
    var faster = false;
    if (stickSpeed && d != 's' && power != null) {
      final level = (power * 10).ceil().clamp(1, 10);
      if (level != stickLevel) {
        stickLevel = level;
        faster = true;
        _sendLevel(level); // before the direction, so the car starts at the right speed
      }
    }
    if (d == 's') stickLevel = null;
    // Many car sketches only use a new speed with the next direction, so repeat it.
    if (d == carDir && !faster) return;
    carDir = d;
    send(_cmd('car', d), commandNames[d]!);
  }

  /// Left stick of the two-stick layout: 'f', 'b' or '' (released).
  void throttle(String v, double power) {
    _throttle = v == 's' ? '' : v;
    _throttlePower = power;
    _driveSticks();
  }

  /// Right stick of the two-stick layout: 'l', 'r' or '' (released).
  void steer(String h, double power) {
    _steer = h == 's' ? '' : h;
    _steerPower = power;
    _driveSticks();
  }

  void _driveSticks() {
    final d = '$_throttle$_steer';
    drive(d.isEmpty ? 's' : d, power: _throttle.isNotEmpty ? _throttlePower : _steerPower);
    notifyListeners();
  }

  /// Always sends Stop, even if the app thinks the car is already stopped.
  void stopCar() {
    _throttle = _steer = '';
    stickLevel = null;
    carDir = 's';
    send(_cmd('car', 's'), commandNames['s']!);
  }

  void setSpeed(String value) {
    speedLevel = presets[value]!;
    send(_cmd('car', value), commandNames[value]!);
  }

  /// Speed bar.
  void setSpeedLevel(int level) {
    if (level == speedLevel) return;
    speedLevel = level;
    _sendLevel(level);
    if (carDir != 's') send(_cmd('car', carDir), commandNames[carDir]!);
  }

  void _sendLevel(int level) {
    final chars = _cmd('car', 'levels');
    if (chars.isEmpty) return;
    final i = (level * (chars.length - 1) / 10).round();
    send(chars[i], 'Speed ${level * 10}%');
  }

  void setCarOption(String option, bool on) {
    stopCar();
    if (option == 'twoSticks') twoSticks = on;
    if (option == 'speedBar') speedBar = on;
    if (option == 'stickSpeed') {
      stickSpeed = on;
      if (!on) _sendLevel(speedLevel); // back to the chosen speed
    }
    _prefs.setBool(option, on);
    notifyListeners();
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
    if (d == dogDir) return;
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

  // ---------- Line follower ----------
  /// The robot reads commands line by line.
  void _lfr(String key, [String value = '']) => send('${_cmd('lfr', key)}$value\n', commandNames[key]!);

  void lfrStart() {
    lfrRunning = true;
    _lfr('go');
  }

  void lfrStop() {
    lfrRunning = false;
    _lfr('halt');
  }

  void lfrCommand(String key) => _lfr(key);

  /// Moves a slider without sending anything yet.
  void previewTune(Tune t, double value) {
    tuning[t.key] = double.parse(value.clamp(t.min, t.max).toStringAsFixed(t.digits));
    notifyListeners();
  }

  void setTune(Tune t, double value) {
    previewTune(t, value);
    _prefs.setDouble('lfr.${t.key}', tuning[t.key]!);
    _lfr(t.key == 'spin' ? 'spinSpeed' : t.key, t.format(tuning[t.key]!));
  }

  void _readSensors(String text) {
    final body = text.trim();
    final List<double> raw = RegExp(r'^[01]+$').hasMatch(body)
        ? [for (final c in body.split('')) c == '1' ? 1.0 : 0.0]
        : [for (final part in body.split(',')) double.tryParse(part.trim()) ?? 0];
    if (raw.isEmpty || raw.length > 16) return;
    final top = raw.reduce(math.max);
    final full = top > 1023 ? 4095.0 : top > 1 ? 1023.0 : 1.0; // ESP32, Arduino or digital
    sensors.value = [for (final v in raw) (v / full).clamp(0.0, 1.0)];
  }

  /// "PID:kp=1.0,ki=0,kd=1.0,speed=160,spin=180" sent by the robot.
  void _readTuning(String text) {
    for (final pair in text.split(',')) {
      final parts = pair.split('=');
      final value = parts.length == 2 ? double.tryParse(parts[1].trim()) : null;
      if (value == null || !value.isFinite) continue;
      for (final t in tunes) {
        if (t.key == parts[0].trim()) {
          tuning[t.key] = value.clamp(t.min, t.max);
          _prefs.setDouble('lfr.${t.key}', tuning[t.key]!);
        }
      }
    }
    notifyListeners();
  }

  /// The current values as lines to paste into an Arduino sketch.
  String arduinoCode() => [
        '// Line follower values tuned with ZanGo (paste into config.h)',
        for (final t in tunes) '#define ${t.code} ${t.format(tuning[t.key]!)}',
      ].join('\n');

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
      if (lfrRunning) lfrStop();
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
    _throttle = _steer = '';
    if (carDir != 's') drive('s');
    if (lfrRunning) lfrStop();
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
