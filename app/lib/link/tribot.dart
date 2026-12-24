// ZAN TriBot (ESP32) speaks HTTP, see its web_controller.ino. This turns the
// app's commands into those requests, so the robot needs no new code.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'link.dart';

class TriBotLink implements Link {
  TriBotLink._(this._base);

  final Uri _base;
  final _client = HttpClient()..connectionTimeout = const Duration(seconds: 3);
  final _lines = StreamController<String>();
  Timer? _repeat, _poll;
  Future<void> _queue = Future.value();
  String _ir = '', _mode = '';
  int _failures = 0;
  bool _polling = false, _closed = false;

  /// [host] is an address, optionally with a port: "192.168.4.1".
  static Future<TriBotLink> connect(String host) async {
    final link = TriBotLink._(Uri.parse('http://$host'));
    try {
      await link._status();
    } catch (_) {
      await link.close();
      throw Exception('No TriBot answered at $host. Join its Wi-Fi first.');
    }
    link._poll = Timer.periodic(const Duration(milliseconds: 500), (_) => link._tick());
    return link;
  }

  @override
  String get name => 'ZAN TriBot';
  @override
  LinkKind get kind => LinkKind.wifi;
  @override
  Stream<String> get incoming => _lines.stream;

  void _emit(String line) {
    if (!_lines.isClosed) _lines.add(line);
  }

  Future<String> _get(String path, Map<String, String> query) async {
    final uri = _base.replace(path: path, queryParameters: query.isEmpty ? null : query);
    final request = await _client.getUrl(uri);
    final response = await request.close().timeout(const Duration(seconds: 3));
    return response.transform(utf8.decoder).join();
  }

  /// The robot answers one request at a time, so send them in order.
  Future<String> _ordered(String path, [Map<String, String> query = const {}]) {
    final result = _queue.then<String>((_) async => _closed ? '' : await _get(path, query));
    _queue = result.then((_) {}, onError: (_) {});
    return result;
  }

  Future<void> _status() async {
    final json = jsonDecode(await _ordered('/status')) as Map<String, dynamic>;
    final mode = '${json['mode']}', ir = '${json['ir']}';
    if (mode != _mode) _emit('MODE: ${_mode = mode}');
    if (ir != _ir) _emit('IR:${_ir = ir}');
  }

  Future<void> _tick() async {
    if (_polling || _closed) return;
    _polling = true;
    try {
      await _status();
      _failures = 0;
    } catch (_) {
      if (++_failures >= 4) await _lines.close(); // the app shows "Connection lost"
    } finally {
      _polling = false;
    }
  }

  Future<void> _lfr(Map<String, String> query) async {
    final json = jsonDecode(await _ordered('/lfr', query)) as Map<String, dynamic>;
    _emit('PID:${json.entries.map((e) => '${e.key}=${e.value}').join(',')}');
  }

  @override
  Future<void> send(String data) async {
    final text = data.trim();
    if (text.length == 1 && 'FBLRGIHJS'.contains(text)) {
      _repeat?.cancel();
      // The robot stops by itself after 600 ms without a command, so repeat a held direction.
      if (text != 'S') {
        _repeat = Timer.periodic(const Duration(milliseconds: 250), (_) {
          _ordered('/cmd', {'c': text}).then((_) {}, onError: (_) {});
        });
      }
      await _ordered('/cmd', {'c': text});
    } else if (text.length == 1 && '0123456789q'.contains(text)) {
      final level = text == 'q' ? 10 : int.parse(text).clamp(1, 9);
      await _ordered('/speed', {'v': '$level'});
    } else if (text == 'GO' || text == 'STOP') {
      await _ordered('/mode', {'m': text == 'GO' ? 'LFR' : 'RC'});
    } else if (text == 'GET') {
      await _lfr(const {});
    } else if (text == 'SAVE' || text == 'RESET') {
      await _lfr({text.toLowerCase(): '1'});
    } else if (RegExp(r'^(KP|KD|SPD|SPIN)=-?[\d.]+$').hasMatch(text)) {
      final parts = text.split('=');
      await _lfr({const {'KP': 'kp', 'KD': 'kd', 'SPD': 'speed', 'SPIN': 'spin'}[parts[0]]!: parts[1]});
    } else {
      _emit('The TriBot has no command for "$text"');
    }
  }

  @override
  Future<void> close() async {
    _repeat?.cancel();
    _poll?.cancel();
    // Let a queued Stop reach the robot first.
    await _queue.timeout(const Duration(seconds: 2), onTimeout: () {});
    _closed = true;
    _client.close(force: true);
    if (!_lines.isClosed) unawaited(_lines.close());
  }
}
