/// "My Panel": dashboards that the user builds from controls and graphs.
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One setting of a widget, shown in its editor.
class Field {
  const Field(this.key, this.label, this.initial);
  final String key, label, initial;
}

class Kind {
  const Kind(this.name, this.fields, {this.wide = false});
  final String name;
  final List<Field> fields;
  final bool wide;
}

const _name = 'name', _data = 'Data name from the robot';

/// Every widget that can be put on a panel.
const kinds = <String, Kind>{
  'button': Kind('Button', [Field(_name, 'Name', 'Button'), Field('on', 'Data when pressed', '1'), Field('off', 'Data when released (optional)', '')]),
  'switch': Kind('Switch', [Field(_name, 'Name', 'Switch'), Field('on', 'Data for ON', 'A'), Field('off', 'Data for OFF', 'a')]),
  'slider': Kind('Slider', [Field(_name, 'Name', 'Slider'), Field('on', 'Text before the number', 'V'), Field('min', 'Smallest number', '0'), Field('max', 'Largest number', '100')], wide: true),
  'stick': Kind('Joystick', [Field(_name, 'Name', 'Joystick'), Field('f', 'Forward', 'F'), Field('b', 'Backward', 'B'), Field('l', 'Left', 'L'), Field('r', 'Right', 'R'), Field('s', 'Let go', 'S')]),
  'value': Kind('Value', [Field(_name, 'Name', 'Temperature'), Field('key', _data, 'temp'), Field('unit', 'Unit (optional)', '°C')]),
  'gauge': Kind('Gauge', [Field(_name, 'Name', 'Humidity'), Field('key', _data, 'hum'), Field('unit', 'Unit (optional)', '%'), Field('min', 'Smallest number', '0'), Field('max', 'Largest number', '100')]),
  'led': Kind('Light', [Field(_name, 'Name', 'Motion'), Field('key', _data, 'motion')]),
  'line': Kind('Line graph', [Field(_name, 'Name', 'Sensor graph'), Field('key', 'Data names (up to 3, with commas)', 'temp')], wide: true),
  'bar': Kind('Bar chart', [Field(_name, 'Name', 'Sensors'), Field('key', 'Data names, with commas', 'A0,A1,A2')], wide: true),
  'pie': Kind('Pie chart', [Field(_name, 'Name', 'Share'), Field('key', 'Data names, with commas', 'A0,A1,A2')]),
};

class PanelItem {
  PanelItem(this.type, {Map<String, String>? values, bool? wide})
      : values = {for (final f in kinds[type]!.fields) f.key: values?[f.key] ?? f.initial},
        wide = wide ?? kinds[type]!.wide;

  final String type;
  final Map<String, String> values;
  bool wide;

  String operator [](String key) => values[key] ?? '';
  double number(String key, double otherwise) => double.tryParse(this[key].trim()) ?? otherwise;

  /// The data names this widget reads.
  List<String> get keys => [
        for (final k in this['key'].split(','))
          if (k.trim().isNotEmpty) k.trim().toLowerCase(),
      ];

  Map<String, Object> toJson() => {'type': type, 'wide': wide, 'values': values};

  static PanelItem? fromJson(Object? json) {
    if (json is! Map || !kinds.containsKey(json['type'])) return null;
    return PanelItem(json['type'] as String,
        wide: json['wide'] == true,
        values: {for (final e in (json['values'] as Map? ?? {}).entries) '${e.key}': '${e.value}'});
  }
}

class Board {
  Board(this.name, [List<PanelItem>? items]) : items = items ?? [];
  String name;
  final List<PanelItem> items;
}

/// Splits what a robot printed into name/value pairs.
/// Accepts "temp:25,hum=60" and {"temp":25,"hum":60}.
Map<String, String> parseReadings(String text) {
  final found = <String, String>{};
  void add(String key, String value) {
    final k = key.trim().toLowerCase();
    if (k.isEmpty || k.length > 24 || value.trim().isEmpty || value.length > 40) return;
    found[k] = value.trim();
  }

  for (var line in text.split(RegExp(r'[\r\n]+'))) {
    line = line.trim();
    if (line.startsWith('{')) {
      try {
        final json = jsonDecode(line);
        if (json is Map) {
          for (final e in json.entries) {
            if (e.value is num || e.value is String || e.value is bool) add('${e.key}', '${e.value}');
          }
        }
      } catch (_) {}
      continue;
    }
    for (final part in line.split(RegExp('[,;]'))) {
      final at = part.indexOf(RegExp('[:=]'));
      if (at > 0) add(part.substring(0, at), part.substring(at + 1));
    }
  }
  return found;
}

/// Number for a reading; words such as ON and true count as 1.
double? readingNumber(String? text) {
  if (text == null) return null;
  final t = text.toLowerCase();
  if (t == 'on' || t == 'true' || t == 'high' || t == 'yes') return 1;
  if (t == 'off' || t == 'false' || t == 'low' || t == 'no') return 0;
  final v = double.tryParse(t);
  return v != null && v.isFinite ? v : null;
}

/// The panel part of the app model.
mixin Panels on ChangeNotifier {
  static const historyLength = 60, _maxNames = 64;

  List<Board> boards = [Board('My Panel')];
  int boardIndex = 0;
  Board get board => boards[boardIndex];

  final Map<String, String> readings = {};
  final Map<String, List<double>> history = {};

  /// Changes when a reading arrives; only the panel widgets listen to it.
  final ValueNotifier<int> dataTick = ValueNotifier(0);

  SharedPreferences? _store;

  void loadBoards(SharedPreferences prefs) {
    _store = prefs;
    try {
      final saved = jsonDecode(prefs.getString('boards') ?? '[]') as List;
      final loaded = [
        for (final b in saved)
          Board(b['name'] as String, [for (final i in b['items'] as List) ?PanelItem.fromJson(i)]),
      ];
      if (loaded.isNotEmpty) boards = loaded;
    } catch (_) {
      // Unreadable panels: start with an empty one.
    }
    boardIndex = (prefs.getInt('board') ?? 0).clamp(0, boards.length - 1);
  }

  void saveBoards() {
    _store?.setString(
        'boards', jsonEncode([for (final b in boards) {'name': b.name, 'items': [for (final i in b.items) i.toJson()]}]));
    _store?.setInt('board', boardIndex);
    notifyListeners();
  }

  void openBoard(int i) {
    boardIndex = i;
    saveBoards();
  }

  void addBoard() {
    boards.add(Board('Panel ${boards.length + 1}'));
    openBoard(boards.length - 1);
  }

  void removeBoard() {
    boards.removeAt(boardIndex);
    if (boards.isEmpty) boards.add(Board('My Panel'));
    openBoard(boardIndex.clamp(0, boards.length - 1));
  }

  void addItem(PanelItem item, [int? at]) {
    board.items.insert((at ?? board.items.length).clamp(0, board.items.length), item);
    saveBoards();
  }

  /// Drag and drop: puts [item] where [target] is now.
  void moveItem(PanelItem item, PanelItem target) {
    final from = board.items.indexOf(item), to = board.items.indexOf(target);
    if (from < 0 || to < 0 || from == to) return;
    board.items.insert(to, board.items.removeAt(from));
    saveBoards();
  }

  void removeItem(PanelItem item) {
    board.items.remove(item);
    saveBoards();
  }

  /// A ready-made example, so a new user sees something working.
  void addStarter() {
    for (final type in ['value', 'gauge', 'switch', 'button', 'line', 'slider', 'bar']) {
      board.items.add(PanelItem(type));
    }
    saveBoards();
  }

  void readValues(String text) {
    final found = parseReadings(text);
    if (found.isEmpty) return;
    for (final e in found.entries) {
      if (!readings.containsKey(e.key) && readings.length >= _maxNames) continue;
      readings[e.key] = e.value;
      final v = readingNumber(e.value);
      if (v == null) continue;
      final list = history.putIfAbsent(e.key, () => []);
      list.add(v);
      if (list.length > historyLength) list.removeAt(0);
    }
    dataTick.value++;
  }
}
