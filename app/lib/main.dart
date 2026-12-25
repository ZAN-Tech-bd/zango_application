import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'model.dart';
import 'ui/dashboard.dart';
import 'ui/lfr.dart';
import 'ui/screens.dart';
import 'ui/sheets.dart';
import 'ui/widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(ZanGoApp(model: AppModel(await SharedPreferences.getInstance())));
}

class ZanGoApp extends StatelessWidget {
  const ZanGoApp({super.key, required this.model});
  final AppModel model;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'ZanGo — ZAN Tech',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          fontFamily: 'Roboto',
          colorScheme: ColorScheme.fromSeed(seedColor: cobalt, primary: navy, surface: surface),
          scaffoldBackgroundColor: surface,
        ),
        home: Shell(model: model),
      );
}

class Shell extends StatefulWidget {
  const Shell({super.key, required this.model});
  final AppModel model;
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with WidgetsBindingObserver {
  String _page = 'hub';
  bool _tall = false;
  bool _fullScreen = false;

  /// A phone lying flat becomes a full-screen game controller.
  void _useFullScreen(bool on) {
    if (on == _fullScreen) return;
    _fullScreen = on;
    SystemChrome.setEnabledSystemUIMode(on ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge);
  }

  /// Lines frozen on screen while the monitor is paused.
  List<LogLine>? _frozen;
  final _raw = TextEditingController();
  final Set<String> _held = {};

  AppModel get m => widget.model;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    HardwareKeyboard.instance.addHandler(_key);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    HardwareKeyboard.instance.removeHandler(_key);
    _raw.dispose();
    super.dispose();
  }

  /// Never leave a robot moving when the app goes to the background.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      _held.clear();
      m.stopAll();
    }
  }

  void _go(String page) {
    _held.clear();
    m.stopAll();
    setState(() => _page = page);
  }

  // ---------- keyboard: arrows / WASD, H = horn, Space = stop ----------
  bool _key(KeyEvent event) {
    if (event is KeyRepeatEvent || (_page != 'car' && _page != 'dog')) return false;
    if (ModalRoute.of(context)?.isCurrent != true) return false;
    final focus = FocusManager.instance.primaryFocus?.context;
    if (focus?.findAncestorWidgetOfExactType<EditableText>() != null) return false;

    final down = event is KeyDownEvent;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.keyH && _page == 'car') {
      m.setHorn(down);
      return true;
    }
    if (key == LogicalKeyboardKey.space) {
      if (down) {
        _held.clear();
        m.stopAll();
      }
      return true;
    }
    final dir = {
      LogicalKeyboardKey.arrowUp: 'f', LogicalKeyboardKey.keyW: 'f',
      LogicalKeyboardKey.arrowDown: 'b', LogicalKeyboardKey.keyS: 'b',
      LogicalKeyboardKey.arrowLeft: 'l', LogicalKeyboardKey.keyA: 'l',
      LogicalKeyboardKey.arrowRight: 'r', LogicalKeyboardKey.keyD: 'r',
    }[key];
    if (dir == null) return false;
    down ? _held.add(dir) : _held.remove(dir);
    final v = _held.contains('f') ? 'f' : _held.contains('b') ? 'b' : '';
    final h = _held.contains('l') ? 'l' : _held.contains('r') ? 'r' : '';
    final all = '$v$h'.isEmpty ? 's' : '$v$h';
    if (_page == 'car') {
      m.drive(all);
      setState(() {});
    } else {
      final four = all == 's' ? 's' : all.substring(all.length - 1);
      if (four != m.dogDir) m.dogWalk(four);
    }
    return true;
  }

  // ---------- header ----------
  Widget _header(bool narrow, {bool slim = false}) {
    final hub = _page == 'hub';
    Widget round(IconData icon, String tip, VoidCallback onTap, {bool on = false}) => IconButton.outlined(
          tooltip: tip,
          onPressed: onTap,
          icon: Icon(icon),
          visualDensity: slim ? VisualDensity.compact : null,
          style: IconButton.styleFrom(backgroundColor: on ? navy : Colors.white, foregroundColor: on ? Colors.white : navy, side: const BorderSide(color: line)),
        );
    final label = m.connected ? 'Connected' : 'Connect';
    final icon = !m.connected ? Icons.bluetooth : Icons.check_circle;
    final style = FilledButton.styleFrom(
        backgroundColor: m.connected ? emeraldContainer : cobalt, foregroundColor: m.connected ? onEmerald : Colors.white);
    return Padding(
      padding: slim ? const EdgeInsets.fromLTRB(12, 2, 12, 2) : const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Row(spacing: 6, children: [
        if (!hub) round(Icons.arrow_back, 'Back to Hub', () => _go('hub')),
        if (hub)
          ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.asset('assets/icon.png', width: 40, height: 40, cacheWidth: 120)),
        Expanded(
          flex: slim && _page == 'car' ? 2 : 1,
          child: hub
              ? const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('ZanGo', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, height: 1.1)),
                  Text('by ZAN Tech', style: TextStyle(fontSize: 12, color: muted)),
                ])
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(apps.firstWhere((a) => a.id == _page).title,
                      style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                ),
        ),
        // Sideways there is room for the car's driving switches up here.
        if (slim && !narrow && _page == 'car') Flexible(flex: 3, child: Align(alignment: Alignment.centerRight, child: CarOptions(model: m))),
        if (slim && !narrow && _page == 'dog') PadSwitch(model: m),
        (narrow || slim) && !hub
            ? IconButton.filled(tooltip: label, onPressed: () => showConnect(context, m), style: style, icon: Icon(icon))
            : FilledButton.icon(onPressed: () => showConnect(context, m), style: style, icon: Icon(icon, size: 18), label: Text(label)),
        round(Icons.terminal, 'Serial Monitor', m.toggleMonitor, on: m.monitorOpen),
        if (!hub && _page != 'panel') round(Icons.settings_outlined, 'Button settings', () => showSettings(context, m, _page)),
      ]),
    );
  }

  // ---------- serial monitor, stays open while driving ----------
  Widget _monitor({required bool side}) {
    void sendRaw() {
      if (_raw.text.isEmpty) return;
      m.send(_raw.text, 'Manual');
      _raw.clear();
    }

    Widget small(IconData icon, String tip, VoidCallback onTap) =>
        IconButton(
            tooltip: tip,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 36),
            style: IconButton.styleFrom(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
            iconSize: 18,
            onPressed: onTap,
            icon: Icon(icon));
    String two(int n) => n.toString().padLeft(2, '0');

    return Material(
      color: Colors.white,
      elevation: 8,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
        child: Column(children: [
          Row(children: [
            const Icon(Icons.terminal, size: 18),
            const SizedBox(width: 6),
            const Expanded(child: Text('Serial Monitor', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13))),
            small(_frozen == null ? Icons.pause : Icons.play_arrow, _frozen == null ? 'Pause' : 'Resume',
                () => setState(() => _frozen = _frozen == null ? [...m.logs] : null)),
            small(Icons.delete_outline, 'Clear', () {
              _frozen = null;
              m.clearLogs();
              setState(() {});
            }),
            if (!side) small(_tall ? Icons.expand_more : Icons.expand_less, _tall ? 'Shrink' : 'Expand', () => setState(() => _tall = !_tall)),
            small(Icons.close, 'Close monitor', m.toggleMonitor),
          ]),
          Expanded(
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(color: navy, borderRadius: BorderRadius.circular(12)),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: ListenableBuilder(
                listenable: m.logTick,
                builder: (context, _) => (_frozen ?? m.logs).isEmpty
                  ? const Text('No data yet. Press any button.', style: TextStyle(color: Color(0xFFFFC9A8), fontSize: 12))
                  : ListView.builder(
                      reverse: true, // newest line stays in view
                      itemCount: (_frozen ?? m.logs).length,
                      itemBuilder: (context, i) {
                        final lines = _frozen ?? m.logs;
                        final l = lines[lines.length - 1 - i];
                        final color = switch (l.dir) { 'TX' => const Color(0xFF8FB0FF), 'RX' => emeraldContainer, _ => const Color(0xFFFFC9A8) };
                        return Text.rich(
                          TextSpan(children: [
                            TextSpan(text: '${two(l.time.minute)}:${two(l.time.second)}  ', style: const TextStyle(color: Color(0xFF8B9AC4))),
                            TextSpan(text: '${l.dir}  ', style: TextStyle(color: color)),
                            TextSpan(text: l.data, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                            TextSpan(text: l.label.isEmpty ? '' : '   ${l.label}', style: const TextStyle(color: Color(0xFF8B9AC4))),
                          ]),
                          style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        );
                      },
                    ),
              ),
            ),
          ),
          if (side || _tall) ...[
            const SizedBox(height: 6),
            Row(spacing: 8, children: [
              Expanded(child: TextField(controller: _raw, onSubmitted: (_) => sendRaw(), decoration: const InputDecoration(hintText: 'Type data to send', isDense: true, border: OutlineInputBorder()))),
              FilledButton(onPressed: sendRaw, child: const Text('Send')),
            ]),
          ],
        ]),
      ),
    );
  }

  Widget _body() => switch (_page) {
        'car' => CarScreen(model: m),
        'dog' => DogScreen(model: m),
        'voice' => VoiceScreen(model: m),
        'lfr' => LfrScreen(model: m),
        'panel' => PanelScreen(model: m),
        _ => HubScreen(onOpen: _go),
      };

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: m,
        builder: (context, _) {
          final size = MediaQuery.sizeOf(context);
          final sideways = isSideways(size);
          _useFullScreen(sideways);
          final side = m.monitorOpen && (size.width >= 1000 || sideways);
          final dock = m.monitorOpen && !side;
          final items = [('hub', 'Hub', 'hub'), for (final a in apps) (a.id, a.name, a.art)];

          Widget navItem((String, String, String) item) => InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => _go(item.$1),
                child: Ink(
                  padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                  decoration: BoxDecoration(color: _page == item.$1 ? primaryContainer : Colors.transparent, borderRadius: BorderRadius.circular(12)),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    art(item.$3, 30),
                    Text(item.$2, maxLines: 1, softWrap: false, overflow: TextOverflow.fade, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                  ]),
                ),
              );

          final content = Column(children: [
            LayoutBuilder(builder: (context, box) => _header(box.maxWidth < (sideways ? 560 : 420), slim: sideways)),
            Expanded(child: _body()),
            if (dock) SizedBox(height: _tall ? size.height * .5 : (size.height < 720 ? 112 : 150), child: _monitor(side: false)),
          ]);

          return Scaffold(
            body: SafeArea(
              child: Row(children: [
                Expanded(child: content),
                if (side) SizedBox(width: sideways ? (size.width * .25).clamp(150.0, 220.0) : 320, child: _monitor(side: true)),
              ]),
            ),
            bottomNavigationBar: sideways
                ? null
                : Material(
                    color: Colors.white,
                    child: SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.all(6),
                        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          for (final i in items) Flexible(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 130), child: SizedBox(width: double.infinity, child: navItem(i)))),
                        ]),
                      ),
                    ),
                  ),
          );
        },
      );
}
