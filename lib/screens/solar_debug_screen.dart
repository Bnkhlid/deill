import 'package:flutter/material.dart';
import '../models/app_models.dart';
import '../solar/live_eta_heading.dart';
import '../solar/shade_calibration.dart';
import '../state/app_controller.dart';
import '../theme/tokens.dart';

// Debug screen inspecting per-segment live ETA, solar angles, heading source (GPS vs polyline),
// and resulting seat map so predictions can be verified against reality.
class SolarDebugScreen extends StatelessWidget {
  final AppController ctrl;

  const SolarDebugScreen({super.key, required this.ctrl});

  static Future<void> open(BuildContext context, AppController ctrl) {
    return Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => Directionality(
          textDirection: ctrl.textDirection,
          child: SolarDebugScreen(ctrl: ctrl),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAr = ctrl.isRTL;
    final analyses = ctrl.analyses;
    final meta = ctrl.segmentDebugMeta;
    final cal = LocalShadeCalibrationService.instance;
    final w = ctrl.weather;

    return Scaffold(
      backgroundColor: AppColors.bgCanvas,
      appBar: AppBar(
        backgroundColor: AppColors.cardWhite,
        surfaceTintColor: Colors.transparent,
        title: Text(
          isAr ? 'تشخيص حسابات الشمس (Debug)' : 'Solar Prediction Debug',
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.cardWhite,
                borderRadius: BorderRadius.circular(AppRadius.lg),
                border: Border.all(color: AppColors.borderSubtle),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isAr ? 'معاملات المعايرة والطقس' : 'Calibration & Weather',
                    style: const TextStyle(
                      color: AppColors.accentDim,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'lowSunThresholdDeg: ${cal.lowSunThresholdDeg.toStringAsFixed(1)}° · '
                    'sideExposureFactor: ${cal.sideExposureFactor.toStringAsFixed(2)} '
                    '(${cal.samples.length} ratings)',
                    style: const TextStyle(
                        fontSize: 12, color: AppColors.textPrimary),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    w == null
                        ? 'Weather: offline / not loaded'
                        : 'Cloud: ${w.cloudCover}% · Rain: ${w.rainProbability}% · '
                            'Rad: ${w.shortwaveRadiationWm2.round()} W/m² · '
                            'Downgrade: ${w.shouldDowngradeDirectSun}',
                    style: const TextStyle(
                        fontSize: 12, color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            for (var i = 0; i < analyses.length; i++) ...[
              _SegmentDebugCard(
                index: i,
                analysis: analyses[i],
                eta: i < meta.length
                    ? meta[i].eta
                    : DateTime.parse(analyses[i].segment.startTimeIso),
                headingDeg: i < meta.length
                    ? meta[i].headingDeg
                    : analyses[i].segment.headingDeg,
                headingSource: i < meta.length
                    ? meta[i].headingSource
                    : HeadingSource.polyline,
                timeFormat: ctrl.prefs.timeFormat,
                isAr: isAr,
              ),
              const SizedBox(height: 12),
            ],
          ],
        ),
      ),
    );
  }
}

class _SegmentDebugCard extends StatelessWidget {
  final int index;
  final SegmentSunlightAnalysis analysis;
  final DateTime eta;
  final int headingDeg;
  final HeadingSource headingSource;
  final TimeFormat timeFormat;
  final bool isAr;

  const _SegmentDebugCard({
    required this.index,
    required this.analysis,
    required this.eta,
    required this.headingDeg,
    required this.headingSource,
    required this.timeFormat,
    required this.isAr,
  });

  @override
  Widget build(BuildContext context) {
    final seg = analysis.segment;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.cardWhite,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Seg ${index + 1}: ${seg.id}',
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: headingSource == HeadingSource.gps
                      ? const Color(0xFFE8F7EE)
                      : const Color(0xFFFFF3E8),
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  headingSource == HeadingSource.gps ? 'GPS' : 'Polyline',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: headingSource == HeadingSource.gps
                        ? AppColors.ok
                        : AppColors.sunBright,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'ETA: ${formatTimeDisplay(eta, timeFormat, isAr)} · '
            'Heading: $headingDeg°',
            style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary),
          ),
          const SizedBox(height: 2),
          Text(
            'Azimuth: ${analysis.solarAzimuthDeg}° · '
            'Altitude: ${analysis.solarAltitudeDeg}° · '
            'Relative: ${analysis.relativeAngleDeg}°',
            style: const TextStyle(
                fontSize: 12, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: analysis.seats.map((s) {
              Color bg;
              Color fg;
              switch (s.exposure) {
                case SeatExposure.direct:
                  bg = AppColors.sunBg;
                  fg = AppColors.sunBright;
                case SeatExposure.partial:
                  bg = AppColors.sunPartialBg;
                  fg = const Color(0xFF8A5600);
                case SeatExposure.shade:
                  bg = AppColors.shadeSeat;
                  fg = AppColors.shadeCool;
                case SeatExposure.unavailable:
                  bg = AppColors.unavailBg;
                  fg = AppColors.textMuted;
              }
              return Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  s.id,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: fg,
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
