// Web Serial: lets a laptop drive a paired HC-05 through its COM port.
import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'link.dart';

extension type _Serial(JSObject _) implements JSObject {
  external JSPromise<_Port> requestPort();
}

extension type _Port(JSObject _) implements JSObject {
  external JSPromise<JSAny?> open(JSObject options);
  external JSPromise<JSAny?> close();
  external web.ReadableStream? get readable;
  external web.WritableStream? get writable;
}

bool get serialSupported => (web.window.navigator as JSObject).has('serial');

/// Browsers block the TriBot's plain HTTP address, so this is for the installed apps.
bool get triBotSupported => false;
Future<Link> connectTriBot(String host) => throw UnsupportedError('Use the installed app for the TriBot');

/// The browser shows its own port list.
List<String> serialPorts() => const [];

Future<Link> connectSerial([String? _]) async {
  final serial = _Serial((web.window.navigator as JSObject).getProperty<JSObject>('serial'.toJS));
  final port = await serial.requestPort().toDart;
  await port.open(JSObject()..setProperty('baudRate'.toJS, 9600.toJS)).toDart;
  return _SerialLink(port);
}

class _SerialLink implements Link {
  _SerialLink(this._port)
      : _writer = _port.writable!.getWriter(),
        _reader = _port.readable!.getReader() as web.ReadableStreamDefaultReader {
    _read();
  }

  final _Port _port;
  final web.WritableStreamDefaultWriter _writer;
  final web.ReadableStreamDefaultReader _reader;
  final _bytes = StreamController<List<int>>();

  Future<void> _read() async {
    try {
      while (true) {
        final chunk = await _reader.read().toDart;
        if (chunk.done) break;
        _bytes.add((chunk.value! as JSUint8Array).toDart);
      }
    } catch (_) {
      // Port unplugged.
    }
    if (!_bytes.isClosed) await _bytes.close();
  }

  @override
  String get name => 'Serial port';
  @override
  LinkKind get kind => LinkKind.serial;
  @override
  Stream<String> get incoming => linesFrom(_bytes.stream);

  @override
  Future<void> send(String data) async {
    await _writer.write(Uint8List.fromList(utf8.encode(data)).toJS).toDart;
  }

  @override
  Future<void> close() async {
    await _reader.cancel().toDart;
    _reader.releaseLock();
    await _writer.close().toDart;
    await _port.close().toDart;
  }
}
