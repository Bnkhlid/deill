import 'package:flutter/material.dart';
import '../models/app_models.dart';
import '../services/analytics_service.dart';
import '../services/notifications_service.dart';
import '../state/app_controller.dart';
import '../theme/tokens.dart';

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
  bool _permGranted = false;
  List<NotificationItem> _inbox = [];
  List<ScheduledAlertInfo> _scheduled = [];
  String? _feedback;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final perm = await NotificationsService.isPermissionGranted();
    final items = await NotificationsService.loadInbox();
    final sched = await NotificationsService.getScheduledAlerts();
    if (!mounted) return;
    setState(() {
      _permGranted = perm;
      _inbox = items;
      _scheduled = sched;
    });
    widget.ctrl.setUnreadCount(items.where((n) => !n.read).length);
  }

  void _showToast(String msg) {
    setState(() => _feedback = msg);
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) setState(() => _feedback = null);
    });
  }

  Future<void> _requestPerm() async {
    final ok = await NotificationsService.requestPermission();
    final isAr = widget.ctrl.isRTL;
    if (ok) {
      widget.ctrl.updatePrefs(widget.ctrl.prefs.copyWith(notificationsEnabled: true));
      _showToast(isAr ? 'تم تفعيل الإشعارات بنجاح!' : 'Notifications enabled!');
    } else {
      _showToast(isAr ? 'يرجى تفعيل الإشعارات من إعدادات الجهاز.' : 'Allow notifications in settings.');
    }
    _refresh();
  }

  Future<void> _scheduleNow() async {
    final count = await widget.ctrl.scheduleCurrentRouteAlerts();
    await AnalyticsService.trackEvent(
      'notification_scheduled',
      params: {'count': count},
      userId: widget.ctrl.user?.uid,
      enabled: widget.ctrl.prefs.analyticsEnabled,
    );
    await _refresh();
    final isAr = widget.ctrl.isRTL;
    final routeLabel = isAr
        ? '${widget.ctrl.fromPlace.nameAr} ← ${widget.ctrl.toPlace.nameAr}'
        : '${widget.ctrl.fromPlace.nameEn} → ${widget.ctrl.toPlace.nameEn}';
    _showToast(
      count > 0
          ? (isAr ? 'تمت جدولة $count تنبيهات لرحلة $routeLabel' : 'Scheduled $count alert(s) for $routeLabel')
          : (isAr
              ? 'موعد الرحلة قريب جداً أو لا يوجد تحول للشمس — جرّب وقتاً لاحقاً.'
              : 'Departure is too close or has no sun shift — try a later time.'),
    );
  }

  Future<void> _sendTest() async {
    final ok = await NotificationsService.sendInstantTestNotification(widget.ctrl.isRTL);
    await AnalyticsService.trackEvent(
      'notification_tested',
      userId: widget.ctrl.user?.uid,
      enabled: widget.ctrl.prefs.analyticsEnabled,
    );
    await _refresh();
    final isAr = widget.ctrl.isRTL;
    _showToast(
      ok
          ? (isAr ? 'تم إرسال إشعار تجريبي حي!' : 'Live test notification sent!')
          : (isAr ? 'تمت إضافته للسجل — اسمح بالإشعارات لعرضه.' : 'Added to inbox — grant OS permission.'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.ctrl;
    final isAr = c.isRTL;
    final unread = _inbox.where((n) => !n.read).length;

    return Scaffold(
      backgroundColor: AppColors.bgCanvas,
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: AppColors.borderSubtle)),
              ),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () => Navigator.of(context).pop(),
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: AppColors.cardWhite,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.borderSubtle),
                      ),
                      child: const Icon(Icons.arrow_back, size: 20, color: AppColors.textPrimary),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isAr ? 'الإشعارات والتنبيهات' : 'Notifications & Alerts',
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          isAr
                              ? '$unread غير مقروء · ${_scheduled.length} مجدول'
                              : '$unread unread · ${_scheduled.length} scheduled',
                          style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  if (unread > 0)
                    GestureDetector(
                      onTap: () async {
                        final updated = await NotificationsService.markAllRead();
                        setState(() => _inbox = updated);
                        c.setUnreadCount(0);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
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
                ],
              ),
            ),

            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // OS Permission Banner
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: _permGranted ? Colors.white : const Color(0xFFFFF5E8),
                        borderRadius: BorderRadius.circular(AppRadius.lg),
                        border: Border.all(
                          color: _permGranted ? const Color(0xFFCBEBD6) : const Color(0xFFF5C493),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: _permGranted ? const Color(0xFFDFF5E7) : const Color(0xFFFFE4C7),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              _permGranted ? Icons.notifications : Icons.notifications_off_outlined,
                              size: 20,
                              color: _permGranted ? AppColors.ok : const Color(0xFFC25900),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _permGranted
                                      ? (isAr ? 'تنبيهات النظام مفعّلة' : 'System Notifications Enabled')
                                      : (isAr ? 'الإشعارات غير مفعّلة في الجهاز' : 'Notifications Disabled'),
                                  style: const TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  _permGranted
                                      ? (isAr
                                          ? 'ستصلك إشعارات قبل الانطلاق وقبل تحوّل الشمس.'
                                          : 'You will receive seat tips and turn sun-shift alerts.')
                                      : (isAr
                                          ? 'اسمح بالإشعارات ليصلك تنبيه عند تبدّل الشمس.'
                                          : 'Allow notifications to get sun-shift alerts.'),
                                  style: const TextStyle(color: AppColors.textSecondary, fontSize: 11.5),
                                ),
                              ],
                            ),
                          ),
                          if (!_permGranted)
                            GestureDetector(
                              onTap: _requestPerm,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                decoration: BoxDecoration(
                                  color: AppColors.btnDark,
                                  borderRadius: BorderRadius.circular(AppRadius.pill),
                                ),
                                child: Text(
                                  isAr ? 'تفعيل' : 'Enable',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),

                    if (_feedback != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: const Color(0xFF141414),
                          borderRadius: BorderRadius.circular(AppRadius.md),
                        ),
                        child: Text(
                          _feedback!,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),

                    // Smart Rules Card
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.cardWhite,
                        borderRadius: BorderRadius.circular(AppRadius.lg),
                        border: Border.all(color: AppColors.borderSubtle),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                isAr ? 'قواعد التنبيه الذكية' : 'Smart Alert Rules',
                                style: const TextStyle(
                                  color: AppColors.accentDim,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Switch(
                                value: c.prefs.notificationsEnabled,
                                onChanged: (v) {
                                  c.updatePrefs(c.prefs.copyWith(notificationsEnabled: v));
                                  setState(() {});
                                },
                                activeTrackColor: AppColors.accent,
                                thumbColor: const WidgetStatePropertyAll(Colors.white),
                              ),
                            ],
                          ),
                          const Divider(color: Color(0xFFF6ECE2)),
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      isAr ? 'تنبيه قبل موعد الرحلة' : 'Pre-departure Seat Alert',
                                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                                    ),
                                    Text(
                                      isAr ? 'يذكّرك بأفضل مقعد مظلل قبل الركوب' : 'Recommends coolest seat',
                                      style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                                    ),
                                  ],
                                ),
                              ),
                              Switch(
                                value: c.prefs.notifyBeforeDeparture,
                                onChanged: c.prefs.notificationsEnabled
                                    ? (v) {
                                        c.updatePrefs(c.prefs.copyWith(notifyBeforeDeparture: v));
                                        setState(() {});
                                      }
                                    : null,
                                activeTrackColor: AppColors.accent,
                                thumbColor: const WidgetStatePropertyAll(Colors.white),
                              ),
                            ],
                          ),
                          const Divider(color: Color(0xFFF6ECE2)),
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      isAr ? 'تنبيه منعطفات الشمس' : 'Route Turn Sun-Shift Alert',
                                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                                    ),
                                    Text(
                                      isAr ? 'ينبّهك عند انتقال الشمس من يمين ليسار' : 'Alerts when sun flips sides',
                                      style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                                    ),
                                  ],
                                ),
                              ),
                              Switch(
                                value: c.prefs.notifyBeforeTurn,
                                onChanged: c.prefs.notificationsEnabled
                                    ? (v) {
                                        c.updatePrefs(c.prefs.copyWith(notifyBeforeTurn: v));
                                        setState(() {});
                                      }
                                    : null,
                                activeTrackColor: AppColors.accent,
                                thumbColor: const WidgetStatePropertyAll(Colors.white),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            isAr ? 'وقت التذكير المسبق:' : 'Reminder lead time:',
                            style: const TextStyle(color: AppColors.textSecondary, fontSize: 11.5),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [10, 20, 30].map((m) {
                              final active = c.prefs.notifyLeadMinutes == m;
                              return Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 3),
                                  child: GestureDetector(
                                    onTap: () {
                                      c.updatePrefs(c.prefs.copyWith(notifyLeadMinutes: m));
                                      setState(() {});
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(vertical: 8),
                                      decoration: BoxDecoration(
                                        color: active ? AppColors.btnDark : AppColors.bgCanvas,
                                        borderRadius: BorderRadius.circular(AppRadius.pill),
                                        border: Border.all(
                                          color: active ? AppColors.btnDark : AppColors.borderStrong,
                                        ),
                                      ),
                                      alignment: Alignment.center,
                                      child: Text(
                                        isAr ? 'قبل $m دقيقة' : '$m min before',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: active ? Colors.white : AppColors.textSecondary,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: GestureDetector(
                                  onTap: _scheduleNow,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(vertical: 12),
                                    decoration: BoxDecoration(
                                      color: AppColors.btnDark,
                                      borderRadius: BorderRadius.circular(AppRadius.pill),
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      isAr ? 'جدولة للرحلة الحالية' : 'Schedule Current Trip',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: GestureDetector(
                                  onTap: _sendTest,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(vertical: 12),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFFEAD6),
                                      borderRadius: BorderRadius.circular(AppRadius.pill),
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      isAr ? 'إشعار تجريبي' : 'Test Alert',
                                      style: const TextStyle(
                                        color: AppColors.sunBright,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Scheduled Alerts Card
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.cardWhite,
                        borderRadius: BorderRadius.circular(AppRadius.lg),
                        border: Border.all(color: AppColors.borderSubtle),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                isAr
                                    ? 'المجدول في النظام (${_scheduled.length})'
                                    : 'Scheduled in OS (${_scheduled.length})',
                                style: const TextStyle(
                                  color: AppColors.accentDim,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              if (_scheduled.isNotEmpty)
                                GestureDetector(
                                  onTap: () async {
                                    await NotificationsService.cancelAllAlerts();
                                    await _refresh();
                                    _showToast(isAr ? 'تم إلغاء كل التنبيهات.' : 'Cleared.');
                                  },
                                  child: Text(
                                    isAr ? 'إلغاء الكل' : 'Cancel all',
                                    style: const TextStyle(
                                      color: AppColors.sunDirect,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          if (_scheduled.isEmpty)
                            Text(
                              isAr
                                  ? 'لا توجد تنبيهات مجدولة حالياً.'
                                  : 'No scheduled OS alerts right now.',
                              style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                            )
                          else
                            ..._scheduled.map((al) => Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: AppColors.bgElevated,
                                      borderRadius: BorderRadius.circular(AppRadius.md),
                                      border: Border.all(color: AppColors.borderSubtle),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          al.title,
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w800,
                                            color: AppColors.textPrimary,
                                          ),
                                        ),
                                        Text(
                                          al.body,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                )),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Inbox
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.cardWhite,
                        borderRadius: BorderRadius.circular(AppRadius.lg),
                        border: Border.all(color: AppColors.borderSubtle),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                isAr ? 'سجل الإشعارات' : 'Activity Inbox',
                                style: const TextStyle(
                                  color: AppColors.accentDim,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              if (_inbox.isNotEmpty)
                                GestureDetector(
                                  onTap: () async {
                                    final updated = await NotificationsService.clearInbox();
                                    setState(() => _inbox = updated);
                                    c.setUnreadCount(0);
                                  },
                                  child: Text(
                                    isAr ? 'مسح السجل' : 'Clear',
                                    style: const TextStyle(
                                      color: AppColors.sunDirect,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          if (_inbox.isEmpty)
                            Text(
                              isAr ? 'صندوق الإشعارات فارغ حالياً.' : 'Inbox is empty.',
                              style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                            )
                          else
                            ..._inbox.map((item) => Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: GestureDetector(
                                    onTap: () async {
                                      if (item.read) return;
                                      final updated = await NotificationsService.markRead(item.id);
                                      setState(() => _inbox = updated);
                                      c.setUnreadCount(updated.where((n) => !n.read).length);
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: item.read ? Colors.white : const Color(0xFFFFF9F3),
                                        borderRadius: BorderRadius.circular(AppRadius.md),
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
                                            width: 36,
                                            height: 36,
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFFFEAD6),
                                              borderRadius: BorderRadius.circular(10),
                                            ),
                                            child: Icon(
                                              item.category == NotificationCategory.departure
                                                  ? Icons.schedule
                                                  : Icons.wb_sunny_outlined,
                                              size: 18,
                                              color: AppColors.accentDim,
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  children: [
                                                    Expanded(
                                                      child: Text(
                                                        isAr ? item.titleAr : item.titleEn,
                                                        style: const TextStyle(
                                                          fontSize: 13,
                                                          fontWeight: FontWeight.w800,
                                                          color: AppColors.textPrimary,
                                                        ),
                                                      ),
                                                    ),
                                                    if (!item.read)
                                                      Container(
                                                        width: 8,
                                                        height: 8,
                                                        decoration: const BoxDecoration(
                                                          color: AppColors.sunDirect,
                                                          shape: BoxShape.circle,
                                                        ),
                                                      ),
                                                  ],
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  isAr ? item.bodyAr : item.bodyEn,
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    color: AppColors.textSecondary,
                                                  ),
                                                ),
                                                const SizedBox(height: 3),
                                                Text(
                                                  formatTimeDisplay(
                                                    DateTime.parse(item.createdAtIso),
                                                    c.prefs.timeFormat,
                                                    isAr,
                                                  ),
                                                  style: const TextStyle(
                                                    fontSize: 10.5,
                                                    color: AppColors.textMuted,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                )),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
