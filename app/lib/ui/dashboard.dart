import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../model.dart';
import '../panels.dart';
import 'screens.dart' show isSideways;
import 'sheets.dart';
import 'widgets.dart';

const _bold = TextStyle(fontWeight: FontWeight.w800, fontSize: 14);
const _colors = [cobalt, red, Color(0xFF00875A), Color(0xFFF5A300), Color(0xFF7A3FD1), Color(0xFF1FA9C9)];

const _icons = {
  'button': Icons.smart_button, 'switch': Icons.toggle_on, 'slider': Icons.linear_scale, 'stick': Icons.gamepad,
  'value': Icons.pin, 'gauge': Icons.speed, 'led': Icons.lightbulb, 'line': Icons.show_chart,
  'bar': Icons.bar_chart, 'pie': Icons.pie_chart,
};

/// Sketch that shows the two sides of the text protocol.
const sampleSketch = '''
// ZanGo "My Panel" example. HC-05: TXD -> pin 0 (RX), RXD -> pin 1 (TX)
// (unplug the HC-05 while uploading).
void setup() {
  Serial.begin(9600);
  Serial.setTimeout(20);
  pinMode(13, OUTPUT);
}

void loop() {
  // From the app: what you typed for each button or switch.
  if (Serial.available()) {
    String cmd = Serial.readStringUntil('\\n');
    cmd.trim();
    if (cmd == "A") digitalWrite(13, HIGH);
    if (cmd == "a") digitalWrite(13, LOW);
  }

  // To the app: name:value pairs, one line at a time.
  static unsigned long last = 0;
  if (millis() - last > 500) {
    last = millis();
    Serial.print("A0:");   Serial.print(analogRead(A0));
    Serial.print(",A1:");  Serial.print(analogRead(A1));
    Serial.print(",temp:"); Serial.println(25.0);
  }
}
''';

class PanelScreen extends StatefulWidget {
  const PanelScreen({super.key, required this.model});
  final AppModel model;
  @override
  State<PanelScreen> createState() => _PanelScreenState();
}

class _PanelScreenState extends State<PanelScreen> {
  bool _editing = false;
  Timer? _demo;
  double _t = 0;
  AppModel get m => widget.model;

  @override
  void dispose() {
    _demo?.cancel();
    super.dispose();
  }

  /// Made-up readings, to try the graphs without a robot.
  void _toggleDemo() {
    if (_demo != null) {
      _demo!.cancel();
      setState(() => _demo = null);
      return;
    }
    setState(() {
      _demo = Timer.periodic(const Duration(milliseconds: 500), (_) {
        _t += .35;
        final names = {for (final i in m.board.items) ...i.keys};
        var n = 0;
        m.readValues([
          for (final name in names) '$name:${(50 + 40 * math.sin(_t + 1.7 * n++)).round()}',
        ].join(','));
      });
    });
  }

  Widget _toolbar() => Row(spacing: 6, children: [
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(spacing: 6, children: [
              for (var i = 0; i < m.boards.length; i++)
                ChoiceChip(label: Text(m.boards[i].name, style: _bold), selected: i == m.boardIndex, onSelected: (_) => m.openBoard(i)),
              IconButton(tooltip: 'New panel', visualDensity: VisualDensity.compact, onPressed: () {
                m.addBoard();
                setState(() => _editing = true);
              }, icon: const Icon(Icons.add_circle_outline)),
            ]),
          ),
        ),
        IconButton(
          tooltip: _demo == null ? 'Try with demo data' : 'Stop demo data',
          visualDensity: VisualDensity.compact,
          isSelected: _demo != null,
          onPressed: _toggleDemo,
          icon: Icon(_demo == null ? Icons.science_outlined : Icons.science, color: _demo == null ? navy : red),
        ),
        IconButton(tooltip: 'How to connect my device', visualDensity: VisualDensity.compact, onPressed: () => _help(context), icon: const Icon(Icons.help_outline)),
        FilledButton.tonalIcon(
          onPressed: () => setState(() => _editing = !_editing),
          icon: Icon(_editing ? Icons.check : Icons.edit, size: 18),
          label: Text(_editing ? 'Done' : 'Edit'),
        ),
      ]);

  /// Widgets to tap, or to drag down onto the panel.
  Widget _palette(BuildContext context) => SizedBox(
        height: 58,
        child: ListView(scrollDirection: Axis.horizontal, children: [
          for (final k in kinds.entries)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Draggable<String>(
                data: k.key,
                affinity: Axis.vertical,
                feedback: _chip(k.key, lifted: true),
                child: GestureDetector(onTap: () => m.addItem(PanelItem(k.key)), child: _chip(k.key)),
              ),
            ),
          TextButton.icon(onPressed: () => _rename(context), icon: const Icon(Icons.drive_file_rename_outline), label: const Text('Rename')),
          TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: red),
              onPressed: () => _deleteBoard(context),
              icon: const Icon(Icons.delete_outline),
              label: const Text('Delete panel')),
        ]),
      );

  Widget _chip(String type, {bool lifted = false}) => Material(
        color: lifted ? primaryContainer : Colors.white,
        elevation: lifted ? 8 : 1,
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          width: 76,
          height: 56,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(_icons[type], color: cobalt),
            FittedBox(child: Text(kinds[type]!.name, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800))),
          ]),
        ),
      );

  void _drop(Object data, PanelItem? target) {
    if (data is String) {
      m.addItem(PanelItem(data), target == null ? null : m.board.items.indexOf(target));
    } else if (data is PanelItem && target != null) {
      m.moveItem(data, target);
    }
  }

  Widget _tile(PanelItem item, double width) {
    final card = SizedBox(
      width: width,
      height: 164,
      child: Panel(
        padding: const EdgeInsets.all(10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(item['name'], maxLines: 1, overflow: TextOverflow.ellipsis, style: _bold),
          Expanded(child: PanelWidget(key: ObjectKey(item), model: m, item: item)),
        ]),
      ),
    );
    if (!_editing) return card;

    Widget tool(IconData icon, String tip, VoidCallback onTap, [Color color = navy]) => IconButton.filledTonal(
        tooltip: tip, visualDensity: VisualDensity.compact, onPressed: onTap, icon: Icon(icon, size: 18, color: color));
    final editable = Stack(children: [
      IgnorePointer(child: Opacity(opacity: .55, child: card)),
      Positioned.fill(
        child: Center(
          child: Wrap(spacing: 4, children: [
            tool(Icons.tune, 'Set up ${item['name']}', () => _edit(context, item)),
            tool(item.wide ? Icons.close_fullscreen : Icons.open_in_full, item.wide ? 'Make smaller' : 'Make wider', () {
              item.wide = !item.wide;
              m.saveBoards();
            }),
            tool(Icons.delete, 'Remove ${item['name']}', () => m.removeItem(item), red),
          ]),
        ),
      ),
    ]);
    return DragTarget<Object>(
      onWillAcceptWithDetails: (d) => d.data != item,
      onAcceptWithDetails: (d) => _drop(d.data, item),
      builder: (context, over, _) => LongPressDraggable<Object>(
        data: item,
        delay: const Duration(milliseconds: 200),
        feedback: Opacity(opacity: .85, child: card),
        childWhenDragging: Opacity(opacity: .3, child: editable),
        child: DecoratedBox(
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), border: Border.all(color: over.isEmpty ? line : cobalt, width: 2)),
          child: editable,
        ),
      ),
    );
  }

  Widget _empty() => Panel(
        child: Column(spacing: 10, children: [
          art('panel', 72),
          const Text('Build your own control panel', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
          const Text('Add buttons to control your device and graphs to watch its sensors.', textAlign: TextAlign.center, style: TextStyle(color: muted)),
          Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
            FilledButton.icon(onPressed: m.addStarter, icon: const Icon(Icons.auto_awesome), label: const Text('Start with an example')),
            OutlinedButton.icon(onPressed: () => setState(() => _editing = true), icon: const Icon(Icons.add), label: const Text('Start empty')),
          ]),
        ]),
      );

  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: _toolbar()),
        if (_editing) ...[
          Padding(padding: const EdgeInsets.fromLTRB(12, 4, 0, 0), child: _palette(context)),
          // A flat phone has little height, so the hint is left out there.
          if (!isSideways(MediaQuery.sizeOf(context)))
            const Text('Tap or drag to add · hold to move', style: TextStyle(color: muted, fontSize: 12)),
        ],
        Expanded(
          child: DragTarget<String>(
            onAcceptWithDetails: (d) => _drop(d.data, null),
            builder: (context, over, _) => Container(
              width: double.infinity,
              color: over.isEmpty ? null : const Color(0x142342C6),
              child: LayoutBuilder(builder: (context, box) {
                final room = box.maxWidth - 24;
                final columns = math.max(2, math.min(6, (room / 180).floor()));
                final unit = (room - 10 * (columns - 1)) / columns;
                return SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 16),
                  child: m.board.items.isEmpty && !_editing
                      ? _empty()
                      : m.board.items.isEmpty
                          ? const Padding(padding: EdgeInsets.all(24), child: Text('Tap a widget above to add it.', textAlign: TextAlign.center))
                          : Wrap(spacing: 10, runSpacing: 10, children: [
                              for (final item in m.board.items) _tile(item, item.wide ? unit * 2 + 10 : unit),
                            ]),
                );
              }),
            ),
          ),
        ),
      ]);

  Future<void> _edit(BuildContext context, PanelItem item) => showSheet(
        context,
        '${kinds[item.type]!.name} settings',
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
          for (final f in kinds[item.type]!.fields)
            TextFormField(
              initialValue: item[f.key],
              maxLength: 40,
              decoration: InputDecoration(labelText: f.label, counterText: '', border: const OutlineInputBorder()),
              onChanged: (v) {
                item.values[f.key] = v;
                m.saveBoards();
              },
            ),
          Builder(builder: (context) => FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Done'))),
        ]),
      );

  Future<void> _rename(BuildContext context) => showSheet(
        context,
        'Panel name',
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
          TextFormField(
            initialValue: m.board.name,
            maxLength: 20,
            decoration: const InputDecoration(counterText: '', border: OutlineInputBorder()),
            onChanged: (v) {
              m.board.name = v.trim().isEmpty ? 'My Panel' : v.trim();
              m.saveBoards();
            },
          ),
          Builder(builder: (context) => FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Done'))),
        ]),
      );

  Future<void> _deleteBoard(BuildContext context) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete “${m.board.name}”?'),
        content: const Text('Its widgets will be removed.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep')),
          FilledButton(style: FilledButton.styleFrom(backgroundColor: red), onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    if (yes == true) m.removeBoard();
  }

  Future<void> _help(BuildContext context) => showSheet(
        context,
        'Connect your own device',
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
          const Text('1. Tap Connect at the top: Bluetooth, Wi-Fi or a COM port.\n'
              '2. Your device sends lines like  temp:25,A0:512  (or JSON).\n'
              '3. In a graph or value, type the same name (temp, A0).\n'
              '4. Buttons and switches send the text you choose, followed by a new line.'),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: navy, borderRadius: BorderRadius.circular(12)),
            child: const SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Text(sampleSketch, style: TextStyle(color: Colors.white, fontFamily: 'monospace', fontSize: 11)),
            ),
          ),
          Builder(
            builder: (context) => FilledButton.icon(
              onPressed: () async {
                await Clipboard.setData(const ClipboardData(text: sampleSketch));
                if (context.mounted) Navigator.pop(context);
              },
              icon: const Icon(Icons.copy),
              label: const Text('Copy Arduino example'),
            ),
          ),
        ]),
      );
}

/// The live content of one panel tile.
class PanelWidget extends StatefulWidget {
  const PanelWidget({super.key, required this.model, required this.item});
  final AppModel model;
  final PanelItem item;
  @override
  State<PanelWidget> createState() => _PanelWidgetState();
}

class _PanelWidgetState extends State<PanelWidget> {
  bool _on = false, _pressed = false;
  double? _slider;
  String _stick = 's';
  AppModel get m => widget.model;
  PanelItem get item => widget.item;

  void _send(String data) {
    if (data.isNotEmpty) m.send('$data\n', item['name']);
  }

  void _press(bool down) {
    if (_pressed == down) return;
    setState(() => _pressed = down);
    _send(item[down ? 'on' : 'off']);
  }

  @override
  void dispose() {
    // A button held while leaving the page must still be released.
    if (_pressed) {
      final data = item['off'];
      WidgetsBinding.instance.addPostFrameCallback((_) => _send(data));
    }
    super.dispose();
  }

  Widget _control() {
    switch (item.type) {
      case 'button':
        return Center(
          child: Listener(
            onPointerDown: (_) => _press(true),
            onPointerUp: (_) => _press(false),
            onPointerCancel: (_) => _press(false),
            child: Semantics(
              button: true,
              label: item['name'],
              child: Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(center: const Alignment(-.25, -.4), colors: _pressed ? const [Color(0xFFFF8A8A), red] : const [Color(0xFF7F9BFF), cobalt]),
                  boxShadow: [BoxShadow(color: const Color(0x550B1F44), blurRadius: _pressed ? 3 : 10, offset: Offset(0, _pressed ? 1 : 5))],
                ),
                child: const Icon(Icons.touch_app, color: Colors.white, size: 36),
              ),
            ),
          ),
        );
      case 'switch':
        return Center(
          child: FittedBox(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Transform.scale(
                scale: 1.5,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  child: Switch(value: _on, onChanged: (v) {
                    setState(() => _on = v);
                    _send(item[v ? 'on' : 'off']);
                  }),
                ),
              ),
              Text(_on ? 'ON' : 'OFF', style: _bold),
            ]),
          ),
        );
      case 'slider':
        final low = item.number('min', 0), top = item.number('max', 100);
        final high = top > low ? top : low + 1;
        final value = (_slider ?? low).clamp(low, high);
        return Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text('${value.round()}', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
          Slider(
            value: value,
            min: low,
            max: high,
            onChanged: (v) => setState(() => _slider = v),
            onChangeEnd: (v) => _send('${item['on']}${v.round()}'),
          ),
        ]);
      case 'stick':
        return LayoutBuilder(
          builder: (context, box) => Center(
            child: Joystick(
              label: item['name'],
              size: math.min(box.maxWidth, box.maxHeight),
              ways: 4,
              direction: _stick,
              onChanged: (d) {
                if (mounted) setState(() => _stick = d);
                _send(item[d]);
              },
            ),
          ),
        );
      default:
        return ValueListenableBuilder(valueListenable: m.dataTick, builder: (context, _, _) => _display());
    }
  }

  Widget _display() {
    final names = item.keys;
    final first = names.isEmpty ? '' : names.first;
    final text = m.readings[first];
    final unit = item['unit'];
    final numbers = [for (final n in names) readingNumber(m.readings[n]) ?? 0];
    switch (item.type) {
      case 'value':
        return Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(text == null ? '—' : '$text $unit', style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: cobalt)),
          ),
        );
      case 'led':
        final lit = (readingNumber(text) ?? 0) > 0;
        return Column(mainAxisAlignment: MainAxisAlignment.center, spacing: 6, children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: lit ? const Color(0xFF2ED47A) : low,
              boxShadow: lit ? const [BoxShadow(color: Color(0x882ED47A), blurRadius: 18)] : null,
            ),
          ),
          Text(text == null ? 'No data' : lit ? 'ON' : 'OFF', style: _bold),
        ]);
      case 'gauge':
        return CustomPaint(
          painter: _Gauge(readingNumber(text), item.number('min', 0), item.number('max', 100)),
          child: Align(
            alignment: const Alignment(0, .7),
            child: Text(text == null ? '—' : '$text $unit', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          ),
        );
      case 'line':
        final series = [for (final n in names.take(3)) [...?m.history[n]]];
        return Column(children: [
          Expanded(child: CustomPaint(size: Size.infinite, painter: _Lines(series))),
          _legend([for (final n in names.take(3)) '$n ${m.readings[n] ?? '—'}']),
        ]);
      case 'bar':
        final top = numbers.fold(0.0, (a, b) => math.max(a, b.abs()));
        return Row(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 6, children: [
          for (var i = 0; i < names.length && i < 12; i++)
            Expanded(
              child: Column(children: [
                FittedBox(child: Text(m.readings[names[i]] ?? '—', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800))),
                Expanded(
                  child: FractionallySizedBox(
                    alignment: Alignment.bottomCenter,
                    heightFactor: top == 0 ? .02 : math.max(.02, numbers[i].abs() / top),
                    widthFactor: 1,
                    child: DecoratedBox(decoration: BoxDecoration(color: _colors[i % _colors.length], borderRadius: BorderRadius.circular(6))),
                  ),
                ),
                Text(names[i], maxLines: 1, overflow: TextOverflow.clip, style: const TextStyle(fontSize: 10, color: muted)),
              ]),
            ),
        ]);
      default: // pie
        final total = numbers.fold(0.0, (a, b) => a + math.max(0, b));
        return Column(children: [
          Expanded(child: CustomPaint(size: Size.infinite, painter: _Pie(numbers))),
          _legend([for (var i = 0; i < names.length; i++) '${names[i]} ${total == 0 ? 0 : (math.max(0, numbers[i]) / total * 100).round()}%']),
        ]);
    }
  }

  Widget _legend(List<String> labels) => FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(spacing: 8, children: [
          for (var i = 0; i < labels.length; i++)
            Text('● ${labels[i]}', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: _colors[i % _colors.length])),
        ]),
      );

  @override
  Widget build(BuildContext context) => _control();
}

class _Gauge extends CustomPainter {
  _Gauge(this.value, this.min, this.max);
  final double? value;
  final double min, max;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = math.min(size.width / 2, size.height * .62) - 8;
    if (radius <= 0) return;
    final rect = Rect.fromCircle(center: Offset(size.width / 2, size.height * .55), radius: radius);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12
      ..strokeCap = StrokeCap.round
      ..color = low;
    const start = math.pi * .8, sweep = math.pi * 1.4;
    canvas.drawArc(rect, start, sweep, false, paint);
    final v = value;
    if (v == null || max <= min) return;
    final share = ((v - min) / (max - min)).clamp(0.0, 1.0);
    canvas.drawArc(rect, start, sweep * share, false, paint..color = share > .85 ? red : cobalt);
  }

  @override
  bool shouldRepaint(_Gauge old) => old.value != value || old.min != min || old.max != max;
}

class _Lines extends CustomPainter {
  _Lines(this.series);
  final List<List<double>> series;

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()..color = const Color(0x22000000);
    for (var i = 0; i <= 3; i++) {
      final y = size.height * i / 3;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    final all = [for (final s in series) ...s];
    if (all.isEmpty) return;
    var low = all.reduce(math.min), high = all.reduce(math.max);
    if (high - low < 1e-9) {
      low -= 1;
      high += 1;
    }
    for (var n = 0; n < series.length; n++) {
      final s = series[n];
      if (s.isEmpty) continue;
      final path = Path();
      for (var i = 0; i < s.length; i++) {
        // The newest reading stays at the right edge.
        final x = size.width * (Panels.historyLength - s.length + i) / (Panels.historyLength - 1);
        final y = size.height - (s[i] - low) / (high - low) * size.height;
        i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
      }
      canvas.drawPath(path, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = _colors[n]);
    }
    for (final (value, y) in [(high, 0.0), (low, size.height - 12)]) {
      TextPainter(
        text: TextSpan(text: value.toStringAsFixed(value.abs() < 10 ? 1 : 0), style: const TextStyle(color: muted, fontSize: 9)),
        textDirection: TextDirection.ltr,
      )
        ..layout()
        ..paint(canvas, Offset(2, y));
    }
  }

  @override
  bool shouldRepaint(_Lines old) => true;
}

class _Pie extends CustomPainter {
  _Pie(this.values);
  final List<double> values;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromCircle(center: size.center(Offset.zero), radius: math.max(0, size.shortestSide / 2 - 2));
    final total = values.fold(0.0, (a, b) => a + math.max(0, b));
    if (total <= 0) {
      canvas.drawOval(rect, Paint()..color = low);
      return;
    }
    var from = -math.pi / 2;
    for (var i = 0; i < values.length; i++) {
      final sweep = math.max(0, values[i]) / total * math.pi * 2;
      canvas.drawArc(rect, from, sweep, true, Paint()..color = _colors[i % _colors.length]);
      from += sweep;
    }
  }

  @override
  bool shouldRepaint(_Pie old) => true;
}
