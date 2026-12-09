import 'package:flutter/material.dart';
import '../models/app_models.dart';
import '../services/analytics_service.dart';
import '../state/app_controller.dart';
import '../theme/tokens.dart';
import '../widgets/live_compass_sheet.dart';
import '../widgets/vehicle_seat_map.dart';

class VehicleSeatsScreen extends StatelessWidget {
  final AppController ctrl;

  const VehicleSeatsScreen({super.key, required this.ctrl});

  @override
  Widget build(BuildContext context) {
    final analyses = ctrl.analyses;
    if (analyses.isEmpty) {
      return Center(
          child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.event_seat_outlined,
                    size: 44, color: AppColors.textMuted),
                const SizedBox(height: 12),
                Text(ctrl.s.emptySeatsTitle,
                    style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary)),
                const SizedBox(height: 8),
                Text(ctrl.s.emptySeatsBody,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.textSecondary)),
                const SizedBox(height: 16),
                ElevatedButton(
                    onPressed: ctrl.isCheckingRoute ? null : ctrl.checkSunlight,
                    child: Text(ctrl.s.checkSunlight))
              ])));
    }
    final idx = ctrl.selectedSegIdx.clamp(0, analyses.length - 1);
    final active = analyses[idx];
    final isAr = ctrl.isRTL;
    final s = ctrl.s;

    final sideTitle = active.isAfterSunset
        ? s.noDirectSun
        : active.isOverhead
            ? s.mostlyShaded
            : active.sunSide == SunSide.right
                ? (isAr
                    ? 'الشمس على الجهة اليمنى — اختار اليسار'
                    : 'Sun on right — pick left seats')
                : active.sunSide == SunSide.left
                    ? (isAr
                        ? 'الشمس على الجهة اليسرى — اختار اليمين'
                        : 'Sun on left — pick right seats')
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
                      style: const TextStyle(
                          color: AppColors.textSecondary, fontSize: 12),
                    ),
                  ],
                ),
              ),
              GestureDetector(
                onTap: () => LiveCompassSheet.show(context, ctrl),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFEAD6),
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.explore_outlined,
                          size: 16, color: AppColors.sunBright),
                      const SizedBox(width: 4),
                      Text(
                        isAr ? 'البوصلة' : 'Compass',
                        style: const TextStyle(
                          color: AppColors.sunBright,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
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
                  child: const Icon(Icons.calendar_today_outlined,
                      size: 18, color: AppColors.sunDirect),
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
                        border: act
                            ? Border.all(color: AppColors.borderSubtle)
                            : null,
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        s.vehicleLabel(v),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: act ? FontWeight.w800 : FontWeight.w600,
                          color: act
                              ? AppColors.textPrimary
                              : AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 10),

          // Per-side curtain toggles so shaded window seats update immediately when curtains are closed
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () => ctrl.setLeftCurtainClosed(!ctrl.leftCurtainClosed),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
                    decoration: BoxDecoration(
                      color: ctrl.leftCurtainClosed
                          ? AppColors.btnDark
                          : AppColors.cardWhite,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      border: Border.all(
                        color: ctrl.leftCurtainClosed
                            ? AppColors.btnDark
                            : AppColors.borderSubtle,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          ctrl.leftCurtainClosed
                              ? Icons.curtains_closed_outlined
                              : Icons.curtains_outlined,
                          size: 15,
                          color: ctrl.leftCurtainClosed
                              ? Colors.white
                              : AppColors.textSecondary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          isAr ? 'ستارة اليسار' : 'Left Curtain',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: ctrl.leftCurtainClosed
                                ? Colors.white
                                : AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: GestureDetector(
                  onTap: () =>
                      ctrl.setRightCurtainClosed(!ctrl.rightCurtainClosed),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
                    decoration: BoxDecoration(
                      color: ctrl.rightCurtainClosed
                          ? AppColors.btnDark
                          : AppColors.cardWhite,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      border: Border.all(
                        color: ctrl.rightCurtainClosed
                            ? AppColors.btnDark
                            : AppColors.borderSubtle,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          ctrl.rightCurtainClosed
                              ? Icons.curtains_closed_outlined
                              : Icons.curtains_outlined,
                          size: 15,
                          color: ctrl.rightCurtainClosed
                              ? Colors.white
                              : AppColors.textSecondary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          isAr ? 'ستارة اليمين' : 'Right Curtain',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: ctrl.rightCurtainClosed
                                ? Colors.white
                                : AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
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
                      padding: const EdgeInsets.symmetric(
                          horizontal: 13, vertical: 7),
                      decoration: BoxDecoration(
                        color: isSel
                            ? const Color(0xFFFFEAD6)
                            : AppColors.cardWhite,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        border: Border.all(
                          color: isSel
                              ? AppColors.sunDirect
                              : AppColors.borderSubtle,
                        ),
                      ),
                      child: Text(
                        lbl,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: isSel ? FontWeight.w800 : FontWeight.w600,
                          color: isSel
                              ? AppColors.sunBright
                              : AppColors.textSecondary,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 10),
          ],

          if (ctrl.hasShiftAcrossTrip) ...[
            GestureDetector(
              onTap: () => ctrl.setTab(MainTab.timeline),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFEAD6),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.alt_route,
                        size: 15, color: AppColors.accentDim),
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
            onSelectSeat: ctrl.inspectSeat,
            sunroofOpen: ctrl.sunroofOpen,
            tinted: ctrl.tinted,
            onSunroofChanged: (v) => ctrl.setVehicleConditions(roofOpen: v),
            onTintChanged: (v) => ctrl.setVehicleConditions(glassTinted: v),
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
                  style: const TextStyle(
                      color: AppColors.textSecondary, fontSize: 12),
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
              _LegendChip(
                  icon: Icons.wb_sunny,
                  color: AppColors.sunDirect,
                  textColor: AppColors.sunBright,
                  label: s.directSun),
              _LegendChip(
                  icon: Icons.wb_twilight,
                  color: AppColors.sunPartial,
                  textColor: const Color(0xFF8A5600),
                  label: s.partialSun),
              _LegendChip(
                  icon: Icons.beach_access_outlined,
                  color: AppColors.shadeBorder,
                  textColor: AppColors.shadeCool,
                  label: s.shade),
              _LegendChip(
                  icon: Icons.album_outlined,
                  color: AppColors.textSecondary,
                  textColor: AppColors.textSecondary,
                  label: s.unavailable),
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
                final matching = active.seats.where((seat) =>
                    seat.id == ctrl.selectedSeatId &&
                    !seat.isDriver &&
                    seat.exposure != SeatExposure.unavailable);
                final candidates = active.seats.where((seat) =>
                    !seat.isDriver &&
                    seat.exposure != SeatExposure.unavailable);
                final target = matching.isNotEmpty
                    ? matching.first
                    : (candidates.isNotEmpty ? candidates.first : null);
                if (target != null) ctrl.inspectSeat(target);
              },
              child: Text(
                isAr
                    ? 'تفاصيل المقعد (${ctrl.selectedSeatId ?? "—"})'
                    : 'Seat Details (${ctrl.selectedSeatId ?? "—"})',
                style:
                    const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
              ),
            ),
          ),
          const SizedBox(height: 12),
          _ShadeFeedbackCard(
            isAr: isAr,
            onFeedback: (accurate) {
              ctrl.recordShadeFeedback(
                accurate: accurate,
                altitudeDeg: active.solarAltitudeDeg.toDouble(),
                relativeAngleDeg: active.relativeAngleDeg.toDouble(),
              );
              AnalyticsService.trackEvent(
                'shade_feedback',
                params: {
                  'accurate': accurate,
                  'vehicle': ctrl.vehicle.name,
                  'sunSide': active.sunSide.name,
                },
                userId: ctrl.user?.uid,
                enabled: ctrl.prefs.analyticsEnabled,
              );
            },
          ),
        ],
      ),
    );
  }
}

class _ShadeFeedbackCard extends StatefulWidget {
  final bool isAr;
  final ValueChanged<bool> onFeedback;

  const _ShadeFeedbackCard({required this.isAr, required this.onFeedback});

  @override
  State<_ShadeFeedbackCard> createState() => _ShadeFeedbackCardState();
}

class _ShadeFeedbackCardState extends State<_ShadeFeedbackCard> {
  bool? _voted;

  @override
  Widget build(BuildContext context) {
    final isAr = widget.isAr;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.cardWhite,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: _voted != null
          ? Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.check_circle_outline,
                    size: 16, color: AppColors.ok),
                const SizedBox(width: 6),
                Text(
                  isAr
                      ? 'شكراً! تقييمك يساعدنا في تحسين دقة الظل.'
                      : 'Thanks! Your feedback improves shade accuracy.',
                  style: const TextStyle(
                    color: AppColors.ok,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            )
          : Row(
              children: [
                Expanded(
                  child: Text(
                    isAr
                        ? 'هل كانت توصية الظل دقيقة؟'
                        : 'Was the shade tip accurate?',
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                GestureDetector(
                  onTap: () {
                    setState(() => _voted = true);
                    widget.onFeedback(true);
                  },
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE8F7EE),
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Text(
                      isAr ? '👍 دقيقة' : '👍 Yes',
                      style: const TextStyle(
                        color: AppColors.ok,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                GestureDetector(
                  onTap: () {
                    setState(() => _voted = false);
                    widget.onFeedback(false);
                  },
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF0EE),
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Text(
                      isAr ? '👎 لا' : '👎 No',
                      style: const TextStyle(
                        color: AppColors.sunDirect,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                      ),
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
        Text(label,
            style: TextStyle(
                fontSize: 11.5, fontWeight: FontWeight.w700, color: textColor)),
      ],
    );
  }
}
