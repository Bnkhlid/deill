import 'dart:math' as math;
import '../models/app_models.dart';
import 'shade_calibration.dart';

const double _rad = math.pi / 180.0;
const double _dayMs = 86400000.0;
const double _j1970 = 2440588.0;
const double _j2000 = 2451545.0;
const double _j0 = 0.0009;

DateTime _fromJulian(double j) {
  final ms = ((j + 0.5 - _j1970) * _dayMs).round();
  return DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true).toLocal();
}

double _toDays(DateTime date) =>
    date.toUtc().millisecondsSinceEpoch / _dayMs - 0.5 + _j1970 - _j2000;

double _deltaT(double d) {
  final y = 2000.0 + d / 365.2425;
  if (y < 2005) {
    final t = y - 2000.0;
    return 63.86 +
        t *
            (0.3345 +
                t *
                    (-0.060374 +
                        t *
                            (0.0017275 +
                                t * (0.000651814 + t * 0.00002373599))));
  }
  if (y < 2050) {
    final t = y - 2000.0;
    return 62.92 + t * (0.32217 + t * 0.005589);
  }
  final t = (y - 1820.0) / 100.0;
  return -20.0 + 32.0 * t * t - 0.5628 * (2150.0 - y);
}

double _toDaysTT(double d) => d + _deltaT(d) / 86400.0;

double _siderealTime(double d, double lw) =>
    _rad * (280.46061837 + 360.98564736629 * d) - lw;

double _astroRefraction(double h) {
  final clamped = h < 0 ? 0.0 : h;
  return 0.0002967 / math.tan(clamped + 0.00312536 / (clamped + 0.08901179));
}

class _SunCoords {
  final double ra;
  final double dec;
  const _SunCoords(this.ra, this.dec);
}

_SunCoords _sunCoords(double d) {
  final t = d / 36525.0;
  final l0 = _rad * (280.46646 + t * (36000.76983 + t * 0.0003032));
  final m = _rad * (357.52911 + t * (35999.05029 - t * 0.0001537));
  final sinM = math.sin(m);
  final cosM = math.cos(m);
  final c = _rad *
      ((1.914602 - t * (0.004817 + t * 0.000014)) * sinM +
          (0.019993 - 0.000101 * t) * 2.0 * sinM * cosM +
          0.000289 * sinM * (3.0 - 4.0 * sinM * sinM));
  final om = _rad * (125.04 - 1934.136 * t);
  final l = l0 + c - _rad * (0.00569 + 0.00478 * math.sin(om));
  final e = _rad *
          (23.439291 - t * (0.0130042 + t * (0.00000016 - t * 0.000000504))) +
      _rad * 0.00256 * math.cos(om);

  return _SunCoords(
    math.atan2(math.cos(e) * math.sin(l), math.cos(l)),
    math.asin(math.sin(e) * math.sin(l)),
  );
}

double _wrapPi(double a) =>
    a - 2.0 * math.pi * (a / (2.0 * math.pi)).roundToDouble();

double _solarTransit(double dt, double lw) {
  for (int i = 0; i < 3; i++) {
    final h = _wrapPi(_siderealTime(dt, lw) - _sunCoords(_toDaysTT(dt)).ra);
    dt -= h / (2.0 * math.pi);
  }
  return dt;
}

double? _getSetJ(
  double h0,
  double a,
  double b,
  double sa,
  double sb,
  double dt,
  double lw,
  double phi,
  double decT,
) {
  final s0 = math.sin(h0);
  final rising = sa < sb;
  if (!((sa - s0) * (sb - s0) <= 0)) return null;

  final cosH0 =
      (s0 - math.sin(phi) * math.sin(decT)) / (math.cos(phi) * math.cos(decT));
  final h0Ang =
      cosH0 <= -1.0 ? math.pi : (cosH0 >= 1.0 ? 0.0 : math.acos(cosH0));
  double d = dt + (rising ? -h0Ang : h0Ang) / (2.0 * math.pi);
  double dx = b - a;

  for (int iter = 0; iter < 50; iter++) {
    final c = _sunCoords(_toDaysTT(d));
    final h = _siderealTime(d, lw) - c.ra;
    final k = math.cos(phi) * math.cos(c.dec);
    final f = math.sin(phi) * math.sin(c.dec) + k * math.cos(h) - s0;
    if ((f < 0) == rising) {
      a = d;
    } else {
      b = d;
    }

    final sinH = math.sin(h);
    final step =
        sinH.abs() < 1e-12 ? double.nan : f / (2.0 * math.pi * k * sinH);
    if (!step.isNaN &&
        d + step > a &&
        d + step < b &&
        step.abs() <= dx.abs() / 2.0) {
      dx = step;
      d += step;
      if (step.abs() < 1e-5) return d;
    } else {
      dx = (b - a) / 2.0;
      d = a + dx;
      if (b - a < 1e-8) return d;
    }
  }
  return d;
}

/// Normalize angle to [-180, +180] degrees.
double normalizeAngle180(double deg) {
  double a = ((deg % 360.0) + 360.0) % 360.0;
  if (a > 180.0) a -= 360.0;
  return a;
}

/// North-based clockwise azimuth in degrees (0=N, 90=E, 180=S, 270=W) & apparent altitude in degrees.
({double azimuthDeg, double altitudeDeg}) getSolarPositionCompass(
  DateTime date,
  double lat,
  double lng,
) {
  final lw = _rad * -lng;
  final phi = _rad * lat;
  final d = _toDays(date);

  final c = _sunCoords(_toDaysTT(d));
  final h = _siderealTime(d, lw) - c.ra;
  final altRad = math.asin(math.sin(phi) * math.sin(c.dec) +
      math.cos(phi) * math.cos(c.dec) * math.cos(h));
  final azDeg = (math.atan2(
                  math.sin(h),
                  math.cos(h) * math.sin(phi) -
                      math.tan(c.dec) * math.cos(phi)) /
              _rad +
          540.0) %
      360.0;
  final altDeg = (altRad + _astroRefraction(altRad)) / _rad;
  return (azimuthDeg: azDeg, altitudeDeg: altDeg);
}

({DateTime sunrise, DateTime solarNoon, DateTime sunset, DateTime goldenHour})
    getSunTimes(
  DateTime date,
  double lat,
  double lng,
) {
  final lw = _rad * -lng;
  final phi = _rad * lat;
  final localNoon = DateTime(date.year, date.month, date.day, 12, 0, 0);
  final lon = _j0 + lw / (2.0 * math.pi);
  final dt =
      _solarTransit((_toDays(localNoon) - lon).roundToDouble() + lon, lw);
  final dec = _sunCoords(_toDaysTT(dt)).dec;

  final sNoon = math.cos(phi - dec);
  final sNadir1 = -math.cos(phi + _sunCoords(_toDaysTT(dt - 0.5)).dec);
  final sNadir2 = -math.cos(phi + _sunCoords(_toDaysTT(dt + 0.5)).dec);

  DateTime? solve(double angleDeg, bool isRise) {
    final h0 = angleDeg * _rad;
    final j = isRise
        ? _getSetJ(h0, dt - 0.5, dt, sNadir1, sNoon, dt, lw, phi, dec)
        : _getSetJ(h0, dt, dt + 0.5, sNoon, sNadir2, dt, lw, phi, dec);
    return j != null ? _fromJulian(j + _j2000) : null;
  }

  final fallbackSunrise = DateTime(date.year, date.month, date.day, 6, 0);
  final fallbackSunset = DateTime(date.year, date.month, date.day, 18, 0);
  final fallbackGolden = DateTime(date.year, date.month, date.day, 17, 15);

  return (
    sunrise: solve(-0.833, true) ?? fallbackSunrise,
    solarNoon: _fromJulian(dt + _j2000),
    sunset: solve(-0.833, false) ?? fallbackSunset,
    goldenHour: solve(6.0, false) ?? fallbackGolden,
  );
}

// Seat layout configuration keyed by operator and vehicle type so physical
// row/aisle/window positions are data-driven rather than hardcoded in branches.
class SeatLayoutConfig {
  final int rows;
  final int seatsPerRow;
  final int aislePosition;
  final Set<String> windowSides;
  final List<SeatSpec> Function() buildSeats;

  const SeatLayoutConfig({
    required this.rows,
    required this.seatsPerRow,
    required this.aislePosition,
    required this.windowSides,
    required this.buildSeats,
  });
}

final Map<(String, VehicleType), SeatLayoutConfig> seatLayoutConfigs = {
  ('default', VehicleType.microbus): SeatLayoutConfig(
    rows: 5,
    seatsPerRow: 3,
    aislePosition: 2,
    windowSides: const {'left', 'right'},
    buildSeats: () => const [
      SeatSpec(id: 'DRV', row: 1, side: 'left', isWindow: true, isDriver: true),
      SeatSpec(id: '1B', row: 1, side: 'center', isWindow: false),
      SeatSpec(id: '1C', row: 1, side: 'right', isWindow: true),
      SeatSpec(id: '2A', row: 2, side: 'left', isWindow: true),
      SeatSpec(id: '2B', row: 2, side: 'left', isWindow: false),
      SeatSpec(
          id: '2C', row: 2, side: 'right', isWindow: true, isJumpSeat: true),
      SeatSpec(id: '3A', row: 3, side: 'left', isWindow: true),
      SeatSpec(id: '3B', row: 3, side: 'left', isWindow: false),
      SeatSpec(
          id: '3C', row: 3, side: 'right', isWindow: true, isJumpSeat: true),
      SeatSpec(id: '4A', row: 4, side: 'left', isWindow: true),
      SeatSpec(id: '4B', row: 4, side: 'left', isWindow: false),
      SeatSpec(
          id: '4C', row: 4, side: 'right', isWindow: true, isJumpSeat: true),
      SeatSpec(
          id: '5A', row: 5, side: 'left', isWindow: true, isRearBench: true),
      SeatSpec(
          id: '5B', row: 5, side: 'center', isWindow: false, isRearBench: true),
      SeatSpec(
          id: '5C', row: 5, side: 'right', isWindow: true, isRearBench: true),
    ],
  ),
  ('default', VehicleType.coach): SeatLayoutConfig(
    rows: 4,
    seatsPerRow: 4,
    aislePosition: 2,
    windowSides: const {'left', 'right'},
    buildSeats: () {
      final seats = <SeatSpec>[];
      for (int r = 1; r <= 4; r++) {
        seats.addAll([
          SeatSpec(id: '${r}A', row: r, side: 'left', isWindow: true),
          SeatSpec(id: '${r}B', row: r, side: 'left', isWindow: false),
          SeatSpec(id: '${r}C', row: r, side: 'right', isWindow: false),
          SeatSpec(id: '${r}D', row: r, side: 'right', isWindow: true),
        ]);
      }
      return seats;
    },
  ),
  ('default', VehicleType.car): SeatLayoutConfig(
    rows: 2,
    seatsPerRow: 3,
    aislePosition: 1,
    windowSides: const {'left', 'right'},
    buildSeats: () => const [
      SeatSpec(id: 'DRV', row: 1, side: 'left', isWindow: true, isDriver: true),
      SeatSpec(id: '1B', row: 1, side: 'right', isWindow: true),
      SeatSpec(id: '2A', row: 2, side: 'left', isWindow: true),
      SeatSpec(id: '2B', row: 2, side: 'center', isWindow: false),
      SeatSpec(id: '2C', row: 2, side: 'right', isWindow: true),
    ],
  ),
};

List<SeatSpec> getVehicleSeatSpecs(
  VehicleType vehicle, {
  String operatorId = 'default',
}) {
  final cfg = seatLayoutConfigs[(operatorId, vehicle)] ??
      seatLayoutConfigs[('default', vehicle)]!;
  return cfg.buildSeats();
}

SunSide _determineSunSide(double relativeAngleDeg, double altitudeDeg) {
  if (altitudeDeg <= 0) return SunSide.none;
  final absAngle = relativeAngleDeg.abs();
  if (absAngle <= 20) return SunSide.ahead;
  if (absAngle >= 160) return SunSide.behind;
  return relativeAngleDeg > 0 ? SunSide.right : SunSide.left;
}

({String en, String ar}) _buildSeatExplanation(
  SeatSpec seat,
  SeatExposure exposure,
  SunSide sunSide,
  bool isAfterSunset,
  bool isOverhead,
  bool isApprox,
  bool sunroofOpen,
  bool tinted,
) {
  if (seat.isDriver) {
    return (
      en: 'Driver seat (unavailable for passengers).',
      ar: 'مقعد السائق (غير متاح للركاب).',
    );
  }
  if (isAfterSunset) {
    return (
      en: 'Sun is below the horizon during this segment, so this seat stays shaded.',
      ar: 'الشمس تحت الأفق في هذه المرحلة، لذا يبقى المقعد مظلّلاً.',
    );
  }
  if (isOverhead) {
    if (sunroofOpen) {
      return (
        en: tinted
            ? 'The open sunroof admits overhead sunlight; window tint softens the exposure.'
            : 'The open sunroof admits overhead sunlight onto this seat.',
        ar: tinted
            ? 'تسمح فتحة السقف المفتوحة بدخول شمس الظهيرة، ويخفف تظليل الزجاج التعرض.'
            : 'تسمح فتحة السقف المفتوحة بدخول أشعة الشمس العمودية إلى هذا المقعد.',
      );
    }
    return (
      en: 'The sun is high overhead; the vehicle roof blocks most direct rays.',
      ar: 'الشمس مرتفعة فوق السقف؛ يظلّل سقف المركبة معظم المقاعد.',
    );
  }

  final approxNoteEn =
      isApprox ? ' (Approximate estimate from general heading.)' : '';
  final approxNoteAr =
      isApprox ? ' (تقدير تقريبي بناءً على الاتجاه العام.)' : '';
  final conditionNoteEn =
      '${sunroofOpen ? ' Sunroof exposure is included.' : ''}${tinted ? ' Window tint reduces exposure by one level.' : ''}';
  final conditionNoteAr =
      '${sunroofOpen ? ' تم احتساب التعرض من فتحة السقف.' : ''}${tinted ? ' التظليل يقلل التعرض درجة واحدة.' : ''}';

  if (exposure == SeatExposure.direct) {
    final sideEn = sunSide == SunSide.right ? 'right' : 'left';
    final sideAr = sunSide == SunSide.right ? 'اليمنى' : 'اليسرى';
    return (
      en: 'Direct sunlight enters through the $sideEn windows onto this seat.$conditionNoteEn$approxNoteEn',
      ar: 'تدخل أشعة الشمس المباشرة من النوافذ $sideAr إلى هذا المقعد.$conditionNoteAr$approxNoteAr',
    );
  }

  if (exposure == SeatExposure.partial) {
    return (
      en: 'Partial sunlight reaches this seat indirectly across the cabin or near the windshield/rear.$conditionNoteEn$approxNoteEn',
      ar: 'تصل شمس جزئية غير مباشرة إلى هذا المقعد عبر الممر أو الزجاج الأمامي/الخلفي.$conditionNoteAr$approxNoteAr',
    );
  }

  return (
    en: 'Mostly shaded during this segment away from direct window glare.$conditionNoteEn$approxNoteEn',
    ar: 'مظلّل غالباً خلال هذه المرحلة وبعيداً عن وهج النوافذ المباشر.$conditionNoteAr$approxNoteAr',
  );
}

// Cache solar computation per segment keyed by segment id + ETA rounded to 5 minutes
// so widget rebuilds do not repeat astronomical calculations unnecessarily.
final Map<String, SegmentSunlightAnalysis> _segmentAnalysisCache = {};

SegmentSunlightAnalysis analyzeSegmentSunlight(
  RouteSegment segment,
  VehicleType vehicle, {
  bool sunroofOpen = false,
  bool tinted = false,
  DateTime? etaOverride,
  int? headingOverride,
  bool leftCurtainClosed = false,
  bool rightCurtainClosed = false,
  bool downgradeDirectSun = false,
  String operatorId = 'default',
  ShadeCoefficientsProvider? coefficients,
}) {
  final start = DateTime.parse(segment.startTimeIso);
  final end = DateTime.parse(segment.endTimeIso);
  // Use live ETA midpoint when available instead of a fixed scheduled clock time.
  final midDate = etaOverride ??
      DateTime.fromMillisecondsSinceEpoch(
        ((start.millisecondsSinceEpoch + end.millisecondsSinceEpoch) / 2)
            .round(),
      );
  final effectiveHeading = headingOverride ?? segment.headingDeg;
  final coeff = coefficients ?? LocalShadeCalibrationService.instance;
  final eta5MinBucket = midDate.millisecondsSinceEpoch ~/ 300000;
  final cacheKey =
      '${segment.id}:$eta5MinBucket:${vehicle.name}:$operatorId:$effectiveHeading:'
      '$sunroofOpen:$tinted:$leftCurtainClosed:$rightCurtainClosed:$downgradeDirectSun:'
      '${coeff.lowSunThresholdDeg.toStringAsFixed(1)}:${coeff.sideExposureFactor.toStringAsFixed(2)}';
  final cached = _segmentAnalysisCache[cacheKey];
  if (cached != null) return cached;

  final pos = getSolarPositionCompass(midDate, segment.midLat, segment.midLng);
  final rel = normalizeAngle180(pos.azimuthDeg - effectiveHeading);
  final sunSide = _determineSunSide(rel, pos.altitudeDeg);
  final isAfterSunset = pos.altitudeDeg <= 0;
  final isOverhead = pos.altitudeDeg >= 72;
  final specs = getVehicleSeatSpecs(vehicle, operatorId: operatorId);

  int direct = 0;
  int partial = 0;
  int shade = 0;

  final seats = specs.map((seat) {
    if (seat.isDriver) {
      final exp = _buildSeatExplanation(
        seat,
        SeatExposure.unavailable,
        sunSide,
        isAfterSunset,
        isOverhead,
        segment.isApproximate,
        false,
        false,
      );
      return SeatResult(
        id: seat.id,
        row: seat.row,
        side: seat.side,
        isWindow: seat.isWindow,
        isDriver: seat.isDriver,
        isJumpSeat: seat.isJumpSeat,
        isRearBench: seat.isRearBench,
        exposure: SeatExposure.unavailable,
        explanationEn: exp.en,
        explanationAr: exp.ar,
      );
    }

    SeatExposure exposure = SeatExposure.shade;

    if (isAfterSunset) {
      exposure = SeatExposure.shade;
    } else if (isOverhead) {
      exposure = seat.isWindow ? SeatExposure.partial : SeatExposure.shade;
    } else if (sunSide == SunSide.ahead) {
      exposure = seat.row == 1 ? SeatExposure.partial : SeatExposure.shade;
    } else if (sunSide == SunSide.behind) {
      exposure = seat.isRearBench ||
              (vehicle == VehicleType.car && seat.row == 2) ||
              (vehicle == VehicleType.coach && seat.row == 4)
          ? SeatExposure.partial
          : SeatExposure.shade;
    } else if (sunSide == SunSide.right || sunSide == SunSide.left) {
      // Apply on-device / Remote Config rolling calibration coefficients for low-sun and side exposure.
      final lowSun = pos.altitudeDeg < coeff.lowSunThresholdDeg;
      final highSideFactor = coeff.sideExposureFactor >= 1.1;
      final sunSideStr = sunSide == SunSide.right ? 'right' : 'left';
      final curtainClosedOnSunSide =
          (sunSide == SunSide.left && leftCurtainClosed) ||
              (sunSide == SunSide.right && rightCurtainClosed);

      if (curtainClosedOnSunSide) {
        // When the sun-side curtain is closed, shade those window seats and shift
        // residual exposure to the next seat inward.
        if (seat.side == sunSideStr && seat.isWindow) {
          exposure = SeatExposure.shade;
        } else if (seat.side == sunSideStr && !seat.isWindow) {
          exposure = lowSun ? SeatExposure.partial : SeatExposure.shade;
        } else if (seat.side == 'center' && lowSun) {
          exposure = SeatExposure.partial;
        } else {
          exposure = SeatExposure.shade;
        }
      } else if (seat.side == sunSideStr) {
        exposure = seat.isWindow
            ? SeatExposure.direct
            : ((lowSun || highSideFactor)
                ? SeatExposure.direct
                : SeatExposure.partial);
      } else if (seat.side == 'center') {
        if (seat.row == 1) {
          exposure = (sunSide == SunSide.right && lowSun)
              ? SeatExposure.partial
              : SeatExposure.shade;
        } else {
          exposure = lowSun ? SeatExposure.direct : SeatExposure.partial;
        }
      } else {
        if (vehicle == VehicleType.microbus &&
            seat.isRearBench &&
            seat.side != sunSideStr) {
          exposure = lowSun ? SeatExposure.partial : SeatExposure.shade;
        } else {
          exposure = SeatExposure.shade;
        }
      }
    }

    if (vehicle == VehicleType.car && sunroofOpen && pos.altitudeDeg >= 38) {
      exposure =
          pos.altitudeDeg >= 65 ? SeatExposure.direct : SeatExposure.partial;
    }
    // Downgrade direct sun one level when Open-Meteo reports overcast sky, rain, or low radiation.
    if (downgradeDirectSun && exposure == SeatExposure.direct) {
      exposure = SeatExposure.partial;
    }
    if (vehicle == VehicleType.car && tinted) {
      if (exposure == SeatExposure.direct) {
        exposure = SeatExposure.partial;
      } else if (exposure == SeatExposure.partial) {
        exposure = SeatExposure.shade;
      }
    }

    if (exposure == SeatExposure.direct) {
      direct++;
    } else if (exposure == SeatExposure.partial) {
      partial++;
    } else {
      shade++;
    }

    final exp = _buildSeatExplanation(
      seat,
      exposure,
      sunSide,
      isAfterSunset,
      isOverhead,
      segment.isApproximate,
      vehicle == VehicleType.car && sunroofOpen && pos.altitudeDeg >= 38,
      vehicle == VehicleType.car && tinted,
    );
    return SeatResult(
      id: seat.id,
      row: seat.row,
      side: seat.side,
      isWindow: seat.isWindow,
      isDriver: seat.isDriver,
      isJumpSeat: seat.isJumpSeat,
      isRearBench: seat.isRearBench,
      exposure: exposure,
      explanationEn: exp.en,
      explanationAr: exp.ar,
    );
  }).toList();

  final result = SegmentSunlightAnalysis(
    segment: segment,
    sunSide: sunSide,
    solarAzimuthDeg: pos.azimuthDeg.round(),
    solarAltitudeDeg: pos.altitudeDeg.round(),
    relativeAngleDeg: rel.round(),
    isAfterSunset: isAfterSunset,
    isOverhead: isOverhead,
    isApproximate: segment.isApproximate,
    seats: seats,
    directCount: direct,
    partialCount: partial,
    shadeCount: shade,
  );
  if (_segmentAnalysisCache.length > 100) {
    _segmentAnalysisCache.clear();
  }
  _segmentAnalysisCache[cacheKey] = result;
  return result;
}

String getCompassLabel(int azimuthDeg, bool isAr) {
  const dirsAr = [
    'شمال',
    'شمال شرق',
    'شرق',
    'جنوب شرق',
    'جنوب',
    'جنوب غرب',
    'غرب',
    'شمال غرب'
  ];
  const dirsEn = ['N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW'];
  final idx = ((((azimuthDeg % 360) + 360) % 360) / 45.0).round() % 8;
  return isAr ? dirsAr[idx] : dirsEn[idx];
}

({String ar, String en}) _getIntensityLabels(double altitudeDeg) {
  if (altitudeDeg <= 0) {
    return (ar: 'تحت الأفق (ليل)', en: 'Below horizon (Night)');
  }
  if (altitudeDeg < 14) {
    return (ar: 'شمس منخفضة / ذهبية', en: 'Low / Golden hour');
  }
  if (altitudeDeg < 35) {
    return (ar: 'شمس متوسطة مائلة', en: 'Moderate angled sun');
  }
  if (altitudeDeg < 60) {
    return (ar: 'شمس قوية مباشرة', en: 'Strong direct sun');
  }
  return (ar: 'ذروة عالية فوق الرأس', en: 'High overhead peak');
}

DaySolarSummary buildDaySolarCurve(
  DateTime date,
  double lat,
  double lng,
  int vehicleHeadingDeg,
) {
  final dayStart = DateTime(date.year, date.month, date.day, 0, 0);
  final times = getSunTimes(dayStart, lat, lng);
  final points = <DaySolarPoint>[];
  double maxAlt = 0;

  for (int min = 0; min <= 1440; min += 30) {
    final sample = dayStart.add(Duration(minutes: min));
    final pos = getSolarPositionCompass(sample, lat, lng);
    if (pos.altitudeDeg > maxAlt) maxAlt = pos.altitudeDeg;
    final rel = normalizeAngle180(pos.azimuthDeg - vehicleHeadingDeg);
    final side = _determineSunSide(rel, pos.altitudeDeg);
    final lbl = _getIntensityLabels(pos.altitudeDeg);
    points.add(DaySolarPoint(
      minuteOfDay: min,
      timeIso: sample.toIso8601String(),
      azimuthDeg: pos.azimuthDeg.round(),
      altitudeDeg: double.parse(pos.altitudeDeg.toStringAsFixed(1)),
      sunSide: side,
      intensityLabelAr: lbl.ar,
      intensityLabelEn: lbl.en,
    ));
  }

  return DaySolarSummary(
    sunrise: times.sunrise,
    solarNoon: times.solarNoon,
    sunset: times.sunset,
    goldenHour: times.goldenHour,
    maxAltitudeDeg: maxAlt.round(),
    points: points,
  );
}

DaySolarPoint evaluateSolarAtMinute(
  DateTime date,
  int minuteOfDay,
  double lat,
  double lng,
  int vehicleHeadingDeg,
) {
  final clamped = minuteOfDay.clamp(0, 1439);
  final target =
      DateTime(date.year, date.month, date.day, clamped ~/ 60, clamped % 60);
  final pos = getSolarPositionCompass(target, lat, lng);
  final rel = normalizeAngle180(pos.azimuthDeg - vehicleHeadingDeg);
  final side = _determineSunSide(rel, pos.altitudeDeg);
  final lbl = _getIntensityLabels(pos.altitudeDeg);

  return DaySolarPoint(
    minuteOfDay: clamped,
    timeIso: target.toIso8601String(),
    azimuthDeg: pos.azimuthDeg.round(),
    altitudeDeg: double.parse(pos.altitudeDeg.toStringAsFixed(1)),
    sunSide: side,
    intensityLabelAr: lbl.ar,
    intensityLabelEn: lbl.en,
  );
}
