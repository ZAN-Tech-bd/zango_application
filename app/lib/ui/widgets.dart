
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../model.dart';

const navy = Color(0xFF0B1F44);
const surface = Color(0xFFF7F8FA);
const low = Color(0xFFF0F1F3);
const muted = Color(0xFF44464E);
const red = Color(0xFFE11D2E);
const redContainer = Color(0xFFFFEDEB);
const cobalt = Color(0xFF2342C6);
const primaryContainer = Color(0xFFD9E2FF);
const emeraldContainer = Color(0xFFBEFFDB);
const onEmerald = Color(0xFF002113);
const warnContainer = Color(0xFFFFEDE4);
const line = Color(0xFFC5C6CF);
const cyan = Color(0xFF52E0F2);

Widget art(String name, double size) =>
    SvgPicture.asset('assets/art/$name.svg', width: size, height: size);

/// White (or navy) rounded card, the basic surface of the design.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.color = Colors.white, this.padding = const EdgeInsets.all(16), this.onTap});
  final Widget child;
  final Color color;
  final EdgeInsets padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: color,
        elevation: 1,
        shadowColor: const Color(0x330B1F44),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: color == Colors.white ? const Color(0x66C5C6CF) : color),
        ),
        child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
      );
}

/// Small icon-over-label button. [onHold] makes it momentary (horn).
class TileButton extends StatelessWidget {
  const TileButton({
    super.key,
    this.icon,
    this.picture,
    required this.label,
    this.onTap,
    this.onHold,
    this.selected = false,
    this.height = 54,
    this.showLabel = true,
    this.badge,
  });
  final IconData? icon;

  /// Name of a colour picture in assets/art, used instead of [icon].
  final String? picture;
  final String label;
  final VoidCallback? onTap;
  final ValueChanged<bool>? onHold;
  final bool selected, showLabel;
  final double height;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final tile = Material(
      color: selected ? warnContainer : Colors.white,
      elevation: 1,
      shadowColor: const Color(0x330B1F44),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: selected ? const Color(0xFFF0C4A8) : const Color(0x66C5C6CF)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onHold == null ? onTap : () {},
        child: SizedBox(
          height: height,
          child: Stack(children: [
            Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  if (picture != null)
                    art(picture!, height > 70 ? 46 : (showLabel ? 28 : 32))
                  else
                    Icon(icon, size: height > 70 ? 32 : 22, color: height > 70 ? cobalt : navy),
                  if (showLabel)
                    Text(label, style: TextStyle(fontWeight: FontWeight.w800, fontSize: height > 70 ? 15 : 11)),
                ]),
              ),
            ),
            if (badge != null)
              Positioned(top: 4, right: 8, child: Text(badge!, style: const TextStyle(color: red, fontSize: 10))),
          ]),
        ),
      ),
    );
    if (onHold == null) return Semantics(button: true, label: label, child: tile);
    return Semantics(
      button: true,
      label: label,
      child: Listener(
        onPointerDown: (_) => onHold!(true),
        onPointerUp: (_) => onHold!(false),
        onPointerCancel: (_) => onHold!(false),
        child: tile,
      ),
    );
  }
}

class Segmented extends StatelessWidget {
  const Segmented({super.key, required this.options, required this.selected, required this.onSelect, this.height = 40, this.dark = false});
  final Map<String, String> options;
  final String selected;
  final ValueChanged<String> onSelect;
  final double height;
  final bool dark;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(color: low, borderRadius: BorderRadius.circular(16)),
        child: Row(children: [
          for (final o in options.entries)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onSelect(o.key),
                child: Container(
                  height: height,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selected == o.key ? (dark ? navy : Colors.white) : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(o.value,
                        style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: selected == o.key ? (dark ? Colors.white : navy) : muted)),
                  ),
                ),
              ),
            ),
        ]),
      );
}

/// Game-style stick. Drag from the middle, let go to stop.
class Joystick extends StatefulWidget {
  const Joystick({super.key, required this.size, required this.ways, required this.direction, required this.onChanged, this.axis, this.label = 'Joystick'});

  /// Lock the stick to one axis; null moves freely.
  final Axis? axis;

  final String label;
  final double size;
  final int ways;

  /// Current direction from the model, so keyboard and voice move the knob too.
  final String direction;
  final ValueChanged<String> onChanged;

  @override
  State<Joystick> createState() => _JoystickState();
}

class _JoystickState extends State<Joystick> {
  Offset? _drag;
  int? _pointer;
  String _last = 's';

  static const _vectors = {
    's': Offset.zero, 'f': Offset(0, -1), 'b': Offset(0, 1), 'l': Offset(-1, 0), 'r': Offset(1, 0),
    'fl': Offset(-.7, -.7), 'fr': Offset(.7, -.7), 'bl': Offset(-.7, .7), 'br': Offset(.7, .7),
  };

  void _move(Offset local) {
    final radius = widget.size / 2;
    var offset = local - Offset(radius, radius);
    if (widget.axis == Axis.vertical) offset = Offset(0, offset.dy);
    if (widget.axis == Axis.horizontal) offset = Offset(offset.dx, 0);
    final max = radius * .56;
    if (offset.distance > max) offset = offset / offset.distance * max;
    final d = directionFor(offset.dx / max, offset.dy / max, widget.ways, previous: _last);
    setState(() => _drag = offset);
    if (d != _last) {
      HapticFeedback.selectionClick();
      _last = d;
      widget.onChanged(d);
    }
  }

  void _release(int pointer) {
    if (pointer != _pointer || !mounted) return;
    _pointer = null;
    setState(() => _drag = null);
    if (_last != 's') {
      _last = 's';
      widget.onChanged('s');
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    final knob = _drag ?? (_vectors[widget.direction] ?? Offset.zero) * (size * .28);
    Widget arrow(Alignment a, IconData icon) => Align(alignment: a, child: Icon(icon, color: cobalt, size: size * .15));
    return Semantics(
      label: widget.label,
      // The gesture detector claims the drag so that a scrolling page does not steal it.
      child: GestureDetector(
        onVerticalDragStart: (_) {},
        onHorizontalDragStart: (_) {},
        child: Listener(
          onPointerDown: (e) {
            if (_pointer != null) return;
            _pointer = e.pointer;
            _move(e.localPosition);
          },
          onPointerMove: (e) {
            if (e.pointer == _pointer) _move(e.localPosition);
          },
          onPointerUp: (e) => _release(e.pointer),
          onPointerCancel: (e) => _release(e.pointer),
          child: Container(
            width: size,
            height: size,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(colors: [Color(0xFFDBE3FF), Color(0xFFDBE3FF), Colors.white, Colors.white, Color(0xFFEEF1FB)], stops: [0, .5, .52, .9, 1]),
              boxShadow: [BoxShadow(color: Color(0x220B1F44), blurRadius: 20, offset: Offset(0, 8))],
            ),
            child: Stack(children: [
              if (widget.axis != Axis.horizontal) ...[
                arrow(Alignment.topCenter, Icons.keyboard_arrow_up),
                arrow(Alignment.bottomCenter, Icons.keyboard_arrow_down),
              ],
              if (widget.axis != Axis.vertical) ...[
                arrow(Alignment.centerLeft, Icons.keyboard_arrow_left),
                arrow(Alignment.centerRight, Icons.keyboard_arrow_right),
              ],
              Center(
                child: Transform.translate(
                  offset: knob,
                  child: Container(
                    width: size * .44,
                    height: size * .44,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(center: Alignment(-.25, -.4), colors: [Color(0xFF7F9BFF), cobalt, Color(0xFF14237A)], stops: [0, .55, 1]),
                      boxShadow: [BoxShadow(color: Color(0x6614237A), blurRadius: 14, offset: Offset(0, 8))],
                    ),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    // Leaving the screen while holding the stick must still stop the robot.
    if (_last != 's') {
      final stop = widget.onChanged;
      WidgetsBinding.instance.addPostFrameCallback((_) => stop('s'));
    }
    super.dispose();
  }
}

/// Arrow buttons that drive while held, the other choice instead of [Joystick].
/// Two fingers can press two arrows; with 8 [ways] the corners press both.
class DPad extends StatefulWidget {
  const DPad({super.key, required this.size, required this.ways, required this.direction, required this.onChanged, this.axis, this.label = 'Arrow buttons'});
  final double size;
  final int ways;
  final Axis? axis;
  final String direction, label;
  final ValueChanged<String> onChanged;

  @override
  State<DPad> createState() => _DPadState();
}

class _DPadState extends State<DPad> {
  /// What each finger on the pad is pressing, oldest first.
  final Map<int, String> _fingers = {};
  String _last = 's';

  String _at(Offset p) {
    final size = widget.size;
    if (p.dx < 0 || p.dy < 0 || p.dx > size || p.dy > size) return '';
    if (widget.axis == Axis.vertical) return p.dy < size / 2 ? 'f' : 'b';
    if (widget.axis == Axis.horizontal) return p.dx < size / 2 ? 'l' : 'r';
    final column = (p.dx * 3 / size).floor().clamp(0, 2), row = (p.dy * 3 / size).floor().clamp(0, 2);
    final v = row == 0 ? 'f' : row == 2 ? 'b' : '';
    final h = column == 0 ? 'l' : column == 2 ? 'r' : '';
    if (v.isNotEmpty && h.isNotEmpty && widget.ways == 4) return '';
    return '$v$h';
  }

  void _update() {
    if (!mounted) return; // a finger lifted after leaving the page
    final pressed = _fingers.values.join();
    String d;
    if (widget.ways == 4 && widget.axis == null) {
      // A walking robot takes one direction: the latest one.
      d = _fingers.values.lastWhere((v) => v.isNotEmpty, orElse: () => 's');
    } else {
      final v = pressed.contains('f') ? 'f' : pressed.contains('b') ? 'b' : '';
      final h = pressed.contains('l') ? 'l' : pressed.contains('r') ? 'r' : '';
      d = '$v$h'.isEmpty ? 's' : '$v$h';
    }
    setState(() {});
    if (d != _last) {
      if (d != 's') HapticFeedback.selectionClick();
      _last = d;
      widget.onChanged(d);
    }
  }

  void _finger(PointerEvent e) {
    _fingers[e.pointer] = _at(e.localPosition);
    _update();
  }

  void _lift(PointerEvent e) {
    if (_fingers.remove(e.pointer) != null) _update();
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    final shown = _fingers.isEmpty ? (widget.direction == 's' ? '' : widget.direction) : _fingers.values.join();
    Widget key(String d, IconData icon, Rect where) {
      final on = shown.contains(d);
      return Positioned.fromRect(
        rect: where.deflate(3),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(size * .11),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: on ? const [Color(0xFF14237A), cobalt] : const [Color(0xFF7F9BFF), cobalt],
            ),
            boxShadow: [BoxShadow(color: const Color(0x5514237A), blurRadius: on ? 3 : 10, offset: Offset(0, on ? 1 : 5))],
          ),
          child: Icon(icon, color: on ? cyan : Colors.white, size: where.shortestSide * .7),
        ),
      );
    }

    final half = size / 2, third = size / 3;
    final keys = switch (widget.axis) {
      Axis.vertical => [
          key('f', Icons.keyboard_arrow_up, Rect.fromLTWH(size * .14, 0, size * .72, half)),
          key('b', Icons.keyboard_arrow_down, Rect.fromLTWH(size * .14, half, size * .72, half)),
        ],
      Axis.horizontal => [
          key('l', Icons.keyboard_arrow_left, Rect.fromLTWH(0, size * .14, half, size * .72)),
          key('r', Icons.keyboard_arrow_right, Rect.fromLTWH(half, size * .14, half, size * .72)),
        ],
      null => [
          key('f', Icons.keyboard_arrow_up, Rect.fromLTWH(third, 0, third, third)),
          key('l', Icons.keyboard_arrow_left, Rect.fromLTWH(0, third, third, third)),
          key('r', Icons.keyboard_arrow_right, Rect.fromLTWH(third * 2, third, third, third)),
          key('b', Icons.keyboard_arrow_down, Rect.fromLTWH(third, third * 2, third, third)),
        ],
    };

    return Semantics(
      label: widget.label,
      // Claims drags, so that a scrolling page does not steal a held button.
      child: GestureDetector(
        onVerticalDragStart: (_) {},
        onHorizontalDragStart: (_) {},
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: _finger,
          onPointerMove: _finger,
          onPointerUp: _lift,
          onPointerCancel: _lift,
          child: SizedBox(width: size, height: size, child: Stack(children: keys)),
        ),
      ),
    );
  }

  @override
  void dispose() {
    // Leaving the screen while holding a button must still stop the robot.
    if (_last != 's') {
      final stop = widget.onChanged;
      WidgetsBinding.instance.addPostFrameCallback((_) => stop('s'));
    }
    super.dispose();
  }
}
