import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_blue_classic/flutter_blue_classic.dart';
import 'package:universal_ble/universal_ble.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

export 'serial_stub.dart' if (dart.library.js_interop) 'serial_web.dart';

enum LinkKind {
  classic('Bluetooth'),
  ble('Bluetooth LE'),
  wifi('Wi-Fi'),
  serial('Serial port');

  const LinkKind(this.label);
  final String label;
}

/// One open connection to a robot.
abstract class Link {
  String get name;
  LinkKind get kind;

  /// Lines of text from the robot. Ends when the connection drops.
  Stream<String> get incoming;
  Future<void> send(String data);
  Future<void> close();
}

/// Splits a byte stream into text lines.
Stream<String> linesFrom(Stream<List<int>> bytes) =>
    bytes.map((b) => utf8.decode(b, allowMalformed: true)).transform(const LineSplitter());

// ---------- Wi-Fi (ESP8266 / ESP32 WebSocket server) ----------
class WifiLink implements Link {
  WifiLink._(this._channel, this.name);
  final WebSocketChannel _channel;
  @override
  final String name;
  @override
  LinkKind get kind => LinkKind.wifi;

  static Future<WifiLink> connect(String host, int port) async {
    final channel = WebSocketChannel.connect(Uri(scheme: 'ws', host: host, port: port));
    try {
      await channel.ready.timeout(const Duration(seconds: 6));
    } catch (_) {
      unawaited(channel.sink.close());
      throw Exception('No robot answered at $host:$port. Join its Wi-Fi first.');
    }
    return WifiLink._(channel, '$host:$port');
  }

  @override
  Stream<String> get incoming => _channel.stream
      .map((m) => m is String ? m : utf8.decode(m as List<int>, allowMalformed: true));

  @override
  Future<void> send(String data) async => _channel.sink.add(data);

  @override
  Future<void> close() async => _channel.sink.close();
}

// ---------- Bluetooth Classic (HC-05 / HC-06), Android only ----------
bool get classicSupported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

class ClassicLink implements Link {
  ClassicLink._(this._connection, this.name);
  final BluetoothConnection _connection;
  @override
  final String name;
  @override
  LinkKind get kind => LinkKind.classic;

  static Future<ClassicLink> connect(String address, String name) async {
    final connection = await FlutterBlueClassic()
        .connect(address)
        .timeout(const Duration(seconds: 15));
    if (connection == null) throw Exception('Could not connect to $name');
    return ClassicLink._(connection, name);
  }

  @override
  Stream<String> get incoming => linesFrom(_connection.input!);

  @override
  Future<void> send(String data) async {
    if (!_connection.isConnected) throw Exception('Not connected');
    _connection.output.add(utf8.encode(data));
    await _connection.output.allSent;
  }

  @override
  Future<void> close() => _connection.close();
}

// ---------- Bluetooth LE (HM-10, ESP32 Nordic UART) ----------
const bleServices = ['ffe0', '6e400001-b5a3-f393-e0a9-e50e24dcca9e'];

class BleLink implements Link {
  BleLink._(this._id, this.name, this._service, this._characteristic, this._withoutResponse);
  final String _id, _service, _characteristic;
  final bool _withoutResponse;
  final _bytes = StreamController<List<int>>();
  final List<StreamSubscription<Object?>> _subs = [];
  @override
  final String name;
  @override
  LinkKind get kind => LinkKind.ble;

  static Future<BleLink> connect(String id, String name) async {
    await UniversalBle.connect(id, timeout: const Duration(seconds: 15));
    try {
      final services = await UniversalBle.discoverServices(id);
      String? service, write, notifyService, notify;
      var withoutResponse = false;
      // Only the two known serial services, so we never write to an unrelated device setting.
      for (final s in services) {
        final uuid = s.uuid.toLowerCase();
        if (!uuid.contains('ffe0') && !uuid.startsWith('6e400001')) continue;
        for (final c in s.characteristics) {
          final p = c.properties;
          if (write == null &&
              (p.contains(CharacteristicProperty.write) ||
                  p.contains(CharacteristicProperty.writeWithoutResponse))) {
            service = s.uuid;
            write = c.uuid;
            withoutResponse = !p.contains(CharacteristicProperty.write);
          }
          if (notify == null && p.contains(CharacteristicProperty.notify)) {
            notifyService = s.uuid;
            notify = c.uuid;
          }
        }
      }
      if (service == null || write == null) {
        throw Exception('$name has no serial service (HM-10 or ESP32 UART)');
      }
      final link = BleLink._(id, name, service, write, withoutResponse);
      if (notify != null) {
        link._subs.add(
            UniversalBle.characteristicValueStream(id, notify).listen(link._bytes.add));
        await UniversalBle.subscribeNotifications(id, notifyService!, notify);
      }
      link._subs.add(UniversalBle.connectionStream(id).listen((up) {
        if (!up) link._bytes.close();
      }));
      return link;
    } catch (_) {
      await UniversalBle.disconnect(id);
      rethrow;
    }
  }

  @override
  Stream<String> get incoming => linesFrom(_bytes.stream);

  @override
  Future<void> send(String data) => UniversalBle.write(
      _id, _service, _characteristic, Uint8List.fromList(utf8.encode(data)),
      withoutResponse: _withoutResponse);

  @override
  Future<void> close() async {
    for (final s in _subs) {
      await s.cancel();
    }
    await UniversalBle.disconnect(_id);
  }
}
