import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/app_models.dart';
import '../theme/tokens.dart';

class _SeatPos {
  final SeatResult seat;
  final double x;
  final double y;
  final double w;
  final double h;
  const _SeatPos(this.seat, this.x, this.y, this.w, this.h);
}

class VehicleSeatMap extends StatefulWidget {
  final VehicleType vehicle;
  final SegmentSunlightAnalysis analysis;
  final String? selectedSeatId;
  final bool isRTL;
  final ValueChanged<SeatResult> onSelectSeat;
  final bool sunroofOpen;
  final bool tinted;
  final ValueChanged<bool> onSunroofChanged;
  final ValueChanged<bool> onTintChanged;

  const VehicleSeatMap({
    super.key,
    required this.vehicle,
    required this.analysis,
    required this.selectedSeatId,
    required this.isRTL,
    required this.onSelectSeat,
    required this.sunroofOpen,
    required this.tinted,
    required this.onSunroofChanged,
    required this.onTintChanged,
  });

  @override
  State<VehicleSeatMap> createState() => _VehicleSeatMapState();
}

class _VehicleSeatMapState extends State<VehicleSeatMap> {
  static const double _canvasW = 326;
  static const double _canvasH = 382;
  static const double _bodyX = 78;

  List<_SeatPos> _computePositions() {
    final byId = {for (final s in widget.analysis.seats) s.id: s};
    final res = <_SeatPos>[];
    void push(String id, double x, double y, [double w = 40, double h = 46]) {
      final s = byId[id];
      if (s != null) res.add(_SeatPos(s, x, y, w, h));
    }

    if (widget.vehicle == VehicleType.microbus) {
      push('DRV', _bodyX + 10, 44, 40, 46);
      push('1B', _bodyX + 58, 44, 40, 46);
      push('1C', _bodyX + 118, 44, 40, 46);
      const rowYs = [106.0, 166.0, 226.0];
      for (int i = 0; i < rowYs.length; i++) {
        final r = i + 2;
        push('${r}A', _bodyX + 10, rowYs[i], 40, 46);
        push('${r}B', _bodyX + 54, rowYs[i], 40, 46);
        push('${r}C', _bodyX + 118, rowYs[i], 40, 46);
      }
      push('5A', _bodyX + 14, 288, 42, 46);
      push('5B', _bodyX + 64, 288, 42, 46);
      push('5C', _bodyX + 114, 288, 42, 46);
      return res;
    }

    if (widget.vehicle == VehicleType.coach) {
      for (int r = 1; r <= 4; r++) {
        final ry = 54.0 + (r - 1) * 68.0;
        push('${r}A', _bodyX + 8, ry, 34, 48);
        push('${r}B', _bodyX + 46, ry, 34, 48);
        push('${r}C', _bodyX + 90, ry, 34, 48);
        push('${r}D', _bodyX + 128, ry, 34, 48);
      }
      return res;
    }

    push('DRV', _bodyX + 16, 98, 46, 52);
    push('1B', _bodyX + 108, 98, 46, 52);
    push('2A', _bodyX + 10, 206, 46, 52);
    push('2B', _bodyX + 62, 206, 46, 52);
    push('2C', _bodyX + 114, 206, 46, 52);
    return res;
  }

  ({
    Color bg,
    Color border,
    Color fg,
    IconData icon,
    bool dashed,
    double borderW
  }) _seatVisual(
    SeatExposure exposure,
    bool isSelected,
  ) {
    if (exposure == SeatExposure.unavailable) {
      return (
        bg: AppColors.unavailBg,
        border: const Color(0xFF9C948C),
        fg: const Color(0xFF4F4943),
        icon: Icons.album_outlined,
        dashed: false,
        borderW: 1.25,
      );
    }
    if (exposure == SeatExposure.direct) {
      return (
        bg: AppColors.sunBg,
        border: isSelected ? const Color(0xFF141414) : AppColors.sunDirect,
        fg: AppColors.sunBright,
        icon: Icons.wb_sunny,
        dashed: false,
        borderW: isSelected ? 2.2 : 1.5,
      );
    }
    if (exposure == SeatExposure.partial) {
      return (
        bg: AppColors.sunPartialBg,
        border: isSelected ? const Color(0xFF141414) : AppColors.sunPartial,
        fg: const Color(0xFF8A5600),
        icon: Icons.wb_twilight,
        dashed: !isSelected,
        borderW: isSelected ? 2.2 : 1.5,
      );
    }
    return (
      bg: AppColors.shadeSeat,
      border: isSelected ? const Color(0xFF141414) : AppColors.shadeBorder,
      fg: AppColors.shadeCool,
      icon: Icons.beach_access_outlined,
      dashed: false,
      borderW: isSelected ? 2.2 : 1.5,
    );
  }

  @override
  Widget build(BuildContext context) {
    final positions = _computePositions();
    final isRTL = widget.isRTL;
    final analysis = widget.analysis;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
      decoration: BoxDecoration(
        color: AppColors.cardWhite,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.borderSubtle),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF784614).withValues(alpha: 0.06),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.bgCanvas,
              borderRadius: BorderRadius.circular(AppRadius.pill),
              border: Border.all(color: AppColors.borderStrong),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.arrow_upward,
                    size: 12, color: AppColors.sunDirect),
                const SizedBox(width: 4),
                Text(
                  isRTL ? 'اتجاه السير' : 'Direction',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          // Physical LHD coordinates stay LTR regardless of UI language
          Directionality(
            textDirection: TextDirection.ltr,
            child: SizedBox(
              width: _canvasW,
              height: _canvasH,
              child: Stack(
                children: [
                  CustomPaint(
                    size: const Size(_canvasW, _canvasH),
                    painter: _VehicleCanvasPainter(
                      vehicle: widget.vehicle,
                      analysis: analysis,
                      sunroofOpen: widget.sunroofOpen,
                      tinted: widget.tinted,
                    ),
                  ),
                  Positioned(
                    left: 2,
                    top: 132,
                    child: Text(
                      isRTL ? 'يسار (سائق)' : 'LEFT (DRV)',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  Positioned(
                    right: 2,
                    top: 132,
                    child: Text(
                      widget.vehicle == VehicleType.microbus
                          ? (isRTL ? 'باب منزلق' : 'SLIDING DOOR')
                          : (isRTL ? 'يمين' : 'RIGHT'),
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  ...positions.map((pos) {
                    final seat = pos.seat;
                    final isSel =
                        seat.id == widget.selectedSeatId && !seat.isDriver;
                    final v = _seatVisual(seat.exposure, isSel);
                    return Positioned(
                      left: pos.x,
                      top: pos.y,
                      width: pos.w,
                      height: pos.h,
                      child: GestureDetector(
                        onTap: seat.isDriver ||
                                seat.exposure == SeatExposure.unavailable
                            ? null
                            : () => widget.onSelectSeat(seat),
                        child: Stack(
                          clipBehavior: Clip.none,
                          alignment: Alignment.topCenter,
                          children: [
                            // Headrest
                            Container(
                              width: pos.w * 0.62,
                              height: 8,
                              decoration: BoxDecoration(
                                color: v.bg,
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(
                                    color: v.border, width: isSel ? 1.5 : 1),
                              ),
                            ),
                            // Cushion
                            Positioned(
                              top: 7,
                              child: Container(
                                width: pos.w,
                                height: pos.h - 7,
                                decoration: BoxDecoration(
                                  color: v.bg,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: v.border,
                                    width: v.borderW,
                                  ),
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(v.icon, size: 13, color: v.fg),
                                    Text(
                                      seat.id,
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        color: v.fg,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            if (isSel)
                              Positioned(
                                top: 3,
                                right: -3,
                                child: Container(
                                  width: 15,
                                  height: 15,
                                  decoration: const BoxDecoration(
                                    color: Color(0xFF141414),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(Icons.check,
                                      size: 9, color: Colors.white),
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
          if (widget.vehicle == VehicleType.car) ...[
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _carChip(
                  active: widget.sunroofOpen,
                  label: isRTL
                      ? 'فتحة السقف: ${widget.sunroofOpen ? "مفتوحة" : "مغلقة"}'
                      : 'Sunroof: ${widget.sunroofOpen ? "Open" : "Closed"}',
                  onTap: () => widget.onSunroofChanged(!widget.sunroofOpen),
                ),
                const SizedBox(width: 8),
                _carChip(
                  active: widget.tinted,
                  label: isRTL
                      ? 'تظليل الزجاج: ${widget.tinted ? "نعم" : "بدون"}'
                      : 'Glass Tint: ${widget.tinted ? "Tinted" : "Clear"}',
                  onTap: () => widget.onTintChanged(!widget.tinted),
                ),
              ],
            ),
          ],
          const SizedBox(height: 6),
          Text(
            isRTL
                ? 'السمت النسبي ${analysis.relativeAngleDeg}° · الارتفاع ${analysis.solarAltitudeDeg}°'
                : 'Relative bearing ${analysis.relativeAngleDeg}° · Elev ${analysis.solarAltitudeDeg}°',
            textAlign: TextAlign.center,
            style:
                const TextStyle(fontSize: 11, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _carChip(
      {required bool active,
      required String label,
      required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: active ? const Color(0xFFFFEAD6) : AppColors.bgCanvas,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(
              color: active ? AppColors.sunDirect : AppColors.borderStrong),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: active ? FontWeight.w700 : FontWeight.w600,
            color: active ? AppColors.sunBright : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _VehicleCanvasPainter extends CustomPainter {
  final VehicleType vehicle;
  final SegmentSunlightAnalysis analysis;
  final bool sunroofOpen;
  final bool tinted;

  _VehicleCanvasPainter({
    required this.vehicle,
    required this.analysis,
    required this.sunroofOpen,
    required this.tinted,
  });

  static const double _bodyX = 78;
  static const double _bodyW = 170;

  @override
  void paint(Canvas canvas, Size size) {
    final showRays = !analysis.isAfterSunset && !analysis.isOverhead;
    final sunRight = analysis.sunSide == SunSide.right;
    final sunLeft = analysis.sunSide == SunSide.left;

    // Compass path follows an outer rounded rectangle around the vehicle.
    final ringPaint = Paint()
      ..color = AppColors.borderStrong
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    const pathRect = Rect.fromLTRB(_bodyX - 16, 0, _bodyX + _bodyW + 16, 378);
    final pathRadius = Radius.circular(vehicle == VehicleType.car ? 54 : 44);
    final compassPath = Path()
      ..addRRect(RRect.fromRectAndRadius(pathRect, pathRadius));
    for (final metric in compassPath.computeMetrics()) {
      for (double distance = 0; distance < metric.length; distance += 12) {
        canvas.drawPath(
          metric.extractPath(distance, math.min(distance + 6, metric.length)),
          ringPaint,
        );
      }
    }

    // Wheels
    final wheelPaint = Paint()..color = AppColors.textSecondary;
    for (final wy in [60.0, 272.0]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(_bodyX - 5, wy, 6, 36), const Radius.circular(3)),
        wheelPaint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(_bodyX + _bodyW - 1, wy, 6, 36),
            const Radius.circular(3)),
        wheelPaint,
      );
    }

    // Side mirrors
    final mirrorFill = Paint()..color = Colors.white;
    final mirrorStroke = Paint()
      ..color = const Color(0xFFC8BEB5)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    for (final mx in [_bodyX - 11, _bodyX + _bodyW]) {
      final rr = RRect.fromRectAndRadius(
          Rect.fromLTWH(mx, 42, 11, 18), const Radius.circular(4));
      canvas.drawRRect(rr, mirrorFill);
      canvas.drawRRect(rr, mirrorStroke);
    }

    // Vehicle Chassis
    final bodyRR = RRect.fromRectAndRadius(
      const Rect.fromLTWH(_bodyX, 16, _bodyW, 344),
      Radius.circular(vehicle == VehicleType.car ? 38 : 28),
    );
    canvas.drawRRect(bodyRR, Paint()..color = const Color(0xFFFAF7F4));
    canvas.drawRRect(
      bodyRR,
      Paint()
        ..color = const Color(0xFFC8BEB5)
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke,
    );

    if (vehicle == VehicleType.car) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(_bodyX + 16, 26, _bodyW - 32, 44),
          const Radius.circular(18),
        ),
        Paint()..color = const Color(0xFFF1ECE6),
      );
      final roofRR = RRect.fromRectAndRadius(
        const Rect.fromLTWH(_bodyX + 40, 138, _bodyW - 80, 58),
        const Radius.circular(12),
      );
      if (sunroofOpen) {
        canvas.drawRRect(roofRR,
            Paint()..color = const Color(0xFFFFE2B8).withValues(alpha: 0.45));
      }
      canvas.drawRRect(
        roofRR,
        Paint()
          ..color = const Color(0xFFD98218)
          ..strokeWidth = 1.2
          ..style = PaintingStyle.stroke,
      );
    }

    // Front Windshield & Rear Glass
    final frontGlass = RRect.fromRectAndRadius(
      Rect.fromLTWH(
          _bodyX + 18, vehicle == VehicleType.car ? 76 : 24, _bodyW - 36, 13),
      const Radius.circular(6),
    );
    canvas.drawRRect(
      frontGlass,
      Paint()
        ..color = (analysis.sunSide == SunSide.ahead && showRays)
            ? const Color(0xFFFFE2B8)
            : const Color(0xFFE3ECF9),
    );
    canvas.drawRRect(
      frontGlass,
      Paint()
        ..color = const Color(0xFF9BB5DC)
        ..strokeWidth = 1
        ..style = PaintingStyle.stroke,
    );

    final rearGlass = RRect.fromRectAndRadius(
      const Rect.fromLTWH(_bodyX + 21, 342, _bodyW - 42, 9),
      const Radius.circular(4),
    );
    canvas.drawRRect(
      rearGlass,
      Paint()
        ..color = (showRays && analysis.relativeAngleDeg.abs() > 95)
            ? const Color(0xFFFFE2B8)
            : const Color(0xFFE3ECF9),
    );

    // Side Windows
    for (final wy in [96.0, 162.0, 228.0, 286.0]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(_bodyX + 1, wy, 4, 42), const Radius.circular(2)),
        Paint()
          ..color = (showRays && sunLeft)
              ? AppColors.sunDirect
              : const Color(0xFFBDD0EB),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(_bodyX + _bodyW - 5, wy, 4, 42),
            const Radius.circular(2)),
        Paint()
          ..color = (showRays && sunRight)
              ? AppColors.sunDirect
              : const Color(0xFFBDD0EB),
      );
    }

    // Microbus right sliding door notch
    if (vehicle == VehicleType.microbus) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(_bodyX + _bodyW - 2, 102, 5, 82),
          const Radius.circular(2),
        ),
        Paint()..color = const Color(0xFF141414),
      );
    }

    // Window-entry light beams
    final maxBeamAlpha = tinted ? 0.12 : 0.28;
    canvas.save();
    canvas.clipRRect(bodyRR);
    if (showRays && sunRight) {
      const rect = Rect.fromLTWH(_bodyX + 64, 92, 100, 246);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(16)),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.centerRight,
            end: Alignment.centerLeft,
            colors: [
              AppColors.sunDirect.withValues(alpha: maxBeamAlpha),
              AppColors.sunDirect.withValues(alpha: 0),
            ],
          ).createShader(rect),
      );
    }
    if (showRays && sunLeft) {
      const rect = Rect.fromLTWH(_bodyX + 6, 92, 100, 246);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(16)),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [
              AppColors.sunDirect.withValues(alpha: maxBeamAlpha),
              AppColors.sunDirect.withValues(alpha: 0),
            ],
          ).createShader(rect),
      );
    }
    if (showRays && analysis.relativeAngleDeg.abs() > 105) {
      const rect = Rect.fromLTWH(_bodyX + 12, 276, _bodyW - 24, 66);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(16)),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [
              AppColors.sunDirect.withValues(alpha: tinted ? 0.10 : 0.22),
              AppColors.sunDirect.withValues(alpha: 0),
            ],
          ).createShader(rect),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _VehicleCanvasPainter oldDelegate) => true;
}
