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
  AppInfo('dog', 'Dog', 'Robo Dog', 'Walk & dance', 'dog'),
  AppInfo('lfr', 'LFR', 'Line Follower', 'Tune & calibrate', 'lfr'),
  AppInfo('voice', 'Voice', 'Voice Assistant', 'Talk & control', 'mic'),
  AppInfo('panel', 'Panel', 'My Panel', 'Build your own', 'panel'),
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

  Widget _tile(String image, String title, String? subtitle, VoidCallback? onTap) => Panel(
        onTap: onTap,
        padding: const EdgeInsets.all(8),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Flexible(child: art(image, 88)),
          FittedBox(child: Text(title, style: _bold)),
          if (subtitle != null) Text(subtitle, textAlign: TextAlign.center, style: const TextStyle(color: muted, fontSize: 12)),
        ]),
      );

  Widget _mascot(double size, {required bool column}) {
    final picture = Image.asset('assets/mascot.png', width: size, height: size, cacheWidth: 288, semanticLabel: 'ZAN Tech robot mascot');
    final words = Column(crossAxisAlignment: column ? CrossAxisAlignment.center : CrossAxisAlignment.start, children: [
      Text(_greetings[_greeting], textAlign: column ? TextAlign.center : TextAlign.start, style: _bold.copyWith(fontSize: column ? 15 : 18)),
      const Text('Pick one to start.', style: TextStyle(color: muted)),
    ]);
    return Panel(
      onTap: () => setState(() => _greeting = (_greeting + 1) % _greetings.length),
      padding: const EdgeInsets.all(12),
      child: column
          ? Center(child: FittedBox(fit: BoxFit.scaleDown, child: SizedBox(width: 150, child: Column(children: [picture, words]))))
          : Row(spacing: 16, children: [picture, Expanded(child: words)]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final games = [
      for (final a in apps) (a.art, a.title, a.subtitle, () => widget.onOpen(a.id)),
    ];
    if (isSideways(MediaQuery.sizeOf(context))) {
      // Everything on one screen: no scrolling while the phone lies flat.
      Widget row(List<Widget> tiles) => Expanded(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [for (final t in tiles) Expanded(child: t)]));
      final tiles = [for (final g in games) _tile(g.$1, g.$2, null, g.$4), _tile('more', 'More', null, null)];
      return Padding(
        padding: const EdgeInsets.fromLTRB(12, 2, 12, 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
          Expanded(flex: 2, child: _mascot(96, column: true)),
          Expanded(flex: 7, child: Column(spacing: 8, children: [row(tiles.sublist(0, 3)), row(tiles.sublist(3))])),
        ]),
      );
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
            _mascot(96, column: false),
            LayoutBuilder(builder: (context, box) {
              final columns = box.maxWidth >= 640 ? 3 : 2;
              final width = (box.maxWidth - 12 * (columns - 1)) / columns;
              Widget cell(Widget child) => SizedBox(width: width, height: 168 * MediaQuery.textScalerOf(context).scale(1), child: child);
              return Wrap(spacing: 12, runSpacing: 12, children: [
                for (final g in games) cell(_tile(g.$1, g.$2, g.$3, g.$4)),
                cell(_tile('more', 'More', 'Coming soon', null)),
              ]);
            }),
          ]),
        ),
      ),
    );
  }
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
            _badge(m.speed.isEmpty ? '${m.speedLevel * 10}%' : m.speed.toUpperCase()),
          ]),
          Expanded(
            child: CarArena(
                direction: m.carDir, speed: m.speedLevel,
                front: m.lamps['front']!, rear: m.lamps['rear']!, hazard: m.lamps['hazard']!),
          ),
          // Sideways, these switches sit in the top bar instead.
          if (!isSideways(MediaQuery.sizeOf(context))) CarOptions(model: m),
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

  Widget _speed(double height) {
    if (!m.speedBar) {
      return Segmented(
          options: const {'low': 'Low', 'med': 'Med', 'turbo': 'Turbo'},
          selected: m.speed, onSelect: m.setSpeed, height: height, dark: true);
    }
    final level = m.speedLevel;
    return Container(
      height: height + 8,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(color: low, borderRadius: BorderRadius.circular(16)),
      child: Row(spacing: 8, children: [
        const Icon(Icons.speed, size: 20),
        Expanded(
          child: SliderTheme(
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
    Widget lamp(String key, String picture, String label) => TileButton(
        picture: picture, label: label, height: height, showLabel: labels,
        selected: m.lamps[key]!, onTap: () => m.setLamp(key, !m.lamps[key]!));
    final buttons = [
      lamp('front', 'light', 'Lights'),
      TileButton(picture: 'horn', label: 'Horn', height: height, showLabel: labels, selected: m.horn, onHold: m.setHorn),
      lamp('rear', 'backlight', 'Back'),
      lamp('hazard', 'blink', 'Blink'),
      // Computers have no tilt sensor.
      if (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS)
        TileButton(picture: 'tilt', label: 'Tilt', height: height, showLabel: labels, selected: _tilt != null, onTap: _toggleTilt),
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

  Widget _stick(double size) => m.buttonPad
      ? DPad(size: size, ways: 8, direction: m.carDir, onChanged: m.drive)
      : Joystick(size: size, ways: 8, direction: m.carDir, onChanged: m.drive);

  Widget _half(Key key, String label, Axis axis, double size, String direction, ValueChanged<String> onChanged) => m.buttonPad
      ? DPad(key: key, label: label, size: size, ways: 4, axis: axis, direction: direction, onChanged: onChanged)
      : Joystick(key: key, label: label, size: size, ways: 4, axis: axis, direction: direction, onChanged: onChanged);

  Widget _throttleStick(double size) => _half(const ValueKey('throttle'), 'Forward and back', Axis.vertical, size,
      m.carDir.startsWith('f') ? 'f' : m.carDir.startsWith('b') ? 'b' : 's', m.throttle);

  Widget _steerStick(double size) => _half(const ValueKey('steer'), 'Left and right', Axis.horizontal, size,
      m.carDir.endsWith('l') ? 'l' : m.carDir.endsWith('r') ? 'r' : 's', m.steer);

  @override
  Widget build(BuildContext context) {
    final sideways = isSideways(MediaQuery.sizeOf(context));
    return LayoutBuilder(builder: (context, box) {
      if (sideways && m.twoSticks) {
        // One stick under each thumb.
        final size = math.max(96.0, math.min(box.maxHeight * .72, math.min(box.maxWidth * .28, 230.0)));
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
        final stick = Align(alignment: Alignment.bottomCenter, child: _stick(math.max(120, math.min(box.maxHeight * .78, math.min(box.maxWidth * .32, 240)))));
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

/// Joystick or arrow buttons, in the top bar of a flat phone.
class PadSwitch extends StatelessWidget {
  const PadSwitch({super.key, required this.model});
  final AppModel model;

  @override
  Widget build(BuildContext context) => FilterChip(
        label: const Text('Buttons', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
        selected: model.buttonPad,
        onSelected: model.setButtonPad,
      );
}

/// On/off switches for the way the car is driven.
class CarOptions extends StatelessWidget {
  const CarOptions({super.key, required this.model});
  final AppModel model;

  Widget _option(IconData icon, String label, bool on, VoidCallback onTap) => Semantics(
        button: true,
        toggled: on,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(color: on ? emeraldContainer : navy, borderRadius: BorderRadius.circular(99), border: Border.all(color: const Color(0x55FFFFFF))),
            child: Row(spacing: 4, children: [
              Icon(icon, size: 15, color: on ? onEmerald : Colors.white),
              Text(label, style: TextStyle(color: on ? onEmerald : Colors.white, fontSize: 12, fontWeight: FontWeight.w800)),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(mainAxisSize: MainAxisSize.min, spacing: 6, children: [
          _option(Icons.open_with, 'Buttons', model.buttonPad, () => model.setButtonPad(!model.buttonPad)),
          _option(Icons.gamepad_outlined, '2 Hands', model.twoSticks, () => model.setCarOption('twoSticks', !model.twoSticks)),
          _option(Icons.linear_scale, 'Speed bar', model.speedBar, () => model.setCarOption('speedBar', !model.speedBar)),
        ]),
      );
}

// ================= Robo dog =================
const _tricks = ['wave', 'sit', 'dance', 'moon', 'spin', 'bounce'];

class DogScreen extends StatelessWidget {
  const DogScreen({super.key, required this.model});
  final AppModel model;

  List<Widget> _trickButtons(BuildContext context) {
    final m = model;
    return [
      for (final key in _tricks)
        TileButton(picture: key, label: commandNames[key]!, height: 88, badge: needsFirmware.contains(key) ? 'new code' : null, onTap: () => m.trick(key)),
      for (var i = 0; i < m.customMoves.length; i++)
        Stack(fit: StackFit.expand, children: [
          TileButton(picture: 'star', label: m.customMoves[i].name, height: 88, onTap: () => m.customTrick(m.customMoves[i])),
          Positioned(top: 0, right: 0, child: IconButton(tooltip: 'Remove ${m.customMoves[i].name}', icon: const Icon(Icons.close, size: 16, color: red), onPressed: () => m.removeMove(i))),
        ]),
    ];
  }

  Widget _stop(double height) => SizedBox(
        height: height,
        child: FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: red, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
          onPressed: model.dogStop,
          icon: const Icon(Icons.stop_circle_outlined),
          label: const Text('Stop'),
        ),
      );

  Widget _walker(double size) => model.buttonPad
      ? DPad(size: size, ways: 4, direction: model.dogDir, onChanged: model.dogWalk)
      : Joystick(size: size, ways: 4, direction: model.dogDir, onChanged: model.dogWalk);

  Widget _posture() => Segmented(options: const {'stand': 'Stand', 'crouch': 'Crouch', 'bow': 'Play Bow'}, selected: model.posture, onSelect: model.setPosture);

  Widget _stage(double? height) {
    final m = model;
    final dog = DogStage(pose: m.pose);
    return Panel(
      color: navy,
      padding: const EdgeInsets.all(10),
      child: Column(children: [
        Text(m.poseTitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: _bold.copyWith(color: Colors.white, fontSize: 17)),
        Text(m.poseSub, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: emeraldContainer, fontSize: 11)),
        if (height == null) Expanded(child: SizedBox(width: double.infinity, child: dog)) else SizedBox(height: height, width: double.infinity, child: dog),
      ]),
    );
  }

  /// Phone lying flat: stick on the left, dog in the middle, tricks on the right.
  Widget _controller(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final size = math.max(100.0, math.min(box.maxHeight * .72, math.min(box.maxWidth * .27, 220.0)));
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
            Align(alignment: Alignment.bottomCenter, child: _walker(size)),
            Expanded(child: Column(spacing: 6, children: [Expanded(child: _stage(null)), _posture()])),
            SizedBox(
              width: math.max(130.0, box.maxWidth * .3),
              child: Column(spacing: 6, children: [
                Expanded(
                  child: GridView.extent(
                    padding: EdgeInsets.zero,
                    maxCrossAxisExtent: 130,
                    mainAxisSpacing: 6,
                    crossAxisSpacing: 6,
                    childAspectRatio: 1.15,
                    children: [
                      ..._trickButtons(context),
                      TileButton(icon: Icons.add, label: 'Add move', height: 88, onTap: () => showAddMove(context, model)),
                    ],
                  ),
                ),
                _stop(44),
              ]),
            ),
          ]),
        );
      });

  @override
  Widget build(BuildContext context) {
    final m = model;
    final screen = MediaQuery.sizeOf(context);
    if (isSideways(screen)) return _controller(context);
    final walk = Panel(
      child: Column(spacing: 8, children: [
        const Align(alignment: Alignment.centerLeft, child: Text('Walk', style: _bold)),
        Segmented(
            options: const {'stick': 'Joystick', 'buttons': 'Buttons'},
            selected: m.buttonPad ? 'buttons' : 'stick',
            onSelect: (v) => m.setButtonPad(v == 'buttons')),
        _walker(180),
      ]),
    );
    final posture = Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 8, children: [
      const Text('Posture Preset', style: _bold),
      _posture(),
    ]);
    final tricks = LayoutBuilder(builder: (context, box) {
      final width = (box.maxWidth - 12) / 2;
      Widget cell(Widget child) => SizedBox(width: width, height: 88, child: child);
      return Wrap(spacing: 12, runSpacing: 12, children: [
        for (final b in _trickButtons(context)) cell(b),
        cell(_stop(88)),
      ]);
    });
    return _twoColumns(context, [
      _stage(math.min(260.0, screen.height * .3)),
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
    const appliances = [('light', 'Light', 'lamp'), ('fan', 'Fan', 'fan'), ('plug', 'Plug', 'plug')];
    final sideways = isSideways(MediaQuery.sizeOf(context));
    final talk = Panel(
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
    );
    final controls = <Widget>[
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
        for (final (key, label, picture) in appliances)
          Expanded(
            child: TileButton(
              picture: picture,
              label: '$label ${m.devices[key]! ? 'ON' : 'OFF'}',
              height: 96,
              selected: m.devices[key]!,
              onTap: () => m.setDevice(key, !m.devices[key]!),
            ),
          ),
      ]),
    ];
    if (!sideways) return _twoColumns(context, [talk], controls);
    // Phone lying flat: the big mic under one thumb, the switches under the other.
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
        Expanded(child: FittedBox(fit: BoxFit.scaleDown, child: SizedBox(width: 320, child: talk))),
        Expanded(child: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: controls))),
      ]),
    );
  }
}
