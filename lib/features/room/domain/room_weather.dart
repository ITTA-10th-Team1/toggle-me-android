enum RoomWeather {
  rain,
  snow,
  clear,
  partlyCloudy,
  cloudy;

  static RoomWeather? fromResponse(Object? response) => switch (response) {
    {'condition': 'RAIN'} => rain,
    {'condition': 'SNOW'} => snow,
    {'condition': 'CLEAR', 'sky': 'CLEAR'} => clear,
    {'condition': 'CLEAR', 'sky': 'PARTLY_CLOUDY'} => partlyCloudy,
    {'condition': 'CLEAR', 'sky': 'CLOUDY'} => cloudy,
    _ => null,
  };

  String? get precipitation => switch (this) {
    rain || snow => name,
    _ => null,
  };

  bool get hasSky => precipitation == null;
}
