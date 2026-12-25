import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_blue_classic/flutter_blue_classic.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:universal_ble/universal_ble.dart';

import '../link/link.dart';
import '../model.dart';
import 'widgets.dart';

Future<void> showSheet(BuildContext context, String title, Widget body) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      backgroundColor: surface,
      constraints: const BoxConstraints(maxWidth: 480),
      builder: (context) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
            Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            body,
          ]),
        ),
      ),
    );

Widget _row(IconData icon, String title, String? sub, VoidCallback? onTap) => Card(
      margin: EdgeInsets.zero,
      color: Colors.white,
      child: ListTile(
        leading: Icon(icon, color: cobalt),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
        subtitle: sub == null ? null : Text(sub),
        onTap: onTap,
      ),
    );

// ================= connect =================
Future<void> showConnect(BuildContext context, AppModel model) =>
    showSheet(context, model.connected ? 'Connected' : 'Connect', _Connect(model: model));

enum _Step { choose, bluetooth, wifi, ports, tribot }

/// Android asks from inside the app; iOS shows its own prompt.
Future<void> _allowBluetooth(List<Permission> extra) async {
  if (defaultTargetPlatform != TargetPlatform.android) return;
  await [Permission.bluetoothScan, Permission.bluetoothConnect, ...extra].request();
}

class _Device {
  _Device(this.id, this.name, this.classic);
  final String id, name;
  final bool classic;
}

class _Connect extends StatefulWidget {
  const _Connect({required this.model});
  final AppModel model;
  @override
  State<_Connect> createState() => _ConnectState();
}

class _ConnectState extends State<_Connect> {
  _Step _step = _Step.choose;
  String? _busy, _error;
  final Map<String, _Device> _devices = {};
  final List<StreamSubscription<Object?>> _scans = [];
  FlutterBlueClassic? _classic;
  final _host = TextEditingController(text: '192.168.4.1');
  final _port = TextEditingController(text: '81');
  final _triHost = TextEditingController(text: '192.168.4.1');

  /// The robot connected last time: {kind, id, name}.
  Map<String, dynamic>? _lastRobot;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (!mounted) return;
      try {
        final saved = p.getString('lastRobot');
        if (saved != null) setState(() => _lastRobot = jsonDecode(saved) as Map<String, dynamic>);
      } catch (_) {}
      _host.text = p.getString('host') ?? _host.text;
      _port.text = p.getString('port') ?? _port.text;
    });
  }

  @override
  void dispose() {
    _stopScan();
    _host.dispose();
    _port.dispose();
    _triHost.dispose();
    super.dispose();
  }

  void _stopScan() {
    for (final s in _scans) {
      s.cancel();
    }
    _scans.clear();
    _classic?.stopScan();
    if (!kIsWeb) UniversalBle.stopScan().catchError((_) {});
  }

  void _found(String id, String? name, bool classic) {
    if (!mounted || name == null || name.isEmpty) return;
    // A paired classic device wins over the same address seen by the LE scan.
    if (!classic && _devices[id]?.classic == true) return;
    setState(() => _devices[id] = _Device(id, name, classic));
  }

  /// Opens a link and closes the sheet, or shows why it failed.
  Future<void> _open(String label, Future<Link> Function() connect, {Map<String, String>? remember}) async {
    _stopScan();
    setState(() {
      _busy = label;
      _error = null;
    });
    try {
      final link = await connect();
      if (!mounted) {
        await link.close();
        return;
      }
      await widget.model.attach(link);
      if (remember != null) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('lastRobot', jsonEncode(remember));
      }
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = null;
          _error = '$e'.replaceFirst('Exception: ', '');
        });
      }
    }
  }

  Future<void> _bluetooth() async {
    if (kIsWeb) {
      // The browser shows its own device picker.
      return _open('Choose your robot…', () async {
        final d = await UniversalBle.requestDevice(
          platformConfig: PickerPlatformConfig(web: WebOptions(optionalServices: bleServices)),
        );
        return BleLink.connect(d.deviceId, d.name ?? 'Robot');
      });
    }
    setState(() {
      _step = _Step.bluetooth;
      _error = null;
      _devices.clear();
    });
    _stopScan();
    try {
      // Location is only needed (and only declared) on Android 11 and older.
      await _allowBluetooth([Permission.locationWhenInUse]);
      if (classicSupported) {
        final classic = _classic = FlutterBlueClassic(usesFineLocation: true);
        if (!await classic.isEnabled) await classic.turnOn();
        for (final d in await classic.bondedDevices ?? <BluetoothDevice>[]) {
          _found(d.address, d.name, true);
        }
        _scans.add(classic.scanResults.listen((d) {
          if (d.type == BluetoothDeviceType.classic) _found(d.address, d.name, true);
        }));
        classic.startScan();
      }
      _scans.add(UniversalBle.scanStream.listen((d) => _found(d.deviceId, d.name, false)));
      await UniversalBle.startScan();
    } catch (e) {
      if (mounted) setState(() => _error = 'Turn on Bluetooth and allow the permission. ($e)');
    }
  }

  Future<void> _connectBluetooth(String id, String name, bool classic) => _open(
        'Connecting to $name…',
        () => classic ? ClassicLink.connect(id, name) : BleLink.connect(id, name),
        remember: {'kind': classic ? 'classic' : 'ble', 'id': id, 'name': name},
      );

  Future<void> _reconnect(Map<String, dynamic> last) async {
    final id = last['id'] as String, name = last['name'] as String;
    if (last['kind'] == 'wifi') return _wifi();
    if (last['kind'] == 'tribot') {
      _triHost.text = id;
      return _tribot();
    }
    if (last['kind'] == 'serial') return _openPort(id);
    await _allowBluetooth([]);
    await _connectBluetooth(id, name, last['kind'] == 'classic');
  }

  Future<void> _openPort(String port) => _open('Opening $port…', () => connectSerial(port),
      remember: {'kind': 'serial', 'id': port, 'name': port});

  Future<void> _tribot() => _open('Connecting to the TriBot…', () => connectTriBot(_triHost.text.trim()),
      remember: {'kind': 'tribot', 'id': _triHost.text.trim(), 'name': 'ZAN TriBot'});

  Future<void> _wifi() async {
    final host = _host.text.trim();
    final port = int.tryParse(_port.text.trim());
    if (host.isEmpty || port == null || port < 1 || port > 65535) {
      setState(() => _error = 'Enter a valid IP address and port');
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('host', host);
    await prefs.setString('port', '$port');
    await _open('Connecting to $host…', () => WifiLink.connect(host, port),
        remember: {'kind': 'wifi', 'id': '$host:$port', 'name': 'Wi-Fi $host'});
  }

  List<Widget> _content() {
    final model = widget.model;
    if (model.connected) {
      return [
        _row(Icons.check_circle, model.link!.name, model.link!.kind.label, null),
        OutlinedButton(
          onPressed: () async {
            await model.disconnect();
            if (mounted) Navigator.pop(context);
          },
          child: const Text('Disconnect'),
        ),
      ];
    }
    if (_busy != null) {
      return [const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator())), Text(_busy!, textAlign: TextAlign.center)];
    }
    switch (_step) {
      case _Step.choose:
        final last = _lastRobot;
        return [
          // Browsers ask to pick a Bluetooth device every time, so only Wi-Fi is one-tap there.
          if (last != null && (!kIsWeb || last['kind'] == 'wifi'))
            _row(Icons.history, 'Reconnect', last['name'] as String, () => _reconnect(last)),
          _row(Icons.bluetooth, 'Connect Bluetooth', classicSupported ? 'For HC-05, HC-06, HM-10 or ESP32' : 'For HM-10 or ESP32 (Bluetooth LE)', _bluetooth),
          _row(Icons.wifi, 'Connect Wi-Fi', 'For ESP8266 / ESP32 robots', () => setState(() => _step = _Step.wifi)),
          if (triBotSupported)
            _row(Icons.smart_toy_outlined, 'Connect ZAN TriBot', 'RC car and line follower over its Wi-Fi',
                () => setState(() => _step = _Step.tribot)),
          if (serialSupported)
            _row(Icons.usb, 'Connect COM port', 'For an HC-05 paired with this computer',
                () => kIsWeb ? _open('Choose the port…', connectSerial) : setState(() => _step = _Step.ports)),
        ];
      case _Step.bluetooth:
        return [
          const LinearProgressIndicator(),
          if (_devices.isEmpty) const Text('Searching… pair an HC-05 in phone settings first (PIN 1234 or 0000).'),
          for (final d in _devices.values)
            _row(Icons.bluetooth, d.name, d.classic ? 'Bluetooth' : 'Bluetooth LE',
                () => _connectBluetooth(d.id, d.name, d.classic)),
          OutlinedButton(onPressed: _bluetooth, child: const Text('Scan again')),
        ];
      case _Step.tribot:
        return [
          const Text('1. Join the robot’s Wi-Fi (its name starts with ZAN-TriBot).\n2. Come back and tap Connect.'),
          TextField(controller: _triHost, decoration: const InputDecoration(labelText: 'IP address', border: OutlineInputBorder())),
          FilledButton(onPressed: _tribot, child: const Text('Connect')),
          const Text('No answer on a phone? Turn mobile data off while using the robot’s Wi-Fi.', style: TextStyle(color: muted, fontSize: 12)),
        ];
      case _Step.ports:
        List<String> ports;
        try {
          ports = serialPorts();
        } catch (_) {
          ports = const [];
        }
        return [
          const Text('Pair the HC-05 in this computer’s Bluetooth settings first (PIN 1234 or 0000).'),
          if (ports.isEmpty) const Text('No ports found.'),
          for (final p in ports) _row(Icons.usb, p, null, () => _openPort(p)),
          OutlinedButton(onPressed: () => setState(() {}), child: const Text('Refresh')),
        ];
      case _Step.wifi:
        return [
          const Text('1. Join your robot’s Wi-Fi in this device’s Wi-Fi settings.\n2. Come back and tap Connect.'),
          TextField(controller: _host, decoration: const InputDecoration(labelText: 'IP address', border: OutlineInputBorder())),
          TextField(controller: _port, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Port', border: OutlineInputBorder())),
          FilledButton(onPressed: _wifi, child: const Text('Connect')),
          const Text('No answer on a phone? Turn mobile data off while using the robot’s Wi-Fi.', style: TextStyle(color: muted, fontSize: 12)),
        ];
    }
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
        ..._content(),
        if (_error != null) Text(_error!, style: const TextStyle(color: red)),
      ]);
}

// ================= settings for one section =================
Future<void> showSettings(BuildContext context, AppModel model, String group) {
  const titles = {'car': 'RC Car Settings', 'dog': 'Robo Dog Settings', 'lfr': 'Line Follower Settings', 'voice': 'Smart Home Settings'};
  var version = 0;
  return showSheet(
    context,
    titles[group]!,
    StatefulBuilder(
      builder: (context, redraw) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
        const Text('Choose the data each button sends.', style: TextStyle(color: muted)),
        for (final e in model.commands[group]!.entries)
          Row(children: [
            Expanded(child: Text(commandNames[e.key]!)),
            SizedBox(
              width: e.key == 'levels' ? 150 : 96,
              child: TextFormField(
                key: ValueKey('${e.key}-$version'),
                initialValue: e.value,
                maxLength: e.key == 'levels' ? 16 : 8,
                textAlign: TextAlign.center,
                decoration: const InputDecoration(counterText: '', isDense: true, border: OutlineInputBorder()),
                onChanged: (v) => model.setCommand(group, e.key, v),
              ),
            ),
          ]),
        OutlinedButton(
          onPressed: () => redraw(() {
            model.resetCommands(group);
            version++;
          }),
          child: const Text('Reset to default'),
        ),
        FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Done')),
      ]),
    ),
  );
}

// ================= custom dog move =================
Future<void> showAddMove(BuildContext context, AppModel model) {
  var name = '', data = '';
  return showSheet(
    context,
    'Add your own move',
    StatefulBuilder(
      builder: (context, redraw) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
        TextField(maxLength: 14, decoration: const InputDecoration(labelText: 'Name', border: OutlineInputBorder()), onChanged: (v) => redraw(() => name = v)),
        TextField(maxLength: 8, decoration: const InputDecoration(labelText: 'Data to send', border: OutlineInputBorder()), onChanged: (v) => redraw(() => data = v)),
        FilledButton(
          onPressed: name.trim().isEmpty || data.isEmpty
              ? null
              : () {
                  model.addMove(name.trim(), data);
                  Navigator.pop(context);
                },
          child: const Text('Add'),
        ),
      ]),
    ),
  );
}
