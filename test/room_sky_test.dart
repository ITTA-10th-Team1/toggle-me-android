import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:toggle_me/features/room/presentation/room_background.dart';
import 'package:toggle_me/features/room/domain/room_weather.dart';
import 'package:toggle_me/features/room/presentation/room_sky.dart';

void main() {
  final sun = find.byKey(const ValueKey('sun'));
  final moon = find.byKey(const ValueKey('moon'));
  final cloud = find.byKey(const ValueKey('cloud'));

  String artAsset(WidgetTester tester, Finder finder) =>
      (tester.widget<Image>(finder).image as AssetImage).assetName;

  Widget sky(
    RoomWeather? weather,
    DateTime Function() now, {
    bool reduce = true,
  }) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: MediaQuery(
        data: MediaQueryData(disableAnimations: reduce),
        child: Center(
          child: SizedBox(
            width: 360,
            height: 530,
            child: RoomDaylight(
              now: now,
              builder: (_, isNight) => RoomBackground(
                isNight: isNight,
                child: RoomSky(weather: weather, isNight: isNight),
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('clear sky switches at 06:00 and 18:00 KST while open', (
    tester,
  ) async {
    // Start one minute before 06:00 KST.
    var clock = DateTime.utc(2026, 12, 15, 20, 59);
    await tester.pumpWidget(sky(RoomWeather.clear, () => clock));

    void expectTheme(bool isNight) {
      expect(moon, isNight ? findsOneWidget : findsNothing);
      expect(sun, isNight ? findsNothing : findsOneWidget);
      expect(
        artAsset(tester, isNight ? moon : sun),
        isNight
            ? 'assets/room/raster/weather_moon.png'
            : 'assets/room/raster/weather_sun.png',
      );
      final loader = tester
          .widget<SvgPicture>(find.byType(SvgPicture))
          .bytesLoader;
      expect(
        (loader as SvgAssetLoader).assetName,
        isNight
            ? 'assets/room/icons/yard_night.svg'
            : 'assets/room/icons/yard.svg',
      );
    }

    expectTheme(true);
    for (final (elapsed, isNight) in [
      (const Duration(minutes: 1), false), // 06:00
      (const Duration(hours: 11, minutes: 59), false), // 17:59
      (const Duration(minutes: 1), true), // 18:00
      (const Duration(hours: 5, minutes: 59), true), // 23:59
      (const Duration(minutes: 1), true), // 00:00
      (const Duration(hours: 5, minutes: 59), true), // 05:59 next day
      (const Duration(minutes: 1), false), // 06:00 next day
    ]) {
      clock = clock.add(elapsed);
      await tester.pump(elapsed);
      expectTheme(isNight);
    }
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'resume adds the moon and night yard without a weather response',
    (tester) async {
      var clock = DateTime.utc(2026, 12, 16, 8);
      DateTime now() => clock;
      await tester.pumpWidget(sky(null, now));
      String? yard() =>
          (tester.widget<SvgPicture>(find.byType(SvgPicture)).bytesLoader
                  as SvgAssetLoader)
              .assetName;
      expect(yard(), 'assets/room/icons/yard.svg');
      expect(moon, findsNothing);
      expect(sun, findsOneWidget);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      clock = clock.add(const Duration(hours: 2));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(moon, findsOneWidget);
      expect(yard(), 'assets/room/icons/yard_night.svg');
      for (final hour in [10, 8]) {
        clock = DateTime.utc(2026, 12, 16, hour);
        for (final (weather, hasCloud) in [
          (RoomWeather.cloudy, true),
          (RoomWeather.partlyCloudy, true),
          (RoomWeather.rain, false),
          (RoomWeather.snow, false),
        ]) {
          await tester.pumpWidget(sky(weather, () => clock));
          expect(cloud, hasCloud ? findsOneWidget : findsNothing);
          if (hasCloud) {
            expect(
              artAsset(tester, cloud),
              weather == RoomWeather.cloudy
                  ? 'assets/room/raster/weather_cloud_dark.png'
                  : 'assets/room/raster/weather_cloud_light.png',
            );
          }
          expect(moon, findsNothing);
          expect(sun, findsNothing);
          expect(
            yard(),
            hour == 10
                ? 'assets/room/icons/yard_night.svg'
                : 'assets/room/icons/yard.svg',
          );
        }
      }
    },
  );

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
