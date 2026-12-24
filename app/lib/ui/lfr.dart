import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../model.dart';
import 'widgets.dart';

const _bold = TextStyle(fontWeight: FontWeight.w800, fontSize: 16);

/// Line follower: run it, watch its sensors and tune it.
class LfrScreen extends StatelessWidget {
  const LfrScreen({super.key, required this.model});
  final AppModel model;

  @override
  Widget build(BuildContext context) {
    final m = model;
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
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
        Row(children: [
          Expanded(child: Text('Sensors', style: _bold.copyWith(color: Colors.white))),
          TextButton(
              style: TextButton.styleFrom(foregroundColor: emeraldContainer),
              onPressed: () => m.lfrCommand('cal'),
              child: const Text('Calibrate')),
        ]),
        SizedBox(
          height: 96,
          child: ValueListenableBuilder(
            valueListenable: m.sensors,
            builder: (context, values, _) => values.isEmpty
                ? const Center(
                    child: Text('No sensor data yet. Connect the robot.', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFFFFC9A8))))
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
        const Text('Left  ←   sensors   →  Right', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF8B9AC4), fontSize: 11)),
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
      ]),
    );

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
