import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../domain/room_weather.dart';

/// Drive the home background and sky from the same Korean civil time.
class RoomDaylight extends StatefulWidget {
  const RoomDaylight({
    super.key,
    required this.builder,
    this.now = DateTime.now,
  });

  final Widget Function(BuildContext context, bool isNight) builder;
  final DateTime Function() now;

  @override
  State<RoomDaylight> createState() => _RoomDaylightState();
}

class _RoomDaylightState extends State<RoomDaylight>
    with WidgetsBindingObserver {
  Timer? _transition;
  late bool _isNight;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _updateTime();
  }

  @override
  void didUpdateWidget(RoomDaylight oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.now != oldWidget.now) _updateTime();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) setState(_updateTime);
  }

  void _updateTime() {
    _transition?.cancel();
    final kst = widget.now().toUtc().add(const Duration(hours: 9));
    _isNight = kst.hour < 6 || kst.hour >= 18;
    final nextHour = kst.hour < 6 ? 6 : (kst.hour < 18 ? 18 : 30);
    final next = DateTime.utc(kst.year, kst.month, kst.day, nextHour);
    _transition = Timer(next.difference(kst), () => setState(_updateTime));
  }

  @override
  void dispose() {
    _transition?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _isNight);
}

class RoomSky extends StatefulWidget {
  const RoomSky({super.key, required this.weather, required this.isNight});
  final RoomWeather? weather;
  final bool isNight;

  @override
  State<RoomSky> createState() => _RoomSkyState();
}

class _RoomSkyState extends State<RoomSky> with SingleTickerProviderStateMixin {
  late final _cycle = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 24),
  );

  bool get _showCloud =>
      widget.weather == RoomWeather.cloudy ||
      widget.weather == RoomWeather.partlyCloudy;
  bool get _showOrb =>
      widget.weather == null || widget.weather == RoomWeather.clear;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(RoomSky oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.weather != widget.weather ||
        oldWidget.isNight != widget.isNight) {
      _syncAnimation();
    }
  }

  void _syncAnimation() {
    final animate =
        _showCloud || (!widget.isNight && widget.weather == RoomWeather.clear);
    if (!animate || MediaQuery.disableAnimationsOf(context)) {
      _cycle.stop();
      _cycle.value = 0;
    } else if (!_cycle.isAnimating) {
      _cycle.repeat();
    }
  }

  @override
  void dispose() {
    _cycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final weather = widget.weather;
    return IgnorePointer(
      child: ExcludeSemantics(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final height = constraints.maxHeight;
            final clearance = math.max(height * .09, height / 2 - width * .40);
            final y = math.min(
              math.min(height * .16, width * .25),
              clearance / 2,
            );
            final orb = math.min(width * .24, y * 1.55);
            final cloud = math.min(width * .31, y * 2.8);
            return AnimatedBuilder(
              animation: _cycle,
              builder: (context, _) {
                final phase = _cycle.value * 2 * math.pi;
                return Stack(
                  children: [
                    if (_showOrb)
                      Positioned(
                        top:
                            y -
                            orb / 2 +
                            math.min(3.0, y * .15) * math.sin(phase * 3),
                        left: width * .26 - orb / 2,
                        child: RepaintBoundary(
                          child: Image.asset(
                            widget.isNight
                                ? 'assets/room/raster/weather_moon.png'
                                : 'assets/room/raster/weather_sun.png',
                            key: ValueKey(widget.isNight ? 'moon' : 'sun'),
                            width: orb,
                            height: orb,
                          ),
                        ),
                      ),
                    if (_showCloud)
                      Positioned(
                        top: y - cloud * .29,
                        left:
                            width *
                                (widget.isNight
                                    ? .67 - .16 * math.cos(phase)
                                    : .50 - .24 * math.cos(phase)) -
                            cloud / 2,
                        child: RepaintBoundary(
                          child: Image.asset(
                            weather == RoomWeather.cloudy
                                ? 'assets/room/raster/weather_cloud_dark.png'
                                : 'assets/room/raster/weather_cloud_light.png',
                            key: const ValueKey('cloud'),
                            width: cloud,
                            height: cloud * .58,
                          ),
                        ),
                      ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}
