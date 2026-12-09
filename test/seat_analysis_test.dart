import 'package:flutter_test/flutter_test.dart';
import 'package:dill_app/models/app_models.dart';
import 'package:dill_app/routing/places_catalog.dart';
import 'package:dill_app/routing/route_service.dart';
import 'package:dill_app/solar/sun_calculator.dart';

void main() {
  test('seat analysis excludes the driver from passenger counts', () {
    final route = buildStraightLineFallback(
        offlinePlaces[0], offlinePlaces[1], DateTime(2026, 6, 21, 12), 'test');
    final result =
        analyzeSegmentSunlight(route.segments.first, VehicleType.microbus);
    expect(result.seats.where((seat) => seat.isDriver).single.exposure,
        SeatExposure.unavailable);
    expect(result.directCount + result.partialCount + result.shadeCount, 14);
  });

  test('tint reduces direct exposure and sunroof can expose car seats', () {
    final segment = RouteSegment(
      id: 'test-segment',
      index: 0,
      startNameEn: 'Start',
      startNameAr: 'بداية',
      endNameEn: 'End',
      endNameAr: 'نهاية',
      startTimeIso: DateTime.utc(2026, 6, 21, 10).toIso8601String(),
      endTimeIso: DateTime.utc(2026, 6, 21, 12).toIso8601String(),
      startLat: 30,
      startLng: 31,
      endLat: 30.2,
      endLng: 31,
      midLat: 30.1,
      midLng: 31,
      headingDeg: 0,
      distanceKm: 22,
      durationMinutes: 120,
      isApproximate: false,
    );
    final normal = analyzeSegmentSunlight(segment, VehicleType.car);
    final tinted =
        analyzeSegmentSunlight(segment, VehicleType.car, tinted: true);
    final roofOpen =
        analyzeSegmentSunlight(segment, VehicleType.car, sunroofOpen: true);
    expect(tinted.directCount, lessThanOrEqualTo(normal.directCount));
    expect(roofOpen.directCount + roofOpen.partialCount,
        greaterThanOrEqualTo(normal.directCount + normal.partialCount));
  });
}
