import 'dart:async';
import 'package:flutter/material.dart';
import '../models/app_models.dart';
import '../services/notifications_service.dart';
import '../state/app_controller.dart';
import '../theme/tokens.dart';

enum _InboxFilter { all, unread, push, trips }

class NotificationsScreen extends StatefulWidget {
  final AppController ctrl;

  const NotificationsScreen({super.key, required this.ctrl});

  static Future<void> open(BuildContext context, AppController ctrl) {
    return Navigator.of(context).push(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => Directionality(
          textDirection: ctrl.textDirection,
          child: NotificationsScreen(ctrl: ctrl),
        ),
      ),
    );
  }

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<NotificationItem> _inbox = [];
  _InboxFilter _filter = _InboxFilter.all;
  StreamSubscription<void>? _updatesSub;

  @override
  void initState() {
    super.initState();
    _refresh();
    _updatesSub = NotificationsService.inboxUpdates.listen((_) => _refresh());
  }

  @override
  void dispose() {
    _updatesSub?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    final items = await NotificationsService.loadInbox();
    if (!mounted) return;
    setState(() => _inbox = items);
    widget.ctrl.setUnreadCount(items.where((n) => !n.read).length);
  }

  List<NotificationItem> get _filteredInbox {
    switch (_filter) {
      case _InboxFilter.all:
        return _inbox;
      case _InboxFilter.unread:
        return _inbox.where((n) => !n.read).toList();
      case _InboxFilter.push:
        return _inbox
            .where((n) => n.category == NotificationCategory.system)
            .toList();
      case _InboxFilter.trips:
        return _inbox
            .where((n) => n.category != NotificationCategory.system)
            .toList();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.ctrl;
    final isAr = c.isRTL;
    final unread = _inbox.where((n) => !n.read).length;
    final items = _filteredInbox;

    return Scaffold(
      backgroundColor: AppColors.bgCanvas,
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              decoration: const BoxDecoration(
                color: AppColors.cardWhite,
                border:
                    Border(bottom: BorderSide(color: AppColors.borderSubtle)),
              ),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () => Navigator.of(context).pop(),
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: AppColors.bgCanvas,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.borderSubtle),
                      ),
                      child: const Icon(Icons.arrow_back,
                          size: 20, color: AppColors.textPrimary),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isAr ? 'الإشعارات' : 'Notifications',
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          unread > 0
                              ? (isAr
                                  ? '$unread إشعارات غير مقروءة'
                                  : '$unread unread notifications')
                              : (isAr
                                  ? 'كل الإشعارات مقروءة'
                                  : 'All caught up'),
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (unread > 0)
                    GestureDetector(
                      onTap: () async {
                        final updated =
                            await NotificationsService.markAllRead();
                        setState(() => _inbox = updated);
                        c.setUnreadCount(0);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 7),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFEAD6),
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                        child: Text(
                          isAr ? 'قراءة الكل' : 'Mark read',
                          style: const TextStyle(
                            color: AppColors.sunBright,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  if (_inbox.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: () async {
                        final updated = await NotificationsService.clearInbox();
                        setState(() => _inbox = updated);
                        c.setUnreadCount(0);
                      },
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: AppColors.bgCanvas,
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.borderSubtle),
                        ),
                        child: const Icon(Icons.delete_outline,
                            size: 18, color: AppColors.sunDirect),
                      ),
                    ),
                  ],
                ],
              ),
            ),

            // Filter Pills
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
              child: Row(
                children: [
                  _FilterChip(
                    label: isAr ? 'الكل (${_inbox.length})' : 'All (${_inbox.length})',
                    active: _filter == _InboxFilter.all,
                    onTap: () => setState(() => _filter = _InboxFilter.all),
                  ),
                  const SizedBox(width: 8),
                  _FilterChip(
                    label: isAr ? 'غير مقروء ($unread)' : 'Unread ($unread)',
                    active: _filter == _InboxFilter.unread,
                    onTap: () => setState(() => _filter = _InboxFilter.unread),
                  ),
                  const SizedBox(width: 8),
                  _FilterChip(
                    label: isAr ? 'إشعارات الإدارة' : 'Push Alerts',
                    active: _filter == _InboxFilter.push,
                    onTap: () => setState(() => _filter = _InboxFilter.push),
                  ),
                  const SizedBox(width: 8),
                  _FilterChip(
                    label: isAr ? 'تنبيهات الرحلات' : 'Trip Alerts',
                    active: _filter == _InboxFilter.trips,
                    onTap: () => setState(() => _filter = _InboxFilter.trips),
                  ),
                ],
              ),
            ),

            // Notifications List
            Expanded(
              child: items.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 72,
                              height: 72,
                              decoration: const BoxDecoration(
                                color: Color(0xFFFFF3E8),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.notifications_none_rounded,
                                size: 36,
                                color: AppColors.accent,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              isAr
                                  ? 'لا توجد إشعارات حالياً'
                                  : 'No notifications yet',
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              isAr
                                  ? 'ستظهر هنا تنبيهات الشمس وإشعارات الإدارة فور وصولها.'
                                  : 'Trip sun alerts and push announcements will appear here.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 12.5,
                                height: 1.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _refresh,
                      color: AppColors.accent,
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
                        itemCount: items.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, idx) {
                          final item = items[idx];
                          final style = _styleForCategory(item.category);
                          DateTime? parsedDate;
                          try {
                            parsedDate = DateTime.parse(item.createdAtIso);
                          } catch (_) {}

                          return GestureDetector(
                            onTap: () async {
                              if (item.read) return;
                              final updated =
                                  await NotificationsService.markRead(item.id);
                              setState(() => _inbox = updated);
                              c.setUnreadCount(
                                  updated.where((n) => !n.read).length);
                            },
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: item.read
                                    ? AppColors.cardWhite
                                    : const Color(0xFFFFF9F2),
                                borderRadius: BorderRadius.circular(AppRadius.lg),
                                border: Border.all(
                                  color: item.read
                                      ? AppColors.borderSubtle
                                      : const Color(0xFFF5C493),
                                ),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    width: 42,
                                    height: 42,
                                    decoration: BoxDecoration(
                                      color: style.bg,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Icon(style.icon,
                                        size: 20, color: style.fg),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 2),
                                              decoration: BoxDecoration(
                                                color: style.bg,
                                                borderRadius:
                                                    BorderRadius.circular(
                                                        AppRadius.pill),
                                              ),
                                              child: Text(
                                                isAr
                                                    ? style.badgeAr
                                                    : style.badgeEn,
                                                style: TextStyle(
                                                  color: style.fg,
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                            ),
                                            const Spacer(),
                                            if (parsedDate != null)
                                              Text(
                                                formatTimeDisplay(
                                                  parsedDate,
                                                  c.prefs.timeFormat,
                                                  isAr,
                                                ),
                                                style: const TextStyle(
                                                  fontSize: 10.5,
                                                  color: AppColors.textMuted,
                                                ),
                                              ),
                                            if (!item.read) ...[
                                              const SizedBox(width: 6),
                                              Container(
                                                width: 8,
                                                height: 8,
                                                decoration:
                                                    const BoxDecoration(
                                                  color: AppColors.sunDirect,
                                                  shape: BoxShape.circle,
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          isAr ? item.titleAr : item.titleEn,
                                          style: TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: item.read
                                                ? FontWeight.w700
                                                : FontWeight.w800,
                                            color: AppColors.textPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          isAr ? item.bodyAr : item.bodyEn,
                                          style: const TextStyle(
                                            fontSize: 12.2,
                                            color: AppColors.textSecondary,
                                            height: 1.4,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  _CategoryStyle _styleForCategory(NotificationCategory cat) {
    switch (cat) {
      case NotificationCategory.system:
        return const _CategoryStyle(
          icon: Icons.campaign_rounded,
          bg: Color(0xFFFFEAD6),
          fg: AppColors.sunBright,
          badgeAr: 'إشعار مباشر',
          badgeEn: 'Push',
        );
      case NotificationCategory.departure:
        return const _CategoryStyle(
          icon: Icons.schedule_rounded,
          bg: Color(0xFFE8F4FF),
          fg: Color(0xFF1A73E8),
          badgeAr: 'موعد الانطلاق',
          badgeEn: 'Departure',
        );
      case NotificationCategory.turnShift:
        return const _CategoryStyle(
          icon: Icons.wb_sunny_outlined,
          bg: Color(0xFFFFF3E0),
          fg: Color(0xFFE65100),
          badgeAr: 'تبدّل الشمس',
          badgeEn: 'Sun Shift',
        );
      case NotificationCategory.sunTip:
        return const _CategoryStyle(
          icon: Icons.tips_and_updates_outlined,
          bg: Color(0xFFE8F7EE),
          fg: AppColors.ok,
          badgeAr: 'نصيحة ذكية',
          badgeEn: 'Smart Tip',
        );
    }
  }
}

class _CategoryStyle {
  final IconData icon;
  final Color bg;
  final Color fg;
  final String badgeAr;
  final String badgeEn;

  const _CategoryStyle({
    required this.icon,
    required this.bg,
    required this.fg,
    required this.badgeAr,
    required this.badgeEn,
  });
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: active ? AppColors.btnDark : AppColors.cardWhite,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(
            color: active ? AppColors.btnDark : AppColors.borderSubtle,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? Colors.white : AppColors.textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
