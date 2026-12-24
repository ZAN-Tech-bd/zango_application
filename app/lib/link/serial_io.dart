// Serial (COM) ports on Windows, macOS and Linux: a paired HC-05 / HC-06 or a USB cable.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_libserialport/flutter_libserialport.dart';

import 'link.dart';
import 'tribot.dart';

bool get triBotSupported => true;
Future<Link> connectTriBot(String host) => TriBotLink.connect(host);

bool get serialSupported =>
    !kIsWeb &&
    const {TargetPlatform.windows, TargetPlatform.macOS, TargetPlatform.linux}.contains(defaultTargetPlatform);

/// Ports the person can choose from. The web version uses the browser's own list instead.
List<String> serialPorts() => SerialPort.availablePorts;

Future<Link> connectSerial([String? name]) async {
  if (name == null) throw Exception('Choose a port');
  await Future<void>.delayed(const Duration(milliseconds: 100)); // let the spinner appear
  final port = SerialPort(name);
  if (!port.openReadWrite()) {
    port.dispose();
    throw Exception('Could not open $name. Is the robot on, and is another app using the port?');
  }
  final config = SerialPortConfig()
    ..baudRate = 9600
    ..bits = 8
    ..parity = SerialPortParity.none
    ..stopBits = 1
    ..setFlowControl(SerialPortFlowControl.none);
  port.config = config;
  config.dispose();
  return _PortLink(port, name);
}

class _PortLink implements Link {
  _PortLink(this._port, this.name) : _reader = SerialPortReader(_port);
  final SerialPort _port;
  final SerialPortReader _reader;
  @override
  final String name;
  @override
  LinkKind get kind => LinkKind.serial;
  @override
  Stream<String> get incoming => linesFrom(_reader.stream);

  @override
  Future<void> send(String data) async {
    final bytes = Uint8List.fromList(utf8.encode(data));
    if (_port.write(bytes, timeout: 500) != bytes.length) throw Exception('The port did not accept the data');
  }

  @override
  Future<void> close() async {
    _reader.close();
    _port.close();
    _port.dispose();
  }
}
