import 'package:flutter/material.dart';
import '../i18n/translations.dart';
import '../models/app_models.dart';
import '../theme/tokens.dart';

class BottomNav extends StatelessWidget {
  final MainTab activeTab;
  final AppStrings strings;
  final bool isRTL;
  final ValueChanged<MainTab> onSelectTab;

  const BottomNav({
    super.key,
    required this.activeTab,
    required this.strings,
    required this.isRTL,
    required this.onSelectTab,
  });

  @override
  Widget build(BuildContext context) {
    final items = [
      (tab: MainTab.plan, label: strings.tabPlan, icon: Icons.near_me_outlined),
      (tab: MainTab.seats, label: strings.tabSeats, icon: Icons.directions_bus_outlined),
      (tab: MainTab.timeline, label: strings.tabTimeline, icon: Icons.calendar_today_outlined),
      (tab: MainTab.saved, label: strings.tabSaved, icon: Icons.bookmark_border),
      (tab: MainTab.settings, label: strings.tabSettings, icon: Icons.settings_outlined),
    ];

    final bottomPad = MediaQuery.of(context).padding.bottom;

    return Container(
      color: AppColors.bgCanvas,
      padding: EdgeInsets.fromLTRB(16, 6, 16, bottomPad > 12 ? bottomPad : 12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        decoration: BoxDecoration(
          color: AppColors.cardWhite,
          borderRadius: BorderRadius.circular(AppRadius.xl),
          border: Border.all(color: AppColors.borderSubtle),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF784614).withValues(alpha: 0.06),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: items.map((item) {
            final active = item.tab == activeTab;
            return InkWell(
              borderRadius: BorderRadius.circular(AppRadius.pill),
              onTap: () => onSelectTab(item.tab),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: active
                    ? const EdgeInsets.symmetric(horizontal: 13, vertical: 8)
                    : const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: active ? AppColors.btnDark : Colors.transparent,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: active
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(item.icon, size: 18, color: Colors.white),
                          const SizedBox(width: 5),
                          Text(
                            item.label,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      )
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(item.icon, size: 19, color: AppColors.textSecondary),
                          const SizedBox(height: 2),
                          Text(
                            item.label,
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}
