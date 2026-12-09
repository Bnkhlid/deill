import 'dart:convert';
import 'package:dill_app/models/app_models.dart';
import 'package:dill_app/services/weather_service.dart';
import 'package:dill_app/solar/live_eta_heading.dart';
import 'package:dill_app/solar/shade_calibration.dart';
import 'package:dill_app/solar/sun_calculator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

RouteSegment _sampleSeg() => const RouteSegment(
      id: 'seg-test-1',
      index: 0,
      startNameEn: 'Cairo',
      startNameAr: 'القاهرة',
      endNameEn: 'Giza',
      endNameAr: 'الجيزة',
      startLat: 30.0444,
      startLng: 31.2357,
      endLat: 30.0131,
      endLng: 31.2089,
      midLat: 30.03,
      midLng: 31.22,
      headingDeg: 0, // Moving North -> morning East sun (azimuth ~95°) is on RIGHT
      startTimeIso: '2026-06-15T08:00:00',
      endTimeIso: '2026-06-15T08:30:00',
      durationMinutes: 30,
      distanceKm: 12,
      isApproximate: false,
    );

void main() {
  test('CircularHeadingSmoother uses GPS when speed > 3 m/s and falls back otherwise', () {
    final smoother = CircularHeadingSmoother();
    final slowFix = GpsFixSample(
      lat: 30.0,
      lng: 31.2,
      speedMps: 2.0,
      headingDeg: 180,
      timestamp: DateTime(2026, 6, 15, 8, 0),
    );
    smoother.addFix(slowFix);
    final resSlow = smoother.resolveHeading(45, slowFix);
    expect(resSlow.source, HeadingSource.polyline);
    expect(resSlow.headingDeg, 45);

    // Add 5 fast fixes near 350°..10° (circular average should be ~0°/360°, not 180°)
    for (final h in [355.0, 358.0, 2.0, 4.0, 1.0]) {
      final fastFix = GpsFixSample(
        lat: 30.0,
        lng: 31.2,
        speedMps: 10.0,
        headingDeg: h,
        timestamp: DateTime(2026, 6, 15, 8, 5),
      );
      smoother.addFix(fastFix);
    }
    final resFast = smoother.resolveHeading(
      45,
      GpsFixSample(
        lat: 30.0,
        lng: 31.2,
        speedMps: 10.0,
        headingDeg: 1.0,
        timestamp: DateTime(2026, 6, 15, 8, 5),
      ),
    );
    expect(resFast.source, HeadingSource.gps);
    expect(resFast.headingDeg == 0 || resFast.headingDeg == 360, isTrue);
  });

  test('Closed sun-side curtain shades window seats and weather downgrades direct sun', () {
    final seg = _sampleSeg();
    final openAnalysis = analyzeSegmentSunlight(seg, VehicleType.coach);
    final rightWindowOpen =
        openAnalysis.seats.firstWhere((s) => s.id == '1D');
    expect(rightWindowOpen.exposure, SeatExposure.direct);

    // Closing right curtain shades 1D
    final curtainAnalysis = analyzeSegmentSunlight(
      seg,
      VehicleType.coach,
      rightCurtainClosed: true,
    );
    final rightWindowClosed =
        curtainAnalysis.seats.firstWhere((s) => s.id == '1D');
    expect(rightWindowClosed.exposure, SeatExposure.shade);

    // Weather downgrade turns direct sun into partial
    final cloudyAnalysis = analyzeSegmentSunlight(
      seg,
      VehicleType.coach,
      downgradeDirectSun: true,
    );
    final rightWindowCloudy =
        cloudyAnalysis.seats.firstWhere((s) => s.id == '1D');
    expect(rightWindowCloudy.exposure, SeatExposure.partial);
  });

  test('WeatherService parses shortwave_radiation and triggers shouldDowngradeDirectSun', () {
    final raw = jsonEncode({
      'hourly': {
        'time': ['2026-06-15T08:00'],
        'temperature_2m': [28.0],
        'precipitation_probability': [5],
        'cloud_cover': [40],
        'weather_code': [2],
        'uv_index': [4.0],
        'wind_speed_10m': [10.0],
        'shortwave_radiation': [150.0],
      }
    });
    final w = WeatherService.parseOpenMeteoResponse(
        raw, DateTime(2026, 6, 15, 8, 0));
    expect(w, isNotNull);
    expect(w!.shortwaveRadiationWm2, 150.0);
    expect(w.shouldDowngradeDirectSun, isTrue);
  });

  test('Solar calculation is cached per segment + 5-min ETA bucket', () {
    final seg = _sampleSeg();
    final a = analyzeSegmentSunlight(
      seg,
      VehicleType.coach,
      etaOverride: DateTime(2026, 6, 15, 8, 11),
    );
    final b = analyzeSegmentSunlight(
      seg,
      VehicleType.coach,
      etaOverride: DateTime(2026, 6, 15, 8, 14),
    );
    expect(identical(a, b), isTrue);
  });

  test('LocalShadeCalibrationService stores feedback and updates rolling coefficients', () async {
    SharedPreferences.setMockInitialValues({});
    final cal = LocalShadeCalibrationService.instance;
    await cal.init();
    await cal.recordRating(
      accurate: false,
      altitudeDeg: 30,
      relativeAngleDeg: 90,
    );
    expect(cal.lowSunThresholdDeg, greaterThan(26.0));
    expect(cal.sideExposureFactor, greaterThan(1.0));
  });
}
