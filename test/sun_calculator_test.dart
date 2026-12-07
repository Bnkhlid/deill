import 'package:flutter_test/flutter_test.dart';
import 'package:dill_app/models/app_models.dart';
import 'package:dill_app/routing/places_catalog.dart';
import 'package:dill_app/routing/route_service.dart';
import 'package:dill_app/solar/sun_calculator.dart';

void main() {
  test('Solar calculator computes morning East sun and 14-passenger LHD microbus seats', () {
    final specs = getVehicleSeatSpecs(VehicleType.microbus);
    expect(specs.length, 15); // DRV + 14 passenger seats
    expect(specs.firstWhere((s) => s.id == 'DRV').side, 'left');

    final morning = DateTime.utc(2026, 6, 21, 6, 30); // ~09:30 EEST
    final pos = getSolarPositionCompass(morning, 30.0444, 31.2357);
    expect(pos.azimuthDeg, greaterThan(60));
    expect(pos.azimuthDeg, lessThan(120));
    expect(pos.altitudeDeg, greaterThan(30));

    final route = buildStraightLineFallback(
      offlinePlaces[0],
      offlinePlaces[1],
      DateTime(2026, 12, 6, 8, 30),
      'offline',
    );
    final analysis = analyzeSegmentSunlight(route.segments.first, VehicleType.microbus);
    expect(analysis.seats.length, 15);
    expect(analysis.directCount + analysis.partialCount + analysis.shadeCount, 14);

    final dayCurve = buildDaySolarCurve(DateTime(2026, 12, 6), 30.0444, 31.2357, 325);
    expect(dayCurve.points.length, 49);
    expect(dayCurve.maxAltitudeDeg, greaterThan(30));
  });
}
