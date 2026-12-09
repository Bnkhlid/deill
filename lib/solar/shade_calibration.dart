import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

// Interface so on-device rolling calibration can be swapped/overridden by Remote Config later.
abstract class ShadeCoefficientsProvider {
  double get lowSunThresholdDeg;
  double get sideExposureFactor;
}

class DefaultShadeCoefficients implements ShadeCoefficientsProvider {
  const DefaultShadeCoefficients();

  @override
  double get lowSunThresholdDeg => 26.0;

  @override
  double get sideExposureFactor => 1.0;
}

class ShadeRatingSample {
  final bool accurate;
  final double altitudeDeg;
  final double relativeAngleDeg;
  final String createdAtIso;

  const ShadeRatingSample({
    required this.accurate,
    required this.altitudeDeg,
    required this.relativeAngleDeg,
    required this.createdAtIso,
  });

  Map<String, dynamic> toJson() => {
        'accurate': accurate,
        'altitudeDeg': altitudeDeg,
        'relativeAngleDeg': relativeAngleDeg,
        'createdAtIso': createdAtIso,
      };

  factory ShadeRatingSample.fromJson(Map<String, dynamic> j) =>
      ShadeRatingSample(
        accurate: j['accurate'] as bool? ?? true,
        altitudeDeg: (j['altitudeDeg'] as num?)?.toDouble() ?? 26.0,
        relativeAngleDeg: (j['relativeAngleDeg'] as num?)?.toDouble() ?? 90.0,
        createdAtIso: j['createdAtIso'] as String? ?? '',
      );
}

// Stores thumbs up/down ratings locally with altitude and relative sun angle,
// computing rolling-average calibration coefficients on device.
class LocalShadeCalibrationService implements ShadeCoefficientsProvider {
  static const String _storageKey = 'dill_shade_calibration_v1';
  static const int _maxSamples = 20;

  static final LocalShadeCalibrationService instance =
      LocalShadeCalibrationService._();
  LocalShadeCalibrationService._();

  final List<ShadeRatingSample> _samples = [];
  double _lowSunThresholdDeg = 26.0;
  double _sideExposureFactor = 1.0;

  @override
  double get lowSunThresholdDeg => _lowSunThresholdDeg;

  @override
  double get sideExposureFactor => _sideExposureFactor;

  List<ShadeRatingSample> get samples => List.unmodifiable(_samples);

  Future<void> init() async {
    try {
      final sp = await SharedPreferences.getInstance();
      final raw = sp.getString(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        final list = jsonDecode(raw) as List<dynamic>;
        _samples
          ..clear()
          ..addAll(list.map(
              (e) => ShadeRatingSample.fromJson(Map<String, dynamic>.from(e))));
        _recomputeRollingAverage();
      }
    } catch (_) {}
  }

  Future<void> recordRating({
    required bool accurate,
    required double altitudeDeg,
    required double relativeAngleDeg,
  }) async {
    _samples.add(ShadeRatingSample(
      accurate: accurate,
      altitudeDeg: altitudeDeg,
      relativeAngleDeg: relativeAngleDeg,
      createdAtIso: DateTime.now().toIso8601String(),
    ));
    if (_samples.length > _maxSamples) {
      _samples.removeRange(0, _samples.length - _maxSamples);
    }
    _recomputeRollingAverage();
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setString(
          _storageKey, jsonEncode(_samples.map((e) => e.toJson()).toList()));
    } catch (_) {}
  }

  void _recomputeRollingAverage() {
    if (_samples.isEmpty) {
      _lowSunThresholdDeg = 26.0;
      _sideExposureFactor = 1.0;
      return;
    }
    double threshSum = 0;
    double sideSum = 0;
    for (final s in _samples) {
      // If user flagged prediction as inaccurate at this altitude, nudge low-sun threshold toward altitude.
      final targetThresh =
          s.accurate ? 26.0 : (s.altitudeDeg + 4.0).clamp(16.0, 36.0);
      threshSum += targetThresh;

      final isSide = s.relativeAngleDeg.abs() > 25 && s.relativeAngleDeg.abs() < 155;
      final targetSide = s.accurate ? 1.0 : (isSide ? 1.15 : 0.9);
      sideSum += targetSide;
    }
    _lowSunThresholdDeg = (threshSum / _samples.length).clamp(16.0, 36.0);
    _sideExposureFactor = (sideSum / _samples.length).clamp(0.75, 1.25);
  }
}
