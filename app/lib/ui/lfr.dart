import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../model.dart';
import 'screens.dart' show isSideways;
import 'sheets.dart';
import 'widgets.dart';

const _bold = TextStyle(fontWeight: FontWeight.w800, fontSize: 16);

/// Line follower: run it, watch its sensors and tune it.
class LfrScreen extends StatelessWidget {
  const LfrScreen({super.key, required this.model});
  final AppModel model;

  @override
  Widget build(BuildContext context) {
    final m = model;
    final sideways = isSideways(MediaQuery.sizeOf(context));
    Widget big(String label, IconData icon, Color color, VoidCallback onPressed) => Expanded(
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
                backgroundColor: color,
                minimumSize: const Size(0, 56),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
            onPressed: onPressed,
            icon: Icon(icon),
            label: FittedBox(child: Text(label, style: _bold)),
          ),
        );

    final run = Panel(
      child: Column(spacing: 10, children: [
        Row(spacing: 10, children: [
          big('Start', Icons.play_arrow, const Color(0xFF006C49), m.lfrStart),
          big('Stop', Icons.stop, red, m.lfrStop),
        ]),
        Text(m.lfrRunning ? 'Following the line' : 'Stopped', style: const TextStyle(color: muted)),
      ]),
    );

    final sensors = Panel(
      color: navy,
      padding: EdgeInsets.all(sideways ? 10 : 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: sideways ? 4 : 10, children: [
        Row(children: [
          Expanded(
              child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text('Sensors', style: _bold.copyWith(color: Colors.white)))),
          Flexible(
            child: TextButton(
                style: TextButton.styleFrom(
                    foregroundColor: emeraldContainer,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    minimumSize: const Size(0, 36),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                onPressed: () => m.lfrCommand('cal'),
                child: const FittedBox(child: Text('Calibrate'))),
          ),
        ]),
        _sized(
          sideways,
          ValueListenableBuilder(
            valueListenable: m.sensors,
            builder: (context, values, _) => values.isEmpty
                ? const Center(
                    child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('No sensor data yet.\nConnect the robot.', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFFFFC9A8)))))
                : Row(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 6, children: [
                    for (var i = 0; i < values.length; i++)
                      Expanded(
                        child: Semantics(
                          label: 'Sensor ${i + 1}: ${(values[i] * 100).round()} percent',
                          child: Container(
                            alignment: Alignment.bottomCenter,
                            decoration: BoxDecoration(color: const Color(0x26FFFFFF), borderRadius: BorderRadius.circular(8)),
                            child: FractionallySizedBox(
                              widthFactor: 1,
                              heightFactor: values[i] < .06 ? .06 : values[i],
                              child: DecoratedBox(
                                  decoration: BoxDecoration(
                                      color: values[i] > .5 ? cyan : const Color(0xFF46598F), borderRadius: BorderRadius.circular(8))),
                            ),
                          ),
                        ),
                      ),
                  ]),
          ),
        ),
        if (!sideways) const Text('Left  ←   sensors   →  Right', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF8B9AC4), fontSize: 11)),
      ]),
    );

    final tuning = Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('Calibrate (PID)', style: _bold),
        for (final t in tunes) _TuneRow(model: m, tune: t),
        const SizedBox(height: 8),
        FilledButton.icon(
          onPressed: () => m.lfrCommand('save'),
          icon: const Icon(Icons.save_outlined),
          label: const Text('Save in robot'),
        ),
        Row(spacing: 8, children: [
          Expanded(child: OutlinedButton(onPressed: () => m.lfrCommand('get'), child: const Text('Read robot'))),
          Expanded(child: OutlinedButton(onPressed: () => m.lfrCommand('reset'), child: const Text('Defaults'))),
        ]),
        TextButton.icon(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: m.arduinoCode()));
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Copied. Paste it into your Arduino sketch.')));
            }
          },
          icon: const Icon(Icons.copy),
          label: const Text('Copy as Arduino code'),
        ),
        FilledButton.tonalIcon(
          onPressed: () => showRobotCode(context),
          icon: const Icon(Icons.code),
          label: const Text('Code for my robot'),
        ),
      ]),
    );

    if (sideways) {
      // Phone lying flat: Start and Stop under the left thumb, tuning on the right.
      return LayoutBuilder(
        builder: (context, box) => Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
            SizedBox(
              width: (box.maxWidth * .18).clamp(90.0, 160.0),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
                big('Start', Icons.play_arrow, const Color(0xFF006C49), m.lfrStart),
                big('Stop', Icons.stop, red, m.lfrStop),
                Text(m.lfrRunning ? 'Following' : 'Stopped', maxLines: 1, textAlign: TextAlign.center, style: const TextStyle(color: muted)),
              ]),
            ),
            Expanded(child: sensors),
            Expanded(child: SingleChildScrollView(child: tuning)),
          ]),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: box.maxWidth >= 640
                ? Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 16, children: [
                    Expanded(child: Column(spacing: 12, children: [run, sensors])),
                    Expanded(child: tuning),
                  ])
                : Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [run, sensors, tuning]),
          ),
        ),
      ),
    );
  }
}

/// The code a builder pastes into their own line follower sketch.
const robotCodeAsset = 'assets/zango_lfr_code.ino';

Future<void> showRobotCode(BuildContext context) async {
  final code = await rootBundle.loadString(robotCodeAsset);
  if (!context.mounted) return;
  await showSheet(
    context,
    'Code for my robot',
    Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
      const Text('Keep your own line follower code and add this to it, so this screen can tune it.\n'
          '1. Paste it at the top of your sketch.\n'
          '2. Put zangoBegin(); in setup().\n'
          '3. Put zangoUpdate(); at the start of loop(), and stop the motors while lineRunning is false.\n'
          '4. Use Kp, Ki, Kd, baseSpeed and spinSpeed in your motor code.'),
      Builder(
        builder: (context) => FilledButton.icon(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: code));
            if (context.mounted) Navigator.pop(context);
          },
          icon: const Icon(Icons.copy),
          label: const Text('Copy code'),
        ),
      ),
      Container(
        height: 220,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: navy, borderRadius: BorderRadius.circular(12)),
        child: SingleChildScrollView(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SelectableText(code, style: const TextStyle(color: Colors.white, fontFamily: 'monospace', fontSize: 11)),
          ),
        ),
      ),
    ]),
  );
}

Widget _sized(bool fill, Widget child) => fill ? Expanded(child: child) : SizedBox(height: 96, child: child);

/// Slider with - and + for fine steps. The value is sent when you let go.
class _TuneRow extends StatelessWidget {
  const _TuneRow({required this.model, required this.tune});
  final AppModel model;
  final Tune tune;

  @override
  Widget build(BuildContext context) {
    final t = tune;
    final value = model.tuning[t.key]!;
    Widget nudge(IconData icon, String label, double by) => IconButton.outlined(
        tooltip: '$label ${t.name}',
        visualDensity: VisualDensity.compact,
        onPressed: () => model.setTune(t, value + by),
        icon: Icon(icon, size: 18));
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(t.name, style: const TextStyle(fontWeight: FontWeight.w700))),
          Text(t.format(value), style: _bold),
        ]),
        Row(children: [
          nudge(Icons.remove, 'Lower', -t.step),
          Expanded(
            child: Slider(
              value: value,
              min: t.min,
              max: t.max,
              onChanged: (v) => model.previewTune(t, (v / t.step).round() * t.step),
              onChangeEnd: (v) => model.setTune(t, (v / t.step).round() * t.step),
            ),
          ),
          nudge(Icons.add, 'Raise', t.step),
        ]),
      ]),
    );
  }
}
