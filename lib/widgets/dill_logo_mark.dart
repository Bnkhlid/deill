import 'package:flutter/material.dart';
import '../theme/tokens.dart';

class DillLogoMark extends StatelessWidget {
  final double size;
  final bool monochrome;

  const DillLogoMark({super.key, this.size = 48, this.monochrome = false});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(size, size),
      painter: _DillMarkPainter(monochrome: monochrome),
    );
  }
}

class _DillMarkPainter extends CustomPainter {
  final bool monochrome;
  _DillMarkPainter({required this.monochrome});

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 48.0;
    final sy = size.height / 48.0;
    canvas.save();
    canvas.scale(sx, sy);

    final sun = monochrome ? const Color(0xFF141414) : AppColors.accent;
    final shade = monochrome ? const Color(0xFF141414) : AppColors.shadeBorder;
    final divider = monochrome ? Colors.white : AppColors.bgCanvas;

    // Headrest
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(14, 4, 20, 7), const Radius.circular(3.5)),
      Paint()..color = sun,
    );

    // Upper-left sun half of seat backrest
    final sunPath = Path()
      ..moveTo(9, 19)
      ..quadraticBezierTo(9, 13, 15, 13)
      ..lineTo(33, 13)
      ..quadraticBezierTo(39, 13, 39, 19)
      ..lineTo(39, 21.5)
      ..lineTo(9, 37.5)
      ..close();
    canvas.drawPath(sunPath, Paint()..color = sun);

    // Lower-right shade half of seat backrest
    final shadePath = Path()
      ..moveTo(39, 23.5)
      ..lineTo(39, 35)
      ..quadraticBezierTo(39, 43, 31, 43)
      ..lineTo(15, 43)
      ..quadraticBezierTo(9, 43, 9, 37.5)
      ..lineTo(39, 21.5)
      ..close();
    canvas.drawPath(shadePath, Paint()..color = shade);

    // Diagonal cut line
    canvas.drawLine(
      const Offset(8, 38),
      const Offset(40, 21),
      Paint()
        ..color = divider
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _DillMarkPainter oldDelegate) =>
      oldDelegate.monochrome != monochrome;
}

class DillLockup extends StatelessWidget {
  final bool isAr;
  final double size;

  const DillLockup({super.key, required this.isAr, this.size = 34});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        DillLogoMark(size: size),
        const SizedBox(width: 8),
        Text(
          isAr ? 'ضِل' : 'Dill',
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}
