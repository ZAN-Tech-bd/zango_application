import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'dart:async';

import '../model.dart';
import 'robots.dart';
import 'sheets.dart';
import 'widgets.dart';

/// Every app on the Hub. Add a new one here and give it a screen.
class AppInfo {
  const AppInfo(this.id, this.name, this.title, this.subtitle, this.art);
  final String id, name, title, subtitle, art;
}

const apps = [
  AppInfo('car', 'RC Car', 'RC Car', 'Drive & steer', 'car'),
  AppInfo('dog', 'Robo Dog', 'Robo Dog', 'Walk & dance', 'dog'),
  AppInfo('lfr', 'LFR', 'Line Follower', 'Tune & calibrate', 'lfr'),
  AppInfo('voice', 'Voice', 'Voice Assistant', 'Talk & control', 'mic'),
];

bool isSideways(Size s) => s.width > s.height && s.height < 520;

const _bold = TextStyle(fontWeight: FontWeight.w800, fontSize: 16);

Widget _twoColumns(BuildContext context, List<Widget> left, List<Widget> right) {
  Widget column(List<Widget> c) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: c);
  return LayoutBuilder(
    builder: (context, box) => SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: box.maxWidth >= 640
              ? Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 16, children: [
                  Expanded(child: column(left)),
                  Expanded(child: column(right)),
                ])
              : column([...left, ...right]),
        ),
      ),
    ),
  );
}

// ================= Hub =================
class HubScreen extends StatefulWidget {
  const HubScreen({super.key, required this.onOpen});
  final ValueChanged<String> onOpen;
  @override
  State<HubScreen> createState() => _HubScreenState();
}

class _HubScreenState extends State<HubScreen> {
  static const _greetings = ['Hi! Ready to play?', "Hi! I'm Zan Bot!", "Let's play!", 'Remember to connect first!'];
  int _greeting = 0;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
              Panel(
                onTap: () => setState(() => _greeting = (_greeting + 1) % _greetings.length),
                child: Row(spacing: 16, children: [
                  Image.asset('assets/mascot.png', width: 96, height: 96, cacheWidth: 288, semanticLabel: 'ZAN Tech robot mascot'),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(_greetings[_greeting], style: _bold.copyWith(fontSize: 18)),
                      const Text('Pick one to start.', style: TextStyle(color: muted)),
                    ]),
                  ),
                ]),
              ),
              LayoutBuilder(builder: (context, box) {
                final columns = box.maxWidth >= 640 ? 4 : 2;
                final width = (box.maxWidth - 12 * (columns - 1)) / columns;
                Widget tile(String image, String title, String subtitle, VoidCallback? onTap) => SizedBox(
                      width: width,
                      child: Panel(
                        onTap: onTap,
                        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
                        child: Column(children: [
                          art(image, math.min(96, width * .65)),
                          FittedBox(child: Text(title, style: _bold)),
                          Text(subtitle, textAlign: TextAlign.center, style: const TextStyle(color: muted, fontSize: 12)),
                        ]),
                      ),
                    );
                return Wrap(spacing: 12, runSpacing: 12, children: [
                  for (final a in apps) tile(a.art, a.title, a.subtitle, () => widget.onOpen(a.id)),
                  tile('more', 'More', 'Coming soon', null),
                ]);
              }),
            ]),
          ),
        ),
      );
}

// ================= RC car =================
class CarScreen extends StatefulWidget {
  const CarScreen({super.key, required this.model});
  final AppModel model;
  @override
  State<CarScreen> createState() => _CarScreenState();
}

class _CarScreenState extends State<CarScreen> {
  StreamSubscription<AccelerometerEvent>? _tilt;
  AppModel get m => widget.model;

  void _toggleTilt() {
    if (_tilt != null) {
      _tilt!.cancel();
      setState(() => _tilt = null);
      m.drive('s');
      return;
    }
    final landscape = MediaQuery.orientationOf(context) == Orientation.landscape;
    setState(() {
      _tilt = accelerometerEventStream(samplingPeriod: SensorInterval.uiInterval).listen((e) {
        // Gravity in m/s2. Held at a comfortable 30 degrees is the neutral position.
        final roll = landscape ? e.y : -e.x;
        final pitch = (landscape ? e.x.abs() : e.y) - 4.9;
        final v = pitch < -2.4 ? 'f' : pitch > 3 ? 'b' : '';
        final h = roll < -2.8 ? 'l' : roll > 2.8 ? 'r' : '';
        m.drive('$v$h'.isEmpty ? 's' : '$v$h');
      }, onError: (Object _) {
        _toggleTilt();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('This device has no tilt sensor')));
      });
    });
  }

  @override
  void dispose() {
    _tilt?.cancel();
    super.dispose();
  }

  Widget _arena() => Panel(
        color: navy,
        padding: const EdgeInsets.all(10),
        child: Column(children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            _badge(m.horn ? 'BEEP BEEP!' : m.carDir == 's' ? 'STOPPED' : commandNames[m.carDir]!.toUpperCase()),
            _badge(m.stickSpeed ? '${(m.stickLevel ?? 0) * 10}%' : m.speed.isEmpty ? '${m.speedLevel * 10}%' : m.speed.toUpperCase()),
          ]),
          Expanded(
            child: CarArena(
                direction: m.carDir, speed: m.stickSpeed ? m.stickLevel ?? m.speedLevel : m.speedLevel,
                front: m.lamps['front']!, rear: m.lamps['rear']!, hazard: m.lamps['hazard']!),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(spacing: 6, children: [
              _option('twoSticks', Icons.gamepad_outlined, '2 Sticks', m.twoSticks),
              _option('speedBar', Icons.linear_scale, 'Speed bar', m.speedBar),
              _option('stickSpeed', Icons.speed, 'Stick speed', m.stickSpeed),
            ]),
          ),
        ]),
      );

  Widget _badge(String text) => Flexible(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(color: const Color(0x26FFFFFF), borderRadius: BorderRadius.circular(99)),
          child: Text(text,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
        ),
      );

  /// An on/off switch for the way the car is driven, shown on the arena.
  Widget _option(String key, IconData icon, String label, bool on) => Semantics(
        button: true,
        toggled: on,
        child: GestureDetector(
          onTap: () => m.setCarOption(key, !on),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(color: on ? emeraldContainer : const Color(0x26FFFFFF), borderRadius: BorderRadius.circular(99)),
            child: Row(spacing: 4, children: [
              Icon(icon, size: 15, color: on ? onEmerald : Colors.white),
              Text(label, style: TextStyle(color: on ? onEmerald : Colors.white, fontSize: 12, fontWeight: FontWeight.w800)),
            ]),
          ),
        ),
      );

  Widget _speed(double height) {
    if (!m.speedBar && !m.stickSpeed) {
      return Segmented(
          options: const {'low': 'Low', 'med': 'Med', 'turbo': 'Turbo'},
          selected: m.speed, onSelect: m.setSpeed, height: height, dark: true);
    }
    final level = m.stickSpeed ? m.stickLevel ?? 0 : m.speedLevel;
    return Container(
      height: height + 8,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(color: low, borderRadius: BorderRadius.circular(16)),
      child: Row(spacing: 8, children: [
        const Icon(Icons.speed, size: 20),
        Expanded(
          // With stick speed on, the bar only shows how fast the car is going.
          child: m.stickSpeed
              ? LinearProgressIndicator(value: level / 10, minHeight: 10, borderRadius: BorderRadius.circular(99), color: red)
              : SliderTheme(
                  data: const SliderThemeData(trackHeight: 10, activeTrackColor: navy, thumbColor: red),
                  child: Slider(
                    value: level.toDouble(), max: 10, divisions: 10, label: '${level * 10}%',
                    onChanged: (v) => m.setSpeedLevel(v.round()),
                  ),
                ),
        ),
        Text('${level * 10}%', style: const TextStyle(fontWeight: FontWeight.w800)),
      ]),
    );
  }

  Widget _actions(double height, bool labels) {
    Widget lamp(String key, IconData icon, String label) => TileButton(
        icon: icon, label: label, height: height, showLabel: labels,
        selected: m.lamps[key]!, onTap: () => m.setLamp(key, !m.lamps[key]!));
    final buttons = [
      lamp('front', Icons.lightbulb_outline, 'Lights'),
      TileButton(icon: Icons.campaign_outlined, label: 'Horn', height: height, showLabel: labels, selected: m.horn, onHold: m.setHorn),
      lamp('rear', Icons.wb_incandescent_outlined, 'Back'),
      lamp('hazard', Icons.warning_amber, 'Blink'),
      // Computers have no tilt sensor.
      if (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS)
        TileButton(icon: Icons.screen_rotation, label: 'Tilt', height: height, showLabel: labels, selected: _tilt != null, onTap: _toggleTilt),
    ];
    return Row(spacing: 6, children: [for (final b in buttons) Expanded(child: b)]);
  }

  Widget _round(IconData icon, String label, Color color, Color on, VoidCallback onTap, double size) => Material(
        color: color,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: size, height: size,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(icon, color: on, size: 22),
                  Text(label, style: TextStyle(color: on, fontSize: 11, fontWeight: FontWeight.w800)),
                ]),
              ),
            ),
          ),
        ),
      );

  Widget _stop(double size) => _round(Icons.stop_circle_outlined, 'STOP', red, Colors.white, () {
        if (_tilt != null) _toggleTilt();
        m.stopCar();
      }, size);

  Widget _hand(double size) => _round(Icons.swap_horiz, 'Hand', low, muted, m.toggleHand, size);

  Widget _stick(double size) => Joystick(
      size: size, ways: 8, direction: m.carDir,
      // With stick speed on, the push distance also counts.
      onChanged: m.stickSpeed ? (_) {} : m.drive,
      onPower: m.stickSpeed ? (d, p) => m.drive(d, power: p) : null);

  Widget _throttleStick(double size) => Joystick(
      key: const ValueKey('throttle'), label: 'Forward and back', size: size, ways: 4, axis: Axis.vertical,
      direction: m.carDir.startsWith('f') ? 'f' : m.carDir.startsWith('b') ? 'b' : 's',
      onChanged: (_) {}, onPower: m.throttle);

  Widget _steerStick(double size) => Joystick(
      key: const ValueKey('steer'), label: 'Left and right', size: size, ways: 4, axis: Axis.horizontal,
      direction: m.carDir.endsWith('l') ? 'l' : m.carDir.endsWith('r') ? 'r' : 's',
      onChanged: (_) {}, onPower: m.steer);

  @override
  Widget build(BuildContext context) {
    final sideways = isSideways(MediaQuery.sizeOf(context));
    return LayoutBuilder(builder: (context, box) {
      if (sideways && m.twoSticks) {
        // One stick under each thumb.
        final size = math.max(110.0, math.min(box.maxHeight * .6, math.min(box.maxWidth * .26, 200.0)));
        Widget side(Widget stick) => Align(alignment: Alignment.bottomCenter, child: stick);
        final sticks = [side(_throttleStick(size)), side(_steerStick(size))];
        if (m.leftHanded) sticks.insert(0, sticks.removeLast());
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
            sticks[0],
            Expanded(
              child: Column(spacing: 6, children: [
                Expanded(child: _arena()),
                _speed(30),
                _actions(40, box.maxWidth > 700),
                Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [_stop(52), _hand(52)]),
              ]),
            ),
            sticks[1],
          ]),
        );
      }
      if (sideways) {
        // Gamepad: stick under one thumb, STOP under the other.
        final stick = Align(alignment: Alignment.bottomCenter, child: _stick(math.max(120, math.min(box.maxHeight * .65, math.min(box.maxWidth * .3, 210)))));
        final buttons = Column(mainAxisAlignment: MainAxisAlignment.end, spacing: 10, children: [_stop(72), _hand(52)]);
        final middle = Expanded(
          child: Column(spacing: 6, children: [
            Expanded(child: _arena()),
            _speed(30),
            _actions(40, box.maxWidth > 560),
          ]),
        );
        final children = [buttons, middle, stick];
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: m.leftHanded ? children.reversed.toList() : children),
        );
      }
      final wide = box.maxWidth >= 640;
      final compact = box.maxHeight < 520;
      final width = wide ? box.maxWidth * .45 : box.maxWidth;
      // Leave room for the two round buttons and the screen padding.
      final room = width - 58 - 62 - 48;
      final stickSize = math.max(120.0, [wide ? 250.0 : 230.0, width * .56, room, box.maxHeight * (wide ? .42 : .34)].reduce(math.min));
      // Two sticks share the width with STOP and Hand between them.
      final twin = math.max(100.0, [wide ? 200.0 : 190.0, (math.min(width, wide ? 440.0 : width) - 62 - 48) / 2, box.maxHeight * (wide ? .42 : .3)].reduce(math.min));
      final middle = Column(spacing: 8, mainAxisSize: MainAxisSize.min, children: [_stop(62), _hand(52)]);
      final padRow = m.twoSticks
          ? [_steerStick(twin), middle, _throttleStick(twin)]
          : [_hand(58), _stick(stickSize), _stop(62)];
      final controller = Column(mainAxisAlignment: MainAxisAlignment.end, mainAxisSize: MainAxisSize.min, spacing: compact ? 6 : 10, children: [
        _speed(compact ? 30 : 38),
        _actions(compact ? 44 : 54, true),
        // Right hand: STOP sits left of the stick, out of the way of the thumb.
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: m.leftHanded ? padRow : padRow.reversed.toList()),
      ]);
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: wide
            ? Row(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
                Expanded(child: _arena()),
                Expanded(child: Align(alignment: Alignment.bottomCenter, child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 440), child: controller))),
              ])
            : Column(spacing: compact ? 6 : 10, children: [Expanded(child: _arena()), controller]),
      );
    });
  }
}

// ================= Robo dog =================
const _tricks = [
  ('wave', Icons.waving_hand_outlined),
  ('sit', Icons.pets),
  ('dance', Icons.music_note),
  ('moon', Icons.nightlight_outlined),
  ('spin', Icons.threesixty),
  ('bounce', Icons.celebration_outlined),
];

class DogScreen extends StatelessWidget {
  const DogScreen({super.key, required this.model});
  final AppModel model;

  @override
  Widget build(BuildContext context) {
    final m = model;
    final screen = MediaQuery.sizeOf(context);
    final stageHeight = isSideways(screen) ? math.max(90.0, screen.height - 190) : math.min(260.0, screen.height * .3);
    final stage = Panel(
      color: navy,
      child: Column(children: [
        Row(children: [
          Expanded(child: Text(m.poseTitle, style: _bold.copyWith(color: Colors.white, fontSize: 18))),
          Flexible(
              child: Text(m.poseSub,
                  textAlign: TextAlign.end, style: const TextStyle(color: emeraldContainer, fontSize: 11))),
        ]),
        SizedBox(height: stageHeight, width: double.infinity, child: DogStage(pose: m.pose)),
      ]),
    );
    final walk = Panel(
      child: Column(spacing: 8, children: [
        const Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text('Walk', style: _bold),
          Flexible(child: Text('Drag to walk', textAlign: TextAlign.end, style: TextStyle(color: muted, fontSize: 12))),
        ]),
        Joystick(size: isSideways(screen) ? 140 : 180, ways: 4, direction: m.dogDir, onChanged: m.dogWalk),
      ]),
    );
    final posture = Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 8, children: [
      const Text('Posture Preset', style: _bold),
      Segmented(options: const {'stand': 'Stand', 'crouch': 'Crouch', 'bow': 'Play Bow'}, selected: m.posture, onSelect: m.setPosture),
    ]);
    final tricks = LayoutBuilder(builder: (context, box) {
      final width = (box.maxWidth - 12) / 2;
      Widget cell(Widget child) => SizedBox(width: width, child: child);
      return Wrap(spacing: 12, runSpacing: 12, children: [
        for (final (key, icon) in _tricks)
          cell(TileButton(icon: icon, label: commandNames[key]!, height: 88, badge: needsFirmware.contains(key) ? 'new code' : null, onTap: () => m.trick(key))),
        for (var i = 0; i < m.customMoves.length; i++)
          cell(Stack(children: [
            TileButton(icon: Icons.star_outline, label: m.customMoves[i].name, height: 88, onTap: () => m.customTrick(m.customMoves[i])),
            Positioned(top: 0, right: 0, child: IconButton(tooltip: 'Remove ${m.customMoves[i].name}', icon: const Icon(Icons.close, size: 16, color: red), onPressed: () => m.removeMove(i))),
          ])),
        cell(SizedBox(
          height: 88,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: red, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
            onPressed: m.dogStop,
            icon: const Icon(Icons.stop_circle_outlined),
            label: const Text('Stop'),
          ),
        )),
      ]);
    });
    return _twoColumns(context, [
      stage,
      walk,
      posture,
    ], [
      const Text('Dance & Tricks', style: _bold),
      tricks,
      OutlinedButton.icon(onPressed: () => showAddMove(context, m), icon: const Icon(Icons.add), label: const Text('Add your own move')),
      const Text('Moves marked “new code” and Crouch, Play Bow need to be added to the robot firmware first.', style: TextStyle(color: muted, fontSize: 12)),
    ]);
  }
}

// ================= Voice + smart home =================
class VoiceScreen extends StatefulWidget {
  const VoiceScreen({super.key, required this.model});
  final AppModel model;
  @override
  State<VoiceScreen> createState() => _VoiceScreenState();
}

class _VoiceScreenState extends State<VoiceScreen> {
  static const _idleTitle = 'Tap the mic & speak';
  static const _idleSub = 'Or tap a command chip to try it right now!';
  final _speech = SpeechToText();
  bool _listening = false;
  String _title = _idleTitle, _sub = _idleSub;

  void _show(String title, String sub, [bool listening = false]) {
    if (mounted) {
      setState(() {
        _title = title;
        _sub = sub;
        _listening = listening;
      });
    }
  }

  void _run(String text) => _show('“$text”', widget.model.runVoice(text) ?? "I didn't catch that. Please try again.");

  Future<void> _mic() async {
    if (_listening) {
      await _speech.stop();
      return _show(_idleTitle, _idleSub);
    }
    const unavailable = 'Allow the microphone, or tap a command chip.';
    try {
      final ok = await _speech.initialize(
        onError: (_) => _show("Didn't hear that", 'Tap the mic and try again.'),
        onStatus: (s) {
          if (s == 'done' && _listening) _show(_idleTitle, _idleSub);
        },
      );
      if (!ok) return _show('Mic not available here', unavailable);
      _show('Listening...', 'Say "Forward", "Do a dance", or "Stop"', true);
      await _speech.listen(
        listenOptions: SpeechListenOptions(localeId: 'en_US'),
        onResult: (r) {
          if (r.finalResult) _run(r.recognizedWords);
        },
      );
    } catch (_) {
      _show('Mic not available here', unavailable);
    }
  }

  @override
  void dispose() {
    _speech.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.model;
    const appliances = [('light', 'Light', Icons.lightbulb), ('fan', 'Fan', Icons.mode_fan_off), ('plug', 'Plug', Icons.power)];
    return _twoColumns(context, [
      Panel(
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
        child: Column(spacing: 16, children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            padding: EdgeInsets.all(_listening ? 26 : 16),
            decoration: const BoxDecoration(color: redContainer, shape: BoxShape.circle),
            child: IconButton.filled(
              tooltip: 'Tap to speak',
              style: IconButton.styleFrom(backgroundColor: red, fixedSize: const Size(128, 128)),
              iconSize: 44,
              onPressed: _mic,
              icon: const Icon(Icons.mic),
            ),
          ),
          Column(children: [
            Text(_title, textAlign: TextAlign.center, style: _bold.copyWith(fontSize: 20)),
            Text(_sub, textAlign: TextAlign.center, style: const TextStyle(color: muted)),
          ]),
        ]),
      ),
    ], [
      const Text('Try Saying', textAlign: TextAlign.center, style: _bold),
      Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
        for (final c in ['Forward', 'Do a dance', 'Headlights on', 'Light on', 'Fan on', 'Stop'])
          ActionChip(label: Text('“$c”'), backgroundColor: c == 'Stop' ? redContainer : Colors.white, onPressed: () => _run(c)),
      ]),
      Row(children: [
        const Expanded(child: Text('Smart Home', style: _bold)),
        TextButton.icon(onPressed: m.allDevicesOff, icon: const Icon(Icons.power_settings_new), label: const Text('All off')),
      ]),
      Row(spacing: 8, children: [
        for (final (key, label, icon) in appliances)
          Expanded(
            child: TileButton(
              icon: icon,
              label: '$label ${m.devices[key]! ? 'ON' : 'OFF'}',
              height: 96,
              selected: m.devices[key]!,
              onTap: () => m.setDevice(key, !m.devices[key]!),
            ),
          ),
      ]),
    ]);
  }
}
