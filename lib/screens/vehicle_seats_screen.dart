import 'package:flutter/material.dart';
import '../models/app_models.dart';
import '../state/app_controller.dart';
import '../theme/tokens.dart';
import '../widgets/vehicle_seat_map.dart';

class VehicleSeatsScreen extends StatelessWidget {
  final AppController ctrl;

  const VehicleSeatsScreen({super.key, required this.ctrl});

  @override
  Widget build(BuildContext context) {
    final analyses = ctrl.analyses;
    if (analyses.isEmpty) return const SizedBox.shrink();
    final idx = ctrl.selectedSegIdx.clamp(0, analyses.length - 1);
    final active = analyses[idx];
    final isAr = ctrl.isRTL;
    final s = ctrl.s;

    final sideTitle = active.isAfterSunset
        ? s.noDirectSun
        : active.isOverhead
            ? s.mostlyShaded
            : active.sunSide == SunSide.right
                ? (isAr ? 'الشمس على الجهة اليمنى — اختار اليسار' : 'Sun on right — pick left seats')
                : active.sunSide == SunSide.left
                    ? (isAr ? 'الشمس على الجهة اليسرى — اختار اليمين' : 'Sun on left — pick right seats')
                    : active.sunSide == SunSide.ahead
                        ? s.sunAhead
                        : active.sunSide == SunSide.behind
                            ? s.sunBehind
                            : s.mostlyShaded;

    final routeHeader = isAr
        ? '${ctrl.fromPlace.nameAr} ← ${ctrl.toPlace.nameAr}'
        : '${ctrl.fromPlace.nameEn} → ${ctrl.toPlace.nameEn}';

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.seatsTitle,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      routeHeader,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                    ),
                  ],
                ),
              ),
              GestureDetector(
                onTap: () => ctrl.setTab(MainTab.timeline),
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.cardWhite,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.borderSubtle),
                  ),
                  child: const Icon(Icons.calendar_today_outlined, size: 18, color: AppColors.sunDirect),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Vehicle Switcher
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: AppColors.bgCanvas,
              borderRadius: BorderRadius.circular(AppRadius.pill),
              border: Border.all(color: AppColors.borderStrong),
            ),
            child: Row(
              children: VehicleType.values.map((v) {
                final act = v == ctrl.vehicle;
                return Expanded(
                  child: GestureDetector(
                    onTap: () => ctrl.setVehicle(v),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      decoration: BoxDecoration(
                        color: act ? AppColors.cardWhite : Colors.transparent,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        border: act ? Border.all(color: AppColors.borderSubtle) : null,
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        s.vehicleLabel(v),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: act ? FontWeight.w800 : FontWeight.w600,
                          color: act ? AppColors.textPrimary : AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 10),

          // Turn Scrubber
          if (analyses.length > 1) ...[
            SizedBox(
              height: 34,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: analyses.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final a = analyses[i];
                  final isSel = i == idx;
                  final tStr = formatTimeDisplay(
                    DateTime.parse(a.segment.startTimeIso),
                    ctrl.prefs.timeFormat,
                    isAr,
                  );
                  final lbl = i == 0
                      ? '${isAr ? "قبل المنعطف" : "Leg 1"} $tStr'
                      : '${isAr ? "بعد منعطف $i" : "After Turn $i"} $tStr';
                  return GestureDetector(
                    onTap: () => ctrl.selectSegment(i),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                      decoration: BoxDecoration(
                        color: isSel ? const Color(0xFFFFEAD6) : AppColors.cardWhite,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        border: Border.all(
                          color: isSel ? AppColors.sunDirect : AppColors.borderSubtle,
                        ),
                      ),
                      child: Text(
                        lbl,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: isSel ? FontWeight.w800 : FontWeight.w600,
                          color: isSel ? AppColors.sunBright : AppColors.textSecondary,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 10),
          ],

          if (active.isApproximate) ...[
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.sunPartialBg,
                borderRadius: BorderRadius.circular(AppRadius.sm),
                border: Border.all(color: AppColors.sunPartial),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.info_outline, size: 17, color: AppColors.sunBright),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.approxTitle,
                          style: const TextStyle(
                            color: AppColors.sunBright,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          s.approxBody,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 11,
                            height: 1.45,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ] else if (ctrl.hasShiftAcrossTrip) ...[
            GestureDetector(
              onTap: () => ctrl.setTab(MainTab.timeline),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFEAD6),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.alt_route, size: 15, color: AppColors.accentDim),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        s.shiftBanner,
                        style: const TextStyle(
                          color: AppColors.sunBright,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],

          VehicleSeatMap(
            vehicle: ctrl.vehicle,
            analysis: active,
            selectedSeatId: ctrl.selectedSeatId,
            isRTL: isAr,
            onSelectSeat: ctrl.selectSeat,
          ),
          const SizedBox(height: 10),

          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.cardWhite,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: AppColors.borderSubtle),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  sideTitle,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isAr
                      ? 'شمس مباشرة ${active.directCount} · جزئية ${active.partialCount} · ظل ${active.shadeCount} (${active.directCount + active.partialCount + active.shadeCount} مقعد)'
                      : 'Direct ${active.directCount} · Partial ${active.partialCount} · Shade ${active.shadeCount} (${active.directCount + active.partialCount + active.shadeCount} seats)',
                  style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // Legend
          Wrap(
            alignment: WrapAlignment.spaceAround,
            spacing: 12,
            runSpacing: 6,
            children: [
              _LegendChip(icon: Icons.wb_sunny, color: AppColors.sunDirect, textColor: AppColors.sunBright, label: s.directSun),
              _LegendChip(icon: Icons.wb_twilight, color: AppColors.sunPartial, textColor: const Color(0xFF8A5600), label: s.partialSun),
              _LegendChip(icon: Icons.beach_access_outlined, color: AppColors.shadeBorder, textColor: AppColors.shadeCool, label: s.shade),
              _LegendChip(icon: Icons.album_outlined, color: AppColors.textSecondary, textColor: AppColors.textSecondary, label: s.unavailable),
            ],
          ),
          const SizedBox(height: 12),

          SizedBox(
            height: 54,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.btnDark,
                foregroundColor: Colors.white,
                shape: const StadiumBorder(),
                elevation: 0,
              ),
              onPressed: () {
                final target = active.seats.firstWhere(
                  (seat) => seat.id == ctrl.selectedSeatId,
                  orElse: () => active.seats.firstWhere((seat) => !seat.isDriver),
                );
                ctrl.selectSeat(target);
              },
              child: Text(
                isAr
                    ? 'تفاصيل المقعد (${ctrl.selectedSeatId ?? "2A"})'
                    : 'Seat Details (${ctrl.selectedSeatId ?? "2A"})',
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendChip extends StatelessWidget {
  final IconData icon;
  final Color color;
  final Color textColor;
  final String label;

  const _LegendChip({
    required this.icon,
    required this.color,
    required this.textColor,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 4),
        Text(label, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: textColor)),
      ],
    );
  }
}
