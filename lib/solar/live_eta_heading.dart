import 'dart:math' as math;

enum HeadingSource { gps, polyline }

class GpsFixSample {
  final double lat;
  final double lng;
  final double speedMps;
  final double headingDeg;
  final DateTime timestamp;

  const GpsFixSample({
    required this.lat,
    required this.lng,
    required this.speedMps,
    required this.headingDeg,
    required this.timestamp,
  });
}

// Smooths GPS heading with a circular moving average over the last 5 fixes
// whenever speed > 3 m/s, falling back to polyline bearing otherwise.
class CircularHeadingSmoother {
  final List<double> _recentHeadings = [];
  final List<double> _recentSpeeds = [];

  void addFix(GpsFixSample fix) {
    if (fix.speedMps > 3.0 && fix.headingDeg >= 0) {
      _recentHeadings.add(fix.headingDeg);
      if (_recentHeadings.length > 5) {
        _recentHeadings.removeAt(0);
      }
    }
    if (fix.speedMps >= 0) {
      _recentSpeeds.add(fix.speedMps);
      if (_recentSpeeds.length > 5) {
        _recentSpeeds.removeAt(0);
      }
    }
  }

  double get averageSpeedMps {
    if (_recentSpeeds.isEmpty) return 0.0;
    return _recentSpeeds.reduce((a, b) => a + b) / _recentSpeeds.length;
  }

  ({int headingDeg, HeadingSource source}) resolveHeading(
    int polylineHeadingDeg,
    GpsFixSample? latestFix,
  ) {
    if (latestFix != null &&
        latestFix.speedMps > 3.0 &&
        _recentHeadings.isNotEmpty) {
      double sumSin = 0;
      double sumCos = 0;
      for (final h in _recentHeadings) {
        final rad = h * math.pi / 180.0;
        sumSin += math.sin(rad);
        sumCos += math.cos(rad);
      }
      final avgDeg = (math.atan2(sumSin, sumCos) * 180.0 / math.pi + 360.0) % 360.0;
      return (headingDeg: avgDeg.round() % 360, source: HeadingSource.gps);
    }
    return (headingDeg: polylineHeadingDeg, source: HeadingSource.polyline);
  }
}

// Estimates live ETA at a segment midpoint from the current GPS fix and average speed,
// falling back to scheduled segment midpoint time when live speed is unavailable.
DateTime estimateSegmentMidpointEta({
  required double midLat,
  required double midLng,
  required DateTime scheduledStart,
  required DateTime scheduledEnd,
  GpsFixSample? latestFix,
  double averageSpeedMps = 0.0,
}) {
  final scheduledMid = DateTime.fromMillisecondsSinceEpoch(
    ((scheduledStart.millisecondsSinceEpoch + scheduledEnd.millisecondsSinceEpoch) /
            2)
        .round(),
  );
  if (latestFix == null || averageSpeedMps <= 1.0) {
    return scheduledMid;
  }
  final distMeters = _haversineMeters(
    latestFix.lat,
    latestFix.lng,
    midLat,
    midLng,
  );
  final etaSeconds = (distMeters / averageSpeedMps).round().clamp(0, 86400);
  return latestFix.timestamp.add(Duration(seconds: etaSeconds));
}

double _haversineMeters(double lat1, double lng1, double lat2, double lng2) {
  const r = 6371000.0;
  final dLat = (lat2 - lat1) * math.pi / 180.0;
  final dLng = (lng2 - lng1) * math.pi / 180.0;
  final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(lat1 * math.pi / 180.0) *
          math.cos(lat2 * math.pi / 180.0) *
          math.sin(dLng / 2) *
          math.sin(dLng / 2);
  return 2 * r * math.atan2(math.sqrt(a), math.sqrt(1 - a));
}
