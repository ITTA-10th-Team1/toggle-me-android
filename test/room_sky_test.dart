import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toggle_me/features/room/domain/room_weather.dart';
import 'package:toggle_me/features/room/presentation/room_sky.dart';

void main() {
  final sun = find.byKey(const ValueKey('sun'));
  final moon = find.byKey(const ValueKey('moon'));
  final cloud = find.byKey(const ValueKey('cloud'));

  Widget sky(
    RoomWeather weather,
    DateTime Function() now, {
    bool reduce = true,
  }) {
    return MediaQuery(
      data: MediaQueryData(disableAnimations: reduce),
      child: Center(
        child: SizedBox(
          width: 360,
          height: 530,
          child: RoomSky(weather: weather, now: now),
        ),
      ),
    );
  }

  testWidgets('clear sky switches at 06:00 and 18:00 KST while open', (
    tester,
  ) async {
    var clock = DateTime.utc(2026, 12, 15, 20, 59, 59);
    await tester.pumpWidget(sky(RoomWeather.clear, () => clock));
    expect(moon, findsOneWidget);
    for (final (elapsed, expected) in [
      (const Duration(seconds: 1), sun),
      (const Duration(hours: 12), moon),
      (const Duration(hours: 12), sun),
    ]) {
      clock = clock.add(elapsed);
      await tester.pump(elapsed);
      expect(expected, findsOneWidget);
    }
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('resume checks Korean time and clouds replace the moon', (
    tester,
  ) async {
    var clock = DateTime.utc(2026, 12, 16, 8);
    DateTime now() => clock;
    await tester.pumpWidget(sky(RoomWeather.clear, now));
    expect(sun, findsOneWidget);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    clock = clock.add(const Duration(hours: 2));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(moon, findsOneWidget);
    for (final weather in [RoomWeather.cloudy, RoomWeather.partlyCloudy]) {
      await tester.pumpWidget(sky(weather, now));
      expect(cloud, findsOneWidget);
      expect(moon, findsNothing);
      expect(sun, findsNothing);
    }
  });

  testWidgets('cloud drifts both ways and respects reduced motion', (
    tester,
  ) async {
    await tester.pumpWidget(
      sky(RoomWeather.cloudy, DateTime.now, reduce: false),
    );
    final left = tester.getCenter(cloud);
    await tester.pump(const Duration(seconds: 12));
    final right = tester.getCenter(cloud);
    expect(right.dx, greaterThan(left.dx));
    expect(right.dy, left.dy);
    await tester.pump(const Duration(seconds: 6));
    expect(tester.getCenter(cloud).dx, lessThan(right.dx));
    await tester.pumpWidget(sky(RoomWeather.cloudy, DateTime.now));
    final still = tester.getCenter(cloud);
    await tester.pump(const Duration(seconds: 6));
    expect(tester.getCenter(cloud), still);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });
}
