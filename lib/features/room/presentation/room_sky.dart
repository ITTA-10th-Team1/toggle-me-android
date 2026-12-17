import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../domain/room_weather.dart';

/// A Flutter overlay in the empty space above the room's sloping walls.
class RoomSky extends StatefulWidget {
  const RoomSky({super.key, required this.weather, this.now = DateTime.now});

  final RoomWeather weather;
  final DateTime Function() now;

  @override
  State<RoomSky> createState() => _RoomSkyState();
}

class _RoomSkyState extends State<RoomSky>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  Timer? _transition;
  bool _daytime = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _updateTime();
  }

  @override
  void didUpdateWidget(RoomSky oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.weather != oldWidget.weather || widget.now != oldWidget.now) {
      _updateTime();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) setState(_updateTime);
  }

  // Shift UTC for Korean civil time, independent of the device time zone.
  void _updateTime() {
    _transition?.cancel();
    if (widget.weather != RoomWeather.clear) return;
    final kst = widget.now().toUtc().add(const Duration(hours: 9));
    _daytime = kst.hour >= 6 && kst.hour < 18;
    final nextHour = kst.hour < 6 ? 6 : (_daytime ? 18 : 30);
    final next = DateTime.utc(kst.year, kst.month, kst.day, nextHour);
    _transition = Timer(next.difference(kst), () => setState(_updateTime));
  }

  late final _cycle = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 24),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _cycle.value = 0;
    } else if (!_cycle.isAnimating) {
      _cycle.repeat();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _transition?.cancel();
    _cycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final clear = widget.weather == RoomWeather.clear;
    return IgnorePointer(
      child: ExcludeSemantics(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final height = constraints.maxHeight;
            // The roof peak sits roughly 0.4 room widths above the centre.
            final clearance = math.max(height * .09, height / 2 - width * .40);
            final y = math.min(
              math.min(height * .16, width * .25),
              clearance / 2,
            );
            final extent = math.min(
              width * (clear ? .24 : .31),
              y * (clear ? 1.55 : 2.8),
            );
            final size = Size(extent, clear ? extent : extent * .58);
            return AnimatedBuilder(
              animation: _cycle,
              child: Align(
                alignment: Alignment.topLeft,
                child: RepaintBoundary(
                  child: CustomPaint(
                    key: ValueKey(
                      clear ? (_daytime ? 'sun' : 'moon') : 'cloud',
                    ),
                    size: size,
                    painter: clear
                        ? (_daytime
                              ? const _SunPainter()
                              : const _MoonPainter())
                        : _CloudPainter(
                            dark: widget.weather == RoomWeather.cloudy,
                          ),
                  ),
                ),
              ),
              builder: (context, child) {
                final phase = _cycle.value * 2 * math.pi;
                final x = clear ? .26 : .5 - .24 * math.cos(phase);
                return Transform.translate(
                  offset: Offset(
                    width * x - size.width / 2,
                    y -
                        size.height / 2 +
                        (clear
                            ? math.min(3.0, y * .15) * math.sin(phase * 3)
                            : 0),
                  ),
                  child: child,
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _SunPainter extends CustomPainter {
  const _SunPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100);
    canvas.translate(50, 50);
    const center = Offset.zero;
    final paint = Paint();
    paint.shader = const RadialGradient(
      colors: [Color(0x66FFD55C), Color(0x00FFCF66)],
      stops: [.28, 1],
    ).createShader(Rect.fromCircle(center: center, radius: 50));
    canvas.drawCircle(center, 50, paint);

    // Rounded little rays with the same bevel as the room's furniture.
    for (var i = 0; i < 8; i++) {
      canvas.save();
      canvas.rotate(i * math.pi / 4 + .12);
      final rect = Rect.fromCenter(
        center: const Offset(0, -39),
        width: 7,
        height: i.isEven ? 15 : 12,
      );
      paint.shader = const LinearGradient(
        colors: [Color(0xFFFFC245), Color(0xFFFFE28E), Color(0xFFF99C30)],
        stops: [0, .32, 1],
      ).createShader(rect);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(4)),
        paint,
      );
      canvas.restore();
    }

    paint.shader = const RadialGradient(
      center: Alignment(-.34, -.45),
      radius: .76,
      colors: [
        Color(0xFFFFF5B1),
        Color(0xFFFFDD59),
        Color(0xFFFFB039),
        Color(0xFFF58C31),
        Color(0xFFFFB95A),
      ],
      stops: [0, .46, .79, .94, 1],
    ).createShader(Rect.fromCircle(center: center, radius: 27));
    canvas.drawCircle(center, 27, paint);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: 21),
      3.65,
      .63,
      false,
      Paint()
        ..color = const Color(0x9AFFFFDE)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 3.5,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SunPainter oldDelegate) => false;
}

class _MoonPainter extends CustomPainter {
  const _MoonPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100);
    final crescent = Path()
      ..moveTo(42, 14)
      ..cubicTo(47, 13, 48, 16, 46, 20)
      ..cubicTo(33, 44, 52, 66, 77, 59)
      ..cubicTo(82, 58, 84, 61, 81, 66)
      ..cubicTo(63, 96, 17, 85, 15, 51)
      ..cubicTo(14, 32, 27, 17, 42, 14)
      ..close();
    final paint = Paint();
    paint.color = const Color(0xFFE8AD55);
    canvas.drawPath(crescent.shift(const Offset(1, 2)), paint);
    paint.shader = const RadialGradient(
      center: Alignment(-.45, -.31),
      radius: .83,
      colors: [
        Color(0xFFFFF6C7),
        Color(0xFFFFE58B),
        Color(0xFFFFC75D),
        Color(0xFFFFDE90),
      ],
      stops: [0, .56, .89, 1],
    ).createShader(crescent.getBounds());
    canvas.drawPath(crescent, paint);
    for (final (x, y, radius) in const [
      (26.0, 46.0, 3.6),
      (32.0, 57.0, 2.2),
      (51.0, 73.0, 3.0),
    ]) {
      final center = Offset(x, y);
      paint.shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFE7B449), Color(0xFFFFEFA1)],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
      canvas.drawCircle(center, radius, paint);
    }
    paint.shader = null;
    paint.color = const Color(0xFFFAB442);
    for (final (x, y, radius) in const [(68.0, 26.0, 8.0), (84.0, 43.0, 4.5)]) {
      final star = Path()
        ..moveTo(x, y - radius)
        ..quadraticBezierTo(x, y, x + radius, y)
        ..quadraticBezierTo(x, y, x, y + radius)
        ..quadraticBezierTo(x, y, x - radius, y)
        ..quadraticBezierTo(x, y, x, y - radius);
      canvas.drawPath(star, paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MoonPainter oldDelegate) => false;
}

class _CloudPainter extends CustomPainter {
  const _CloudPainter({required this.dark});
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 120);
    final palette = dark
        ? const [
            Color(0xFFD2D9E3),
            Color(0xFF98A5BB),
            Color(0xFF69778E),
            Color(0xFF526078),
          ]
        : const [
            Color(0xFFFFFFFF),
            Color(0xFFF1F4F8),
            Color(0xFFCCD7E3),
            Color(0xFFAEBFD2),
          ];
    final body = Path()
      ..moveTo(26, 60)
      ..cubicTo(2, 61, 1, 27, 23, 25)
      ..cubicTo(30, 3, 59, -2, 72, 19)
      ..cubicTo(85, 12, 100, 23, 100, 33)
      ..cubicTo(118, 34, 119, 58, 101, 60)
      ..cubicTo(80, 63, 44, 62, 26, 60)
      ..close();
    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: palette,
        stops: const [0, .4, .79, 1],
      ).createShader(body.getBounds());
    canvas.drawPath(body, paint);
    canvas.clipPath(body);

    // Feather each lobe into its neighbours, keeping the underside in shade.
    for (final (x, y, radius) in const [
      (82.0, 37.0, 21.0),
      (99.0, 47.0, 15.0),
      (48.0, 32.0, 28.0),
      (26.0, 43.0, 19.0),
      (63.0, 49.0, 21.0),
    ]) {
      final center = Offset(x, y);
      paint.shader = RadialGradient(
        center: const Alignment(-.36, -.58),
        radius: .79,
        colors: [palette[0], palette[1], palette[2], palette[2].withAlpha(0)],
        stops: const [0, .45, .82, 1],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
      canvas.drawCircle(center, radius, paint);
    }
    paint.shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [palette.last.withAlpha(0), palette.last.withAlpha(210)],
    ).createShader(const Rect.fromLTWH(0, 39, 120, 24));
    canvas.drawRect(body.getBounds(), paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CloudPainter oldDelegate) => dark != oldDelegate.dark;
}
