import 'link.dart';

/// Serial ports are only offered by the web version (Chrome / Edge on a computer).
bool get serialSupported => false;

Future<Link> connectSerial() => throw UnsupportedError('Serial ports need the web version');
