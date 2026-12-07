import 'dart:convert';
import 'dart:math' as math;
import 'package:http/http.dart' as http;
import '../models/app_models.dart';
import 'places_catalog.dart';

const double _degToRad = math.pi / 180.0;
const double _radToDeg = 180.0 / math.pi;

double haversineKm(double lat1, double lng1, double lat2, double lng2) {
  const r = 6371.0;
  final dLat = (lat2 - lat1) * _degToRad;
  final dLng = (lng2 - lng1) * _degToRad;
  final a = math.pow(math.sin(dLat / 2.0), 2) +
      math.cos(lat1 * _degToRad) * math.cos(lat2 * _degToRad) * math.pow(math.sin(dLng / 2.0), 2);
  return 2.0 * r * math.atan2(math.sqrt(a), math.sqrt(1.0 - a));
}

double calculateBearingDeg(double lat1, double lng1, double lat2, double lng2) {
  final phi1 = lat1 * _degToRad;
  final phi2 = lat2 * _degToRad;
  final dLambda = (lng2 - lng1) * _degToRad;
  final y = math.sin(dLambda) * math.cos(phi2);
  final x = math.cos(phi1) * math.sin(phi2) - math.sin(phi1) * math.cos(phi2) * math.cos(dLambda);
  return ((math.atan2(y, x) * _radToDeg) + 360.0) % 360.0;
}

double _angleDiffDeg(double a, double b) {
  final d = (a - b).abs() % 360.0;
  return d > 180.0 ? 360.0 - d : d;
}

class _RawChunk {
  final int startIdx;
  final int endIdx;
  final double distKm;
  final double headingDeg;
  const _RawChunk(this.startIdx, this.endIdx, this.distKm, this.headingDeg);
}

List<RouteSegment> splitPolylineIntoSegments(
  List<LatLngPoint> coords,
  Place from,
  Place to,
  DateTime departureDate,
  int totalDurationMinutes,
  bool isApproximate,
) {
  if (coords.length < 2) return [];

  double totalDist = 0;
  for (int i = 1; i < coords.length; i++) {
    totalDist += haversineKm(coords[i - 1].lat, coords[i - 1].lng, coords[i].lat, coords[i].lng);
  }
  final safeTotalDist = math.max(totalDist, 0.2);

  final chunks = <_RawChunk>[];
  int chunkStart = 0;
  double chunkDist = 0;
  double anchorBearing = calculateBearingDeg(coords[0].lat, coords[0].lng, coords[1].lat, coords[1].lng);

  for (int i = 1; i < coords.length; i++) {
    final stepDist = haversineKm(coords[i - 1].lat, coords[i - 1].lng, coords[i].lat, coords[i].lng);
    final prevDist = chunkDist;
    chunkDist += stepDist;

    final currentBearing = calculateBearingDeg(
      coords[i - 1].lat,
      coords[i - 1].lng,
      coords[i].lat,
      coords[i].lng,
    );

    final isLast = i == coords.length - 1;
    final significantTurn = prevDist > 6 && i - 1 > chunkStart && _angleDiffDeg(currentBearing, anchorBearing) > 25;
    final tooLong = chunkDist >= 65;

    if (significantTurn) {
      final preEnd = i - 1;
      final preBearing = calculateBearingDeg(
        coords[chunkStart].lat,
        coords[chunkStart].lng,
        coords[preEnd].lat,
        coords[preEnd].lng,
      );
      chunks.add(_RawChunk(chunkStart, preEnd, prevDist, preBearing));
      chunkStart = preEnd;
      chunkDist = stepDist;
      anchorBearing = currentBearing;
    }

    if (isLast || (!significantTurn && tooLong)) {
      final segBearing = calculateBearingDeg(
        coords[chunkStart].lat,
        coords[chunkStart].lng,
        coords[i].lat,
        coords[i].lng,
      );
      chunks.add(_RawChunk(chunkStart, i, chunkDist, segBearing));
      chunkStart = i;
      chunkDist = 0;
      if (!isLast && i + 1 < coords.length) {
        anchorBearing = calculateBearingDeg(coords[i].lat, coords[i].lng, coords[i + 1].lat, coords[i + 1].lng);
      }
    }
  }

  while (chunks.length > 5) {
    int minIdx = 0;
    for (int i = 1; i < chunks.length; i++) {
      if (chunks[i].distKm < chunks[minIdx].distKm) minIdx = i;
    }
    final target = minIdx == 0 ? 1 : minIdx - 1;
    final mergedStart = math.min(chunks[minIdx].startIdx, chunks[target].startIdx);
    final mergedEnd = math.max(chunks[minIdx].endIdx, chunks[target].endIdx);
    final mergedDist = chunks[minIdx].distKm + chunks[target].distKm;
    final mergedHeading = calculateBearingDeg(
      coords[mergedStart].lat,
      coords[mergedStart].lng,
      coords[mergedEnd].lat,
      coords[mergedEnd].lng,
    );
    final keepIdx = math.min(minIdx, target);
    chunks.removeRange(keepIdx, keepIdx + 2);
    chunks.insert(keepIdx, _RawChunk(mergedStart, mergedEnd, mergedDist, mergedHeading));
  }

  DateTime cursor = departureDate;
  return List.generate(chunks.length, (idx) {
    final ch = chunks[idx];
    final midIdx = (ch.startIdx + ch.endIdx) ~/ 2;
    final durMin = math.max(5, ((ch.distKm / safeTotalDist) * totalDurationMinutes).round());
    final startIso = cursor.toIso8601String();
    cursor = cursor.add(Duration(minutes: durMin));
    final endIso = cursor.toIso8601String();

    final isFirst = idx == 0;
    final isLast = idx == chunks.length - 1;

    return RouteSegment(
      id: 'seg-${idx + 1}',
      index: idx,
      startNameEn: isFirst ? from.nameEn : 'Turn $idx',
      startNameAr: isFirst ? from.nameAr : 'منعطف $idx',
      endNameEn: isLast ? to.nameEn : 'Turn ${idx + 1}',
      endNameAr: isLast ? to.nameAr : 'منعطف ${idx + 1}',
      startLat: coords[ch.startIdx].lat,
      startLng: coords[ch.startIdx].lng,
      endLat: coords[ch.endIdx].lat,
      endLng: coords[ch.endIdx].lng,
      midLat: coords[midIdx].lat,
      midLng: coords[midIdx].lng,
      headingDeg: ch.headingDeg.round(),
      startTimeIso: startIso,
      endTimeIso: endIso,
      durationMinutes: durMin,
      distanceKm: (ch.distKm * 10).round() / 10,
      isApproximate: isApproximate,
    );
  });
}

RouteResult buildStraightLineFallback(
  Place from,
  Place to,
  DateTime departureDate,
  String reason,
) {
  final distKm = math.max(1.0, (haversineKm(from.lat, from.lng, to.lat, to.lng) * 10).round() / 10);
  final estDurationMin = math.max(15, ((distKm / 75.0) * 60.0).round());
  final polyline = [
    LatLngPoint(lat: from.lat, lng: from.lng),
    LatLngPoint(lat: (from.lat + to.lat) / 2.0, lng: (from.lng + to.lng) / 2.0),
    LatLngPoint(lat: to.lat, lng: to.lng),
  ];
  final segments = splitPolylineIntoSegments(polyline, from, to, departureDate, estDurationMin, true);
  return RouteResult(
    segments: segments,
    polyline: polyline,
    totalDistanceKm: distKm,
    totalDurationMinutes: estDurationMin,
    source: 'straight-line-fallback',
    warningReason: reason,
  );
}

Future<RouteResult> fetchTripRoute(Place from, Place to, DateTime departureDate) async {
  try {
    final url = Uri.parse(
      'https://router.project-osrm.org/route/v1/driving/${from.lng},${from.lat};${to.lng},${to.lat}?overview=full&geometries=geojson',
    );
    final res = await http.get(url).timeout(const Duration(seconds: 7));
    if (res.statusCode != 200) {
      return buildStraightLineFallback(from, to, departureDate, 'route-not-found');
    }

    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final routes = data['routes'] as List<dynamic>?;
    if (routes == null || routes.isEmpty) {
      return buildStraightLineFallback(from, to, departureDate, 'route-not-found');
    }

    final route = routes[0] as Map<String, dynamic>;
    final geometry = route['geometry'] as Map<String, dynamic>?;
    final rawCoords = geometry?['coordinates'] as List<dynamic>?;
    if (rawCoords == null || rawCoords.length < 2) {
      return buildStraightLineFallback(from, to, departureDate, 'route-not-found');
    }

    final stride = math.max(1, rawCoords.length ~/ 80);
    final polyline = <LatLngPoint>[];
    for (int i = 0; i < rawCoords.length; i += stride) {
      final pair = rawCoords[i] as List<dynamic>;
      polyline.add(LatLngPoint(lat: (pair[1] as num).toDouble(), lng: (pair[0] as num).toDouble()));
    }
    final lastPair = rawCoords.last as List<dynamic>;
    final lastLat = (lastPair[1] as num).toDouble();
    final lastLng = (lastPair[0] as num).toDouble();
    if (polyline.last.lat != lastLat || polyline.last.lng != lastLng) {
      polyline.add(LatLngPoint(lat: lastLat, lng: lastLng));
    }

    final distMeters = (route['distance'] as num?)?.toDouble() ?? 0;
    final durSeconds = (route['duration'] as num?)?.toDouble() ?? 600;
    final totalDistanceKm = ((distMeters / 1000.0) * 10).round() / 10;
    final totalDurationMinutes = math.max(10, (durSeconds / 60.0).round());
    final segments = splitPolylineIntoSegments(polyline, from, to, departureDate, totalDurationMinutes, false);

    return RouteResult(
      segments: segments,
      polyline: polyline,
      totalDistanceKm: totalDistanceKm,
      totalDurationMinutes: totalDurationMinutes,
      source: 'osrm',
    );
  } catch (_) {
    return buildStraightLineFallback(from, to, departureDate, 'offline');
  }
}

Future<({List<Place> places, bool onlineUsed})> searchPlaces(String query) async {
  final localMatches = filterOfflinePlaces(query);
  final trimmed = query.trim();
  if (trimmed.length < 2) {
    return (places: localMatches, onlineUsed: false);
  }

  try {
    final url = Uri.parse(
      'https://nominatim.openstreetmap.org/search?format=json&limit=6&q=${Uri.encodeComponent(trimmed)}',
    );
    final res = await http.get(url, headers: {
      'Accept-Language': 'en,ar',
      'User-Agent': 'DillApp/1.0',
    }).timeout(const Duration(seconds: 5));

    if (res.statusCode != 200) {
      return (places: localMatches, onlineUsed: false);
    }

    final items = jsonDecode(res.body) as List<dynamic>;
    final merged = List<Place>.from(localMatches);
    for (final raw in items) {
      final item = raw as Map<String, dynamic>;
      final displayName = (item['display_name'] as String?) ?? '';
      final shortName = displayName.split(',').take(2).join(',').trim();
      final lat = double.tryParse('${item['lat']}') ?? 30.0;
      final lng = double.tryParse('${item['lon']}') ?? 31.0;
      final rp = Place(
        id: 'osm-${item['place_id']}',
        nameEn: shortName,
        nameAr: shortName,
        lat: lat,
        lng: lng,
      );
      if (!merged.any((lp) => haversineKm(lp.lat, lp.lng, rp.lat, rp.lng) < 5)) {
        merged.add(rp);
      }
    }
    return (places: merged, onlineUsed: true);
  } catch (_) {
    return (places: localMatches, onlineUsed: false);
  }
}
