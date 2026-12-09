import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../solar/sun_calculator.dart';
import '../state/app_controller.dart';
import '../theme/tokens.dart';

class LiveCompassSheet extends StatefulWidget {
  final AppController ctrl;

  const LiveCompassSheet({super.key, required this.ctrl});

  static Future<void> show(BuildContext context, AppController ctrl) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => Directionality(
        textDirection: ctrl.textDirection,
        child: LiveCompassSheet(ctrl: ctrl),
      ),
    );
  }

  @override
  State<LiveCompassSheet> createState() => _LiveCompassSheetState();
}

class _LiveCompassSheetState extends State<LiveCompassSheet> {
  static const _channel = EventChannel('com.dill.app/compass');
  StreamSubscription<dynamic>? _sub;
  double? _heading;
  bool _unavailable = false;

  @override
  void initState() {
    super.initState();
    try {
      _sub = _channel.receiveBroadcastStream().listen(
        (event) {
          if (!mounted) return;
          if (event is num) {
            setState(() => _heading = event.toDouble());
          } else if (event == null) {
            setState(() => _unavailable = true);
          }
        },
        onError: (_) {
          if (mounted) setState(() => _unavailable = true);
        },
      );
    } catch (_) {
      _unavailable = true;
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isAr = widget.ctrl.isRTL;
    final solar = getSolarPositionCompass(
      DateTime.now(),
      widget.ctrl.fromPlace.lat,
      widget.ctrl.fromPlace.lng,
    );
    final heading = _heading ?? 0.0;
    final rel = ((solar.azimuthDeg - heading) + 360) % 360;

    String guidance;
    if (solar.altitudeDeg <= 0) {
      guidance = isAr
          ? 'الشمس غابت الآن — كل المقاعد مريحة'
          : 'Sun is below horizon — all seats comfortable';
    } else if (rel >= 30 && rel <= 150) {
      guidance = isAr
          ? 'الشمس حالياً على يمينك — اجلس على اليسار'
          : 'Sun is on your RIGHT — sit on the LEFT';
    } else if (rel >= 210 && rel <= 330) {
      guidance = isAr
          ? 'الشمس حالياً على يسارك — اجلس على اليمين'
          : 'Sun is on your LEFT — sit on the RIGHT';
    } else if (rel < 30 || rel > 330) {
      guidance = isAr
          ? 'الشمس أمامك مباشرة'
          : 'Sun is directly AHEAD';
    } else {
      guidance = isAr ? 'الشمس خلفك' : 'Sun is BEHIND you';
    }

    final bottomPad = MediaQuery.of(context).viewPadding.bottom;

    return Container(
      padding: EdgeInsets.fromLTRB(22, 14, 22, 24 + bottomPad),
      decoration: const BoxDecoration(
        color: AppColors.cardWhite,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
          Container(
            width: 42,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.borderStrong,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Icon(Icons.explore_outlined,
                  size: 22, color: AppColors.sunBright),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isAr
                      ? 'البوصلة الحية واتجاه الشمس الآن'
                      : 'Live Sun & Vehicle Compass',
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close, size: 20),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: 210,
            height: 210,
            child: CustomPaint(
              painter: _CompassPainter(
                headingDeg: heading,
                sunAzimuthDeg: solar.azimuthDeg,
                sunUp: solar.altitudeDeg > 0,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF5E8),
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: const Color(0xFFF5C493)),
            ),
            child: Text(
              _unavailable
                  ? (isAr
                      ? 'مستشعر البوصلة غير متاح على هذا الجهاز'
                      : 'Compass sensor unavailable on this device')
                  : guidance,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.sunBright,
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            isAr
                ? 'اتجاه الهاتف: ${heading.round()}° · زاوية الشمس: ${solar.azimuthDeg.round()}°'
                : 'Heading: ${heading.round()}° · Sun Azimuth: ${solar.azimuthDeg.round()}°',
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CompassPainter extends CustomPainter {
  final double headingDeg;
  final double sunAzimuthDeg;
  final bool sunUp;

  const _CompassPainter({
    required this.headingDeg,
    required this.sunAzimuthDeg,
    required this.sunUp,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 10;

    final ringPaint = Paint()
      ..color = const Color(0xFFFDF5EC)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, radius, ringPaint);

    final borderPaint = Paint()
      ..color = AppColors.borderStrong
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawCircle(center, radius, borderPaint);

    // Draw N/E/S/W rotated by -headingDeg
    const dirs = ['N', 'E', 'S', 'W'];
    for (var i = 0; i < 4; i++) {
      final angleRad = ((i * 90.0 - headingDeg) - 90) * math.pi / 180.0;
      final pos = Offset(
        center.dx + (radius - 18) * math.cos(angleRad),
        center.dy + (radius - 18) * math.sin(angleRad),
      );
      final tp = TextPainter(
        text: TextSpan(
          text: dirs[i],
          style: TextStyle(
            color: i == 0 ? AppColors.sunDirect : AppColors.textSecondary,
            fontSize: 13,
            fontWeight: FontWeight.w800,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, pos - Offset(tp.width / 2, tp.height / 2));
    }

    // Draw Sun marker
    if (sunUp) {
      final sunRad = ((sunAzimuthDeg - headingDeg) - 90) * math.pi / 180.0;
      final sunPos = Offset(
        center.dx + (radius - 42) * math.cos(sunRad),
        center.dy + (radius - 42) * math.sin(sunRad),
      );
      final linePaint = Paint()
        ..color = AppColors.sunBright.withValues(alpha: 0.45)
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(center, sunPos, linePaint);

      final sunPaint = Paint()..color = AppColors.sunBright;
      canvas.drawCircle(sunPos, 11, sunPaint);
    }

    // Draw forward vehicle indicator at top
    final arrowPath = Path()
      ..moveTo(center.dx, center.dy - 36)
      ..lineTo(center.dx - 11, center.dy + 14)
      ..lineTo(center.dx, center.dy + 5)
      ..lineTo(center.dx + 11, center.dy + 14)
      ..close();
    canvas.drawPath(arrowPath, Paint()..color = AppColors.btnDark);
  }

  @override
  bool shouldRepaint(covariant _CompassPainter old) =>
      old.headingDeg != headingDeg ||
      old.sunAzimuthDeg != sunAzimuthDeg ||
      old.sunUp != sunUp;
}
