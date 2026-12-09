import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class TripWeather {
  final double temperatureC;
  final int rainProbability;
  final int cloudCover;
  final int weatherCode;
  final double uvIndex;
  final double windKmh;
  // Added shortwave radiation (W/m2) from Open-Meteo to detect overcast glare reduction accurately.
  final double shortwaveRadiationWm2;

  const TripWeather({
    required this.temperatureC,
    required this.rainProbability,
    required this.cloudCover,
    required this.weatherCode,
    required this.uvIndex,
    required this.windKmh,
    this.shortwaveRadiationWm2 = 600.0,
  });

  bool get isRainy =>
      rainProbability >= 40 ||
      (weatherCode >= 51 && weatherCode <= 67) ||
      (weatherCode >= 80 && weatherCode <= 99);

  bool get isOvercast => cloudCover >= 70;

  // Downgrade direct sun one level when heavy clouds, rain, or weak solar radiation occur.
  bool get shouldDowngradeDirectSun =>
      cloudCover >= 80 || isRainy || shortwaveRadiationWm2 < 200.0;

  String label(bool isAr) {
    if (weatherCode >= 95) return isAr ? 'عواصف رعدية' : 'Thunderstorm';
    if ((weatherCode >= 51 && weatherCode <= 67) ||
        (weatherCode >= 80 && weatherCode <= 82)) {
      return isAr ? 'ممطر' : 'Rainy';
    }
    if (weatherCode == 45 || weatherCode == 48) {
      return isAr ? 'ضباب / شبورة' : 'Foggy';
    }
    if (cloudCover >= 75 || weatherCode == 3) {
      return isAr ? 'غائم' : 'Overcast';
    }
    if (cloudCover >= 30 || weatherCode == 2) {
      return isAr ? 'غائم جزئياً' : 'Partly Cloudy';
    }
    return isAr ? 'صافٍ ومشمس' : 'Clear & Sunny';
  }

  IconData get icon {
    if (weatherCode >= 95) return Icons.thunderstorm_outlined;
    if (isRainy) return Icons.umbrella_outlined;
    if (cloudCover >= 75 || weatherCode == 3) return Icons.cloud_outlined;
    if (cloudCover >= 30 || weatherCode == 2) return Icons.wb_cloudy_outlined;
    return Icons.wb_sunny_outlined;
  }

  String comfortTip(bool isAr) {
    if (isRainy) {
      return isAr
          ? 'احتمال مطر $rainProbability% — أغلق فتحة السقف واختر مقعداً داخلياً بعيداً عن النافذة.'
          : '$rainProbability% rain chance — keep sunroof closed and pick an inner seat.';
    }
    if (shouldDowngradeDirectSun) {
      return isAr
          ? 'السماء غائمة ($cloudCover%) أو الإشعاع منخفض — تم تخفيف وهج الشمس على المقاعد.'
          : 'Cloudy ($cloudCover%) or low radiation — direct sun glare is downgraded.';
    }
    if (temperatureC >= 33 || uvIndex >= 7) {
      return isAr
          ? 'حرارة وأشعة فوق بنفسجية عالية (${temperatureC.round()}° · UV ${uvIndex.round()}) — التزم بالجهة المظللة.'
          : 'High heat & UV (${temperatureC.round()}° · UV ${uvIndex.round()}) — stay on the shaded side.';
    }
    return isAr
        ? 'الطقس مستقر (${temperatureC.round()}°) — اختر المقعد المظلل لرحلة مريحة.'
        : 'Pleasant weather (${temperatureC.round()}°) — pick the shaded seat for comfort.';
  }
}

class WeatherService {
  // Cache Open-Meteo response once per trip coordinates/hour so we do not re-fetch on rebuilds.
  static final Map<String, TripWeather> _tripCache = {};

  static Future<TripWeather?> fetchForTrip({
    required double lat,
    required double lng,
    required DateTime departureTime,
  }) async {
    final key =
        '${lat.toStringAsFixed(2)},${lng.toStringAsFixed(2)}:${departureTime.year}-${departureTime.month}-${departureTime.day}-${departureTime.hour}';
    if (_tripCache.containsKey(key)) {
      return _tripCache[key];
    }
    try {
      final url = Uri.parse(
        'https://api.open-meteo.com/v1/forecast'
        '?latitude=${lat.toStringAsFixed(4)}'
        '&longitude=${lng.toStringAsFixed(4)}'
        '&hourly=temperature_2m,precipitation_probability,cloud_cover,weather_code,uv_index,wind_speed_10m,shortwave_radiation'
        '&forecast_days=7'
        '&timezone=auto',
      );
      final res = await http.get(url).timeout(const Duration(seconds: 6));
      if (res.statusCode != 200) return null;
      final parsed = parseOpenMeteoResponse(res.body, departureTime);
      if (parsed != null) {
        _tripCache[key] = parsed;
      }
      return parsed;
    } catch (_) {
      return null;
    }
  }

  static TripWeather? parseOpenMeteoResponse(
    String rawJson,
    DateTime targetTime,
  ) {
    try {
      final data = jsonDecode(rawJson) as Map<String, dynamic>;
      final hourly = data['hourly'] as Map<String, dynamic>?;
      if (hourly == null) return null;

      final times = (hourly['time'] as List?)?.cast<String>() ?? const [];
      if (times.isEmpty) return null;

      int bestIdx = 0;
      int bestDiff = 1 << 30;
      for (var i = 0; i < times.length; i++) {
        final parsed = DateTime.tryParse(times[i]);
        if (parsed == null) continue;
        final diff = parsed.difference(targetTime).inMinutes.abs();
        if (diff < bestDiff) {
          bestDiff = diff;
          bestIdx = i;
        }
      }

      num numAt(String key, num fallback) {
        final list = hourly[key] as List?;
        if (list == null || bestIdx >= list.length || list[bestIdx] == null) {
          return fallback;
        }
        return list[bestIdx] as num;
      }

      return TripWeather(
        temperatureC: numAt('temperature_2m', 25).toDouble(),
        rainProbability: numAt('precipitation_probability', 0).round(),
        cloudCover: numAt('cloud_cover', 0).round(),
        weatherCode: numAt('weather_code', 0).round(),
        uvIndex: numAt('uv_index', 3).toDouble(),
        windKmh: numAt('wind_speed_10m', 10).toDouble(),
        shortwaveRadiationWm2: numAt('shortwave_radiation', 600).toDouble(),
      );
    } catch (_) {
      return null;
    }
  }
}
