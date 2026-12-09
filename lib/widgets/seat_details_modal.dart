import 'package:flutter/material.dart';
import '../i18n/translations.dart';
import '../models/app_models.dart';
import '../theme/tokens.dart';

class SeatDetailsModal extends StatelessWidget {
  final SeatResult seat;
  final List<SegmentSunlightAnalysis> allAnalyses;
  final AppStrings strings;
  final bool isRTL;
  final VoidCallback onClose;
  final VoidCallback onChooseSeat;

  const SeatDetailsModal({
    super.key,
    required this.seat,
    required this.allAnalyses,
    required this.strings,
    required this.isRTL,
    required this.onClose,
    required this.onChooseSeat,
  });

  static Future<void> show(
    BuildContext context, {
    required SeatResult seat,
    required List<SegmentSunlightAnalysis> allAnalyses,
    required AppStrings strings,
    required bool isRTL,
    required VoidCallback onClose,
    required VoidCallback onChooseSeat,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => Directionality(
        textDirection: isRTL ? TextDirection.rtl : TextDirection.ltr,
        child: SeatDetailsModal(
          seat: seat,
          allAnalyses: allAnalyses,
          strings: strings,
          isRTL: isRTL,
          onClose: () {
            Navigator.of(context).pop();
            onClose();
          },
          onChooseSeat: () {
            Navigator.of(context).pop();
            onChooseSeat();
          },
        ),
      ),
    );
  }

  Color _expColor(SeatExposure exp) {
    switch (exp) {
      case SeatExposure.direct:
        return AppColors.sunBright;
      case SeatExposure.partial:
        return AppColors.sunPartial;
      case SeatExposure.unavailable:
        return AppColors.textMuted;
      case SeatExposure.shade:
        return AppColors.shadeCool;
    }
  }

  Color _expBg(SeatExposure exp) {
    switch (exp) {
      case SeatExposure.direct:
        return AppColors.sunBg;
      case SeatExposure.partial:
        return AppColors.sunPartialBg;
      case SeatExposure.unavailable:
        return AppColors.unavailBg;
      case SeatExposure.shade:
        return AppColors.shadeSeat;
    }
  }

  String _expLabel(SeatExposure exp) {
    switch (exp) {
      case SeatExposure.direct:
        return strings.directSun;
      case SeatExposure.partial:
        return strings.partialSun;
      case SeatExposure.unavailable:
        return strings.unavailable;
      case SeatExposure.shade:
        return strings.shade;
    }
  }

  @override
  Widget build(BuildContext context) {
    final badgeColor = _expColor(seat.exposure);
    final badgeBg = _expBg(seat.exposure);
    final seatTag = seat.isDriver
        ? strings.driverSeatNote
        : seat.isJumpSeat
            ? strings.jumpSeatTag
            : seat.isRearBench
                ? strings.rearBenchTag
                : seat.isWindow
                    ? strings.windowTag
                    : strings.aisleTag;

    final bottomPad = MediaQuery.of(context).viewPadding.bottom;

    return Container(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomPad),
      decoration: const BoxDecoration(
        color: AppColors.bgSurface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
        border: Border(top: BorderSide(color: AppColors.borderStrong)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${strings.seatDetailsTitle} · ${seat.id}',
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      seatTag,
                      style: const TextStyle(
                          color: AppColors.textSecondary, fontSize: 13),
                    ),
                  ],
                ),
              ),
              GestureDetector(
                onTap: onClose,
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: const BoxDecoration(
                    color: AppColors.bgElevated,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.close,
                      size: 20, color: AppColors.textPrimary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: badgeBg,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: badgeColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _expLabel(seat.exposure),
                  style: TextStyle(
                    color: badgeColor,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  isRTL ? seat.explanationAr : seat.explanationEn,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 13.5,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            strings.exposureAcrossTrip,
            style: const TextStyle(
              color: AppColors.textMuted,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 200),
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: allAnalyses.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (_, idx) {
                final seg = allAnalyses[idx];
                final match = seg.seats.where((s) => s.id == seat.id);
                final exp = match.isNotEmpty
                    ? match.first.exposure
                    : SeatExposure.shade;
                final startLbl =
                    isRTL ? seg.segment.startNameAr : seg.segment.startNameEn;
                final endLbl =
                    isRTL ? seg.segment.endNameAr : seg.segment.endNameEn;

                return Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF6EE),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    border: Border.all(color: AppColors.borderSubtle),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${idx + 1}. $startLbl → $endLbl',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: AppColors.textSecondary, fontSize: 13),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _expLabel(exp),
                        style: TextStyle(
                          color: _expColor(exp),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 50,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.btnDark,
                foregroundColor: Colors.white,
                shape: const StadiumBorder(),
                elevation: 0,
              ),
              onPressed:
                  seat.isDriver || seat.exposure == SeatExposure.unavailable
                      ? onClose
                      : onChooseSeat,
              child: Text(
                seat.isDriver || seat.exposure == SeatExposure.unavailable
                    ? strings.close
                    : strings.chooseThisSeat,
                style: const TextStyle(
                    fontSize: 14.5, fontWeight: FontWeight.w700),
              ),
            ),
          ),
            ],
          ),
        ),
      ),
    );
  }
}
