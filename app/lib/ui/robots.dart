import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'widgets.dart';

/// Gives a painter the time in seconds. The clock runs only while something
/// moves (at most 30 times a second), so a still screen costs nothing.
class _Animated extends StatefulWidget {
  const _Animated({required this.active, required this.painter});
  final bool active;
  final CustomPainter Function(ValueNotifier<double> clock) painter;
  @override
  State<_Animated> createState() => _AnimatedState();
}

class _AnimatedState extends State<_Animated> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final _clock = ValueNotifier<double>(0);

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((elapsed) {
      final now = elapsed.inMicroseconds / 1e6;
      if (now - _clock.value >= 1 / 31 || now < _clock.value) _clock.value = now;
    });
    _sync();
  }

  @override
  void didUpdateWidget(_Animated old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    if (widget.active && !_ticker.isActive) {
      _ticker.start();
    } else if (!widget.active && _ticker.isActive) {
      _ticker.stop();
      _clock.value = 0;
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: CustomPaint(size: Size.infinite, painter: widget.painter(_clock)),
      );
}

Paint _vertical(Rect r, List<Color> colors) => Paint()
  ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: colors).createShader(r);

const _white = [Colors.white, Color(0xFFE6EBF7), Color(0xFFAEB9D6)];
const _navyShine = [Color(0xFF46598F), Color(0xFF0B1636)];
const _redShine = [Color(0xFFFF7A6B), red, Color(0xFF8F0F1C)];

void _rr(Canvas c, double x, double y, double w, double h, double r, List<Color> colors) {
  final rect = Rect.fromLTWH(x, y, w, h);
  c.drawRRect(RRect.fromRectAndRadius(rect, Radius.circular(r)), _vertical(rect, colors));
}

void _around(Canvas c, Offset pivot, double degrees, VoidCallback draw) {
  c.save();
  c.translate(pivot.dx, pivot.dy);
  c.rotate(degrees * math.pi / 180);
  c.translate(-pivot.dx, -pivot.dy);
  draw();
  c.restore();
}

// ================= RC car, seen from above =================
class CarArena extends StatelessWidget {
  const CarArena({super.key, required this.direction, required this.speed, required this.front, required this.rear, required this.hazard});
  final String direction, speed;
  final bool front, rear, hazard;

  @override
  Widget build(BuildContext context) => ClipRect(
        child: _Animated(
          active: direction != 's' || hazard,
          painter: (clock) => _CarPainter(clock, direction, speed, front, rear, hazard),
        ),
      );
}

class _CarPainter extends CustomPainter {
  _CarPainter(this.clock, this.dir, this.speed, this.front, this.rear, this.hazard) : super(repaint: clock);
  final ValueNotifier<double> clock;
  final String dir, speed;
  final bool front, rear, hazard;

  // shift y, turn degrees, road x, road y
  static const _moves = {
    's': [0.0, 0.0, 0.0, 0.0], 'f': [-10.0, 0.0, 0.0, 1.0], 'b': [10.0, 0.0, 0.0, -1.0],
    'l': [0.0, -25.0, .5, 0.0], 'r': [0.0, 25.0, -.5, 0.0], 'fl': [-8.0, -25.0, .5, 1.0],
    'fr': [-8.0, 25.0, -.5, 1.0], 'bl': [8.0, 25.0, .5, -1.0], 'br': [8.0, -25.0, -.5, -1.0],
  };

  @override
  void paint(Canvas canvas, Size size) {
    final t = clock.value;
    final m = _moves[dir]!;
    final rate = {'low': 80.0, 'med': 160.0, 'turbo': 280.0}[speed]!;
    final grid = Paint()..color = const Color(0x12FFFFFF)..strokeWidth = 2;
    for (var x = (m[2] * t * rate) % 32; x < size.width; x += 32) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (var y = (m[3] * t * rate) % 32; y < size.height; y += 32) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    final scale = math.min(1.0, (size.height - 12) / 112).clamp(.4, 1.0);
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(scale);
    canvas.translate(0, m[0]);
    canvas.rotate(m[1] * math.pi / 180);
    canvas.translate(-36, -56);

    if (front) {
      final beam = Path()
        ..moveTo(16, 14)..lineTo(2, -18)..lineTo(32, -18)..lineTo(24, 14)..close()
        ..moveTo(48, 14)..lineTo(40, -18)..lineTo(70, -18)..lineTo(56, 14)..close();
      canvas.drawPath(beam, Paint()..color = const Color(0xD9FFEDE4));
    }
    for (final wheel in const [Offset(4, 20), Offset(58, 20), Offset(4, 70), Offset(58, 70)]) {
      _rr(canvas, wheel.dx, wheel.dy, 10, 22, 4, const [Color(0xFF3A4056), Color(0xFF051A3F)]);
    }
    _rr(canvas, 12, 12, 48, 88, 20, _redShine);
    _rr(canvas, 20, 28, 32, 22, 8, const [Color(0xFFD9F4FF), Color(0xFF4F7FC4), navy]);
    for (final x in [29.0, 43.0]) {
      canvas.drawCircle(Offset(x, 39), 3.5, Paint()..color = emeraldContainer);
    }
    _around(canvas, const Offset(36, 72), 45, () => _rr(canvas, 29, 65, 14, 14, 3, const [Colors.white, Colors.white]));
    if (rear) {
      for (final x in [24.0, 48.0]) {
        canvas.drawCircle(Offset(x, 99), 5, Paint()..color = const Color(0xFFFF5A5A));
      }
    }
    if (hazard && (t % .6) > .3) {
      for (final p in const [Offset(16, 18), Offset(56, 18), Offset(16, 94), Offset(56, 94)]) {
        canvas.drawCircle(p, 5, Paint()..color = const Color(0xFFFFB300));
      }
    }
  }

  @override
  bool shouldRepaint(_CarPainter old) =>
      old.dir != dir || old.speed != speed || old.front != front || old.rear != rear || old.hazard != hazard;
}

// ================= Robo dog with four servo legs =================
class DogStage extends StatelessWidget {
  const DogStage({super.key, required this.pose});

  /// '', walk, dance, wave, sit, crouch, bow, spin, moon or bounce.
  final String pose;

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Robo Dog ${pose.isEmpty ? 'standing' : pose}',
        image: true,
        child: FittedBox(
          child: SizedBox(
            width: 260,
            height: 186,
            // Held postures stand still.
            child: _Animated(
              active: !const ['', 'crouch', 'bow'].contains(pose),
              painter: (clock) => _DogPainter(clock, pose),
            ),
          ),
        ),
      );
}

/// Where every part is at one moment.
class _Pose {
  double dx = 0, dy = 0, turn = 0, scaleX = 1;
  Offset pivot = const Offset(120, 130);
  double nearFront = 0, farFront = 0, nearBack = 0, farBack = 0, head = 0, tail = 0;

  void legs(double front, double back) {
    nearFront = farFront = front;
    nearBack = farBack = back;
  }
}

_Pose _poseAt(String name, double t) {
  double wave(double period, [double shift = 0]) => math.sin(2 * math.pi * (t / period + shift));
  final p = _Pose();
  switch (name) {
    case 'walk':
      final s = 24 * wave(.6);
      p.nearFront = p.farBack = s;
      p.nearBack = p.farFront = -s;
      p.dy = -4 * wave(.3).abs();
      p.tail = 17 * wave(.6);
    case 'dance':
      final k = 38 * wave(.9);
      p.nearFront = p.farBack = k;
      p.nearBack = p.farFront = -k;
      p.turn = 10 * wave(.9);
      p.dy = -18 * wave(.9).abs();
      p.head = 13 * wave(.9, .25);
      p.tail = 17 * wave(.25);
    case 'wave':
      p.pivot = const Offset(80, 164);
      p.turn = -8;
      p.nearFront = -102 + 22 * wave(.5);
      p.tail = 17 * wave(.35);
    case 'sit':
      p.pivot = const Offset(154, 164);
      p.turn = -24;
      p.legs(24, -72);
      p.head = 18;
      p.tail = 17 * wave(.5);
    case 'crouch':
      p.dy = 17;
      p.legs(-50, 50);
    case 'bow':
      p.pivot = const Offset(82, 164);
      p.turn = 15;
      p.legs(-72, -15);
      p.head = -16;
      p.tail = 17 * wave(.3);
    case 'spin':
      p.pivot = const Offset(130, 120);
      final c = math.cos(2 * math.pi * t / .9);
      p.scaleX = c.abs() < .08 ? .08 : c;
    case 'bounce':
      final up = wave(1).abs();
      p.dy = -32 * up;
      p.legs(-35 * up, 35 * up);
      p.tail = 17 * wave(.25);
    case 'moon':
      p.dx = 24 * wave(2);
      final s = 24 * wave(.5);
      p.nearFront = p.nearBack = -s;
      p.farFront = p.farBack = s;
  }
  return p;
}

class _DogPainter extends CustomPainter {
  _DogPainter(this.clock, this.name) : super(repaint: clock);
  final ValueNotifier<double> clock;
  final String name;

  void _leg(Canvas c, double x, double angle, bool far) => _around(c, Offset(x, 112), angle, () {
        _rr(c, x - 9, 104, 18, 52, 9, far ? const [Color(0xFF8D9BC4), Color(0xFF8D9BC4)] : _white);
        _rr(c, x - 11, 148, 25, 16, 8, far ? const [Color(0xFF2A3A6B), Color(0xFF2A3A6B)] : _navyShine);
        c.drawCircle(Offset(x, 112), 8, Paint()..color = const Color(0xFF1B2A55));
        c.drawCircle(Offset(x, 112), 3, Paint()..color = cyan);
      });

  @override
  void paint(Canvas canvas, Size size) {
    final t = clock.value;
    final p = _poseAt(name, t);
    canvas.drawOval(const Rect.fromLTWH(40, 161, 180, 18), Paint()..color = const Color(0x47000000));

    if (name == 'dance' || name == 'moon') {
      for (final n in const [Offset(22, 30), Offset(232, 90), Offset(44, 4)]) {
        final at = n.translate(10, 16 - 5 * math.sin(2 * math.pi * t));
        final ink = Paint()
          ..color = cyan
          ..strokeWidth = 2.5;
        canvas.drawCircle(at, 5, ink);
        canvas.drawLine(at.translate(4, 0), at.translate(4, -18), ink);
        canvas.drawLine(at.translate(4, -18), at.translate(11, -13), ink);
      }
    }

    canvas.save();
    canvas.translate(p.dx, p.dy);
    canvas.translate(p.pivot.dx, p.pivot.dy);
    canvas.rotate(p.turn * math.pi / 180);
    canvas.scale(p.scaleX, 1);
    canvas.translate(-p.pivot.dx, -p.pivot.dy);

    _leg(canvas, 92, p.farBack, true);
    _leg(canvas, 164, p.farFront, true);

    _around(canvas, const Offset(66, 88), p.tail, () {
      canvas.drawPath(
          Path()..moveTo(66, 90)..quadraticBezierTo(42, 80, 38, 52),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 8
            ..strokeCap = StrokeCap.round
            ..color = const Color(0xFF46598F));
      canvas.drawCircle(const Offset(38, 48), 10, Paint()..color = red);
    });

    _rr(canvas, 56, 74, 120, 52, 25, _white);
    canvas.drawPath(
        Path()..moveTo(82, 76)..lineTo(136, 76)..quadraticBezierTo(132, 91, 109, 91)..quadraticBezierTo(86, 91, 82, 76),
        Paint()..color = const Color(0xFF1B2A55));
    _around(canvas, const Offset(115.5, 104.5), 45, () => _rr(canvas, 108, 97, 15, 15, 3, _redShine));

    _around(canvas, const Offset(164, 86), p.head, () {
      _around(canvas, const Offset(154, 46), 18, () => _rr(canvas, 142, 24, 24, 44, 12, _navyShine));
      _rr(canvas, 148, 24, 72, 68, 31, _white);
      _rr(canvas, 166, 40, 58, 30, 15, _navyShine);
      for (final x in [178.0, 202.0]) {
        _rr(canvas, x, 47, 10, 15, 5, const [cyan, cyan]);
      }
      canvas.drawOval(const Rect.fromLTWH(210, 69, 14, 10), Paint()..color = const Color(0xFF1B2A55));
      canvas.drawPath(
          Path()..moveTo(194, 79)..quadraticBezierTo(203, 87, 212, 79),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5
            ..strokeCap = StrokeCap.round
            ..color = const Color(0xFF46598F));
    });

    _leg(canvas, 78, p.nearBack, false);
    _leg(canvas, 150, p.nearFront, false);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_DogPainter old) => old.name != name;
}
