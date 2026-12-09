import 'package:flutter_test/flutter_test.dart';
import 'package:dill_app/models/app_models.dart';
import 'package:dill_app/routing/route_service.dart';

void main() {
  test('splits a long route into at most five contiguous timed segments', () {
    const from = Place(id: 'a', nameEn: 'A', nameAr: 'أ', lat: 30, lng: 31);
    const to = Place(id: 'b', nameEn: 'B', nameAr: 'ب', lat: 30, lng: 33);
    final points =
        List.generate(81, (i) => LatLngPoint(lat: 30, lng: 31 + i * 0.025));
    final segments =
        splitPolylineIntoSegments(points, from, to, DateTime(2026), 180, false);
    expect(segments, isNotEmpty);
    expect(segments.length, lessThanOrEqualTo(5));
    expect(segments.first.startLat, points.first.lat);
    expect(segments.first.startLng, points.first.lng);
    expect(segments.last.endLat, points.last.lat);
    expect(segments.last.endLng, points.last.lng);
    for (var i = 1; i < segments.length; i++) {
      expect(segments[i].startTimeIso, segments[i - 1].endTimeIso);
      expect(segments[i].index, i);
    }
  });

  test('returns no route segments for fewer than two points', () {
    const p = LatLngPoint(lat: 30, lng: 31);
    const place = Place(id: 'a', nameEn: 'A', nameAr: 'أ', lat: 30, lng: 31);
    expect(
        splitPolylineIntoSegments([p], place, place, DateTime(2026), 10, false),
        isEmpty);
  });
}
