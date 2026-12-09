import 'dart:convert';
import 'package:dill_app/services/weather_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('WeatherService parses Open-Meteo hourly forecast and detects rain', () {
    final sample = jsonEncode({
      'hourly': {
        'time': ['2026-12-08T08:00', '2026-12-08T10:00'],
        'temperature_2m': [21.4, 24.8],
        'precipitation_probability': [10, 65],
        'cloud_cover': [15, 85],
        'weather_code': [0, 61],
        'uv_index': [3.2, 1.5],
        'wind_speed_10m': [12.0, 18.0],
      },
    });

    final morning = WeatherService.parseOpenMeteoResponse(
      sample,
      DateTime(2026, 12, 8, 8, 15),
    );
    expect(morning, isNotNull);
    expect(morning!.temperatureC, closeTo(21.4, 0.01));
    expect(morning.isRainy, isFalse);

    final rainy = WeatherService.parseOpenMeteoResponse(
      sample,
      DateTime(2026, 12, 8, 10, 0),
    );
    expect(rainy, isNotNull);
    expect(rainy!.rainProbability, 65);
    expect(rainy.isRainy, isTrue);
    expect(rainy.label(true), 'ممطر');
    expect(rainy.comfortTip(true), contains('مطر'));
  });
}
