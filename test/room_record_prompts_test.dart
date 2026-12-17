import 'package:flutter_test/flutter_test.dart';
import 'package:toggle_me/features/room/domain/room_record_prompts.dart';
import 'package:toggle_me/features/room/domain/room_weather.dart';

void main() {
  List<String> prompts(int hour, [RoomWeather? weather]) =>
      roomRecordPrompts(DateTime(2026, 12, 17, hour), weather);

  test('every time slot combines 24 basic and 6 time-specific prompts', () {
    const timeStarts = [5, 11, 17, 22];
    final basic = prompts(5).take(24).toList();
    for (final hour in timeStarts) {
      expect(prompts(hour), hasLength(30));
      expect(prompts(hour), containsAll(basic));
      expect(prompts(hour + 1), prompts(hour));
      expect(prompts(hour - 1), isNot(prompts(hour)));
    }
    expect(prompts(0), prompts(22));
  });

  test('only matching weather adds prompts and clear morning needs both', () {
    const clearMorning = '햇살 좋은 아침, 어떤 책을 읽고 계세요?';
    expect(prompts(5, RoomWeather.clear), hasLength(37));
    expect(prompts(5, RoomWeather.clear), containsAll(prompts(5)));
    expect(prompts(5, RoomWeather.clear), contains(clearMorning));
    expect(prompts(11, RoomWeather.clear), isNot(contains(clearMorning)));
    expect(prompts(5, RoomWeather.rain), hasLength(36));
    expect(prompts(5, RoomWeather.rain), isNot(contains(clearMorning)));
    expect(prompts(5, RoomWeather.snow), hasLength(36));
    expect(prompts(5, RoomWeather.snow), isNot(contains(clearMorning)));
    expect(prompts(5, RoomWeather.cloudy), prompts(5));
    expect(prompts(5, RoomWeather.partlyCloudy), prompts(5));
  });
}
