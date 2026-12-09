import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../firebase/auth_service.dart';
import '../models/app_models.dart';
import '../services/analytics_service.dart';
import '../storage/local_store.dart';
import '../services/notifications_service.dart';
import '../services/remote_config_service.dart';
import '../state/app_controller.dart';
import '../theme/tokens.dart';

class SettingsScreen extends StatefulWidget {
  final AppController ctrl;
  final VoidCallback onOpenNotifications;

  const SettingsScreen({
    super.key,
    required this.ctrl,
    required this.onOpenNotifications,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _permGranted = false;
  List<ScheduledAlertInfo> _scheduled = [];
  bool _deleting = false;
  String? _toast;
  bool _editingName = false;
  final _nameCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadNotificationState();
    _nameCtrl.text = widget.ctrl.user?.displayName ?? '';
  }

  Future<void> _loadNotificationState() async {
    final perm = await NotificationsService.isPermissionGranted();
    final sched = await NotificationsService.getScheduledAlerts();
    if (!mounted) return;
    setState(() {
      _permGranted = perm;
      _scheduled = sched;
    });
  }

  Future<void> _requestNotifPermission() async {
    final ok = await NotificationsService.requestPermission();
    final isAr = widget.ctrl.isRTL;
    if (ok) {
      widget.ctrl
          .updatePrefs(widget.ctrl.prefs.copyWith(notificationsEnabled: true));
      _showToast(isAr ? 'تم تفعيل الإشعارات بنجاح!' : 'Notifications enabled!');
    } else {
      _showToast(isAr
          ? 'يرجى تفعيل الإشعارات من إعدادات الجهاز.'
          : 'Allow notifications in device settings.');
    }
    await _loadNotificationState();
  }

  Future<void> _scheduleCurrentTrip() async {
    final isAr = widget.ctrl.isRTL;
    if (!widget.ctrl.prefs.notificationsEnabled) {
      widget.ctrl
          .updatePrefs(widget.ctrl.prefs.copyWith(notificationsEnabled: true));
    }
    int count;
    try {
      count = await widget.ctrl.scheduleCurrentRouteAlerts();
    } catch (_) {
      _showToast(isAr
          ? 'تعذر جدولة التنبيهات. تحقق من إذن الإشعارات.'
          : 'Could not schedule alerts. Check permission.');
      await _loadNotificationState();
      return;
    }
    await AnalyticsService.trackEvent(
      'notification_scheduled',
      params: {'count': count},
      userId: widget.ctrl.user?.uid,
      enabled: widget.ctrl.prefs.analyticsEnabled,
    );
    await _loadNotificationState();
    final routeLabel = isAr
        ? '${widget.ctrl.fromPlace.nameAr} ← ${widget.ctrl.toPlace.nameAr}'
        : '${widget.ctrl.fromPlace.nameEn} → ${widget.ctrl.toPlace.nameEn}';
    final isPast = widget.ctrl.departureDate
        .subtract(Duration(minutes: widget.ctrl.prefs.notifyLeadMinutes))
        .isBefore(DateTime.now());
    _showToast(
      count > 0
          ? (isAr
              ? 'تمت جدولة $count تنبيهات لرحلة $routeLabel'
              : 'Scheduled $count alert(s) for $routeLabel')
          : isPast
              ? (isAr
                  ? 'موعد الانطلاق المحدد قد مضى — اختر وقتاً قادماً في شاشة الخطة ثم أعد الجدولة.'
                  : 'Selected departure time has passed — pick a future time on Plan screen.')
              : (isAr
                  ? 'لا توجد منبهات إضافية مطلوبة لهذه الرحلة.'
                  : 'No additional alerts needed for this route.'),
    );
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  void _showToast(String msg) {
    setState(() => _toast = msg);
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) setState(() => _toast = null);
    });
  }

  Future<void> _confirmSignOut() async {
    final isAr = widget.ctrl.isRTL;
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
              title: Text(isAr ? 'تسجيل الخروج؟' : 'Sign out?'),
              content: Text(isAr
                  ? 'هل تريد تسجيل الخروج من حسابك؟'
                  : 'Do you want to sign out of your account?'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: Text(isAr ? 'إلغاء' : 'Cancel')),
                TextButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: Text(isAr ? 'تسجيل الخروج' : 'Sign out')),
              ],
            ));
    if (confirmed != true) return;
    try {
      await AuthService.signOutAccount();
    } catch (_) {
      if (mounted) {
        _showToast(isAr
            ? 'تعذر تسجيل الخروج. حاول مرة أخرى.'
            : 'Sign out failed. Please try again.');
      }
    }
  }

  Future<void> _saveName() async {
    if (_nameCtrl.text.trim().isEmpty) return;
    final isAr = widget.ctrl.isRTL;
    try {
      await AuthService.updateAccountDisplayName(_nameCtrl.text);
      setState(() => _editingName = false);
      _showToast(isAr ? 'تم تحديث اسم الحساب بنجاح.' : 'Profile name updated.');
    } catch (_) {
      _showToast(
          isAr ? 'تعذر تحديث الاسم حالياً.' : 'Could not update profile name.');
    }
  }

  Future<void> _confirmDeleteAccount() async {
    final isAr = widget.ctrl.isRTL;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isAr ? 'حذف الحساب نهائياً؟' : 'Delete account permanently?'),
        content: Text(
          isAr
              ? 'سيتم حذف حسابك وجميع رحلاتك المحفوظة نهائياً ولا يمكن التراجع عن هذا الإجراء.'
              : 'Your account and all saved trips will be permanently deleted. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(isAr ? 'إلغاء' : 'Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.sunDirect),
            child: Text(
              isAr ? 'حذف الحساب' : 'Delete',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final uid = widget.ctrl.user?.uid;
    setState(() => _deleting = true);
    try {
      await AuthService.deleteAccount();
      if (uid != null) {
        await LocalStore.persistSavedTrips([], userId: uid);
      }
    } catch (e) {
      if (!mounted) return;
      final msg = e.toString();
      if (msg.contains('requires-recent-login')) {
        setState(() => _deleting = false);
        final pwdCtrl = TextEditingController();
        final pwd = await showDialog<String>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(isAr ? 'تأكيد كلمة المرور' : 'Confirm Password'),
            content: TextField(
              controller: pwdCtrl,
              obscureText: true,
              decoration: InputDecoration(
                hintText: isAr ? 'أدخل كلمة المرور الحالية' : 'Current password',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(isAr ? 'إلغاء' : 'Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, pwdCtrl.text),
                style: TextButton.styleFrom(foregroundColor: AppColors.sunDirect),
                child: Text(isAr ? 'تأكيد الحذف' : 'Confirm Delete'),
              ),
            ],
          ),
        );
        if (pwd == null || pwd.isEmpty || !mounted) return;
        setState(() => _deleting = true);
        try {
          await AuthService.deleteAccount(password: pwd);
          if (uid != null) {
            await LocalStore.persistSavedTrips([], userId: uid);
          }
        } catch (err2) {
          if (mounted) {
            _showToast(AuthService.mapError(err2, isAr));
          }
        }
      } else {
        _showToast(AuthService.mapError(e, isAr));
      }
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  Future<void> _sendPasswordReset() async {
    final isAr = widget.ctrl.isRTL;
    final email = widget.ctrl.user?.email;
    if (email == null || email.isEmpty) return;
    try {
      await AuthService.resetPasswordEmail(email);
      _showToast(isAr
          ? 'تم إرسال رابط تغيير كلمة المرور إلى $email'
          : 'Password reset link sent to $email');
    } catch (e) {
      _showToast(AuthService.mapError(e, isAr));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.ctrl;
    final isAr = c.isRTL;
    final s = c.s;
    final user = c.user;
    final accountLabel = (user?.displayName?.trim().isNotEmpty == true
            ? user!.displayName!.trim()
            : user?.email?.trim() ?? '')
        .trim();
    final initials = accountLabel.isEmpty
        ? '?'
        : String.fromCharCode(accountLabel.runes.first).toUpperCase();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.settingsTitle,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      isAr
                          ? 'التفضيلات، الإشعارات، وحالة المزامنة'
                          : 'Preferences, Alerts & Sync',
                      style: const TextStyle(
                          color: AppColors.textSecondary, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
              GestureDetector(
                onTap: widget.onOpenNotifications,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: AppColors.cardWhite,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.borderSubtle),
                      ),
                      child: const Icon(Icons.notifications_none,
                          size: 20, color: AppColors.textPrimary),
                    ),
                    if (c.unreadNotificationsCount > 0)
                      Positioned(
                        top: -3,
                        right: -3,
                        child: Container(
                          constraints:
                              const BoxConstraints(minWidth: 18, minHeight: 18),
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          decoration: BoxDecoration(
                            color: AppColors.accent,
                            shape: BoxShape.circle,
                            border: Border.all(
                                color: AppColors.bgCanvas, width: 1.5),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            c.unreadNotificationsCount > 9
                                ? '9+'
                                : '${c.unreadNotificationsCount}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),

          if (_toast != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFF141414),
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Text(
                _toast!,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700),
              ),
            ),
          ],
          const SizedBox(height: 12),

          // Signed-in Profile OR compact Guest status
          if (user != null)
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
                    children: [
                      Container(
                        width: 50,
                        height: 50,
                        decoration: const BoxDecoration(
                          color: Color(0xFF141414),
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          initials,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    (user.displayName?.isNotEmpty ?? false)
                                        ? user.displayName!
                                        : 'راكب ضِل',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: AppColors.textPrimary,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                GestureDetector(
                                  onTap: () => setState(
                                      () => _editingName = !_editingName),
                                  child: const Icon(Icons.edit_outlined,
                                      size: 16, color: AppColors.textSecondary),
                                ),
                              ],
                            ),
                            Text(
                              user.email ?? '',
                              style: const TextStyle(
                                  color: AppColors.textSecondary, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (_editingName) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            height: 40,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            decoration: BoxDecoration(
                              color: AppColors.bgElevated,
                              borderRadius: BorderRadius.circular(AppRadius.sm),
                              border: Border.all(color: AppColors.borderStrong),
                            ),
                            child: TextField(
                              controller: _nameCtrl,
                              style: const TextStyle(fontSize: 13),
                              decoration: InputDecoration(
                                hintText:
                                    isAr ? 'الاسم الجديد' : 'New display name',
                                border: InputBorder.none,
                                isDense: true,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: _saveName,
                          child: Container(
                            height: 40,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            decoration: BoxDecoration(
                              color: AppColors.btnDark,
                              borderRadius:
                                  BorderRadius.circular(AppRadius.pill),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              isAr ? 'حفظ' : 'Save',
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
                  ],
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: _sendPasswordReset,
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 11),
                            decoration: BoxDecoration(
                              color: AppColors.bgCanvas,
                              borderRadius:
                                  BorderRadius.circular(AppRadius.pill),
                              border: Border.all(color: AppColors.borderSubtle),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              isAr ? 'تغيير كلمة المرور' : 'Reset Password',
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: GestureDetector(
                          onTap: _confirmSignOut,
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 11),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius:
                                  BorderRadius.circular(AppRadius.pill),
                              border: Border.all(color: AppColors.borderStrong),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              s.signOutBtn,
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  GestureDetector(
                    onTap: _deleting ? null : _confirmDeleteAccount,
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF0EE),
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        border: Border.all(color: const Color(0xFFF5C2BC)),
                      ),
                      alignment: Alignment.center,
                      child: _deleting
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: AppColors.sunDirect),
                            )
                          : Text(
                              isAr
                                  ? 'حذف الحساب نهائياً'
                                  : 'Delete Account Permanently',
                              style: const TextStyle(
                                color: AppColors.sunDirect,
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 12),

          // Dedicated Notification Settings Section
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
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF3E8),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.notifications_active_outlined,
                          size: 18, color: AppColors.accent),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isAr
                                ? 'إعدادات الإشعارات والتنبيهات'
                                : 'Notification Settings',
                            style: const TextStyle(
                              color: AppColors.accentDim,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            _permGranted
                                ? (isAr
                                    ? 'إذن النظام مفعّل · ${_scheduled.length} مجدول'
                                    : 'OS permission active · ${_scheduled.length} scheduled')
                                : (isAr
                                    ? 'إذن النظام متوقف'
                                    : 'OS permission disabled'),
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!_permGranted)
                      GestureDetector(
                        onTap: _requestNotifPermission,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: AppColors.btnDark,
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                          child: Text(
                            isAr ? 'تفعيل الإذن' : 'Enable',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      )
                    else
                      Switch(
                        value: c.prefs.notificationsEnabled,
                        onChanged: (v) async {
                          if (v) {
                            await NotificationsService.requestPermission();
                          } else {
                            await NotificationsService.cancelAllAlerts();
                          }
                          c.updatePrefs(
                              c.prefs.copyWith(notificationsEnabled: v));
                          await _loadNotificationState();
                          if (mounted) {
                            _showToast(v
                                ? (isAr
                                    ? 'تم تفعيل الإشعارات.'
                                    : 'Notifications enabled.')
                                : (isAr
                                    ? 'تم إيقاف الإشعارات وإلغاء التنبيهات المجدولة.'
                                    : 'Notifications paused and alerts cleared.'));
                          }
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
                            isAr
                                ? 'تنبيه قبل موعد الرحلة'
                                : 'Pre-departure Seat Alert',
                            style: const TextStyle(
                                fontSize: 13.5, fontWeight: FontWeight.w700),
                          ),
                          Text(
                            isAr
                                ? 'يذكّرك بأفضل مقعد مظلل قبل الركوب'
                                : 'Recommends coolest seat before departure',
                            style: const TextStyle(
                                fontSize: 11.5, color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: c.prefs.notifyBeforeDeparture,
                      onChanged: c.prefs.notificationsEnabled
                          ? (v) async {
                              c.updatePrefs(c.prefs
                                  .copyWith(notifyBeforeDeparture: v));
                              setState(() {});
                              if (_scheduled.isNotEmpty) {
                                await _scheduleCurrentTrip();
                              }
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
                            isAr
                                ? 'تنبيه منعطفات الشمس'
                                : 'Route Turn Sun-Shift Alert',
                            style: const TextStyle(
                                fontSize: 13.5, fontWeight: FontWeight.w700),
                          ),
                          Text(
                            isAr
                                ? 'ينبّهك عند انتقال الشمس من يمين ليسار'
                                : 'Alerts when sun flips sides on route',
                            style: const TextStyle(
                                fontSize: 11.5, color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: c.prefs.notifyBeforeTurn,
                      onChanged: c.prefs.notificationsEnabled
                          ? (v) async {
                              c.updatePrefs(
                                  c.prefs.copyWith(notifyBeforeTurn: v));
                              setState(() {});
                              if (_scheduled.isNotEmpty) {
                                await _scheduleCurrentTrip();
                              }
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
                  style: const TextStyle(
                      color: AppColors.textSecondary, fontSize: 11.5),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [10, 20, 30].map((m) {
                    final active = c.prefs.notifyLeadMinutes == m;
                    return Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: GestureDetector(
                          onTap: () async {
                            c.updatePrefs(
                                c.prefs.copyWith(notifyLeadMinutes: m));
                            setState(() {});
                            if (_scheduled.isNotEmpty &&
                                c.prefs.notificationsEnabled) {
                              await _scheduleCurrentTrip();
                            } else {
                              _showToast(isAr
                                  ? 'تم ضبط التذكير المسبق إلى $m دقيقة.'
                                  : 'Lead time set to $m minutes.');
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              color: active
                                  ? AppColors.btnDark
                                  : AppColors.bgCanvas,
                              borderRadius:
                                  BorderRadius.circular(AppRadius.pill),
                              border: Border.all(
                                color: active
                                    ? AppColors.btnDark
                                    : AppColors.borderStrong,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              isAr ? 'قبل $m دقيقة' : '$m min before',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: active
                                    ? Colors.white
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                GestureDetector(
                  onTap: _scheduleCurrentTrip,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: AppColors.btnDark,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      isAr
                          ? 'جدولة تنبيهات الرحلة الحالية'
                          : 'Schedule Current Trip Alerts',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                if (_scheduled.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        isAr
                            ? 'المجدول في النظام (${_scheduled.length})'
                            : 'Scheduled in OS (${_scheduled.length})',
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      GestureDetector(
                        onTap: () async {
                          await NotificationsService.cancelAllAlerts();
                          await _loadNotificationState();
                          _showToast(isAr
                              ? 'تم إلغاء كل التنبيهات.'
                              : 'All alerts cleared.');
                        },
                        child: Text(
                          isAr ? 'إلغاء الكل' : 'Cancel all',
                          style: const TextStyle(
                            color: AppColors.sunDirect,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ..._scheduled.map((al) => Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: AppColors.bgElevated,
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            border: Border.all(color: AppColors.borderSubtle),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      al.title,
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                    Text(
                                      al.body,
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.close, size: 17),
                                onPressed: () async {
                                  await NotificationsService.cancelAlert(al.id);
                                  await _loadNotificationState();
                                },
                              ),
                            ],
                          ),
                        ),
                      )),
                ],
                const SizedBox(height: 10),
                GestureDetector(
                  onTap: widget.onOpenNotifications,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: AppColors.bgCanvas,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      border: Border.all(color: AppColors.borderSubtle),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      isAr
                          ? 'فتح سجل الإشعارات (${c.unreadNotificationsCount} غير مقروء)'
                          : 'Open Notifications Inbox (${c.unreadNotificationsCount} unread)',
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Preferences Card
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
                Text(
                  isAr
                      ? 'تفضيلات المركبة والعرض'
                      : 'Vehicle & Display Preferences',
                  style: const TextStyle(
                    color: AppColors.accentDim,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  isAr ? 'المركبة الافتراضية' : 'Default Vehicle',
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: VehicleType.values.map((v) {
                    final active = c.vehicle == v;
                    return Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: GestureDetector(
                          onTap: () => c.setVehicle(v, persistDefault: true),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              color: active
                                  ? AppColors.btnDark
                                  : AppColors.bgCanvas,
                              borderRadius:
                                  BorderRadius.circular(AppRadius.pill),
                              border: Border.all(
                                color: active
                                    ? AppColors.btnDark
                                    : AppColors.borderStrong,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              s.vehicleLabel(v),
                              style: TextStyle(
                                color: active
                                    ? Colors.white
                                    : AppColors.textSecondary,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                _PrefSegRow<LanguageMode>(
                  label: s.languageLabel,
                  options: const [
                    (LanguageMode.en, 'English'),
                    (LanguageMode.ar, 'العربية'),
                  ],
                  selected: c.prefs.language,
                  onSelect: c.setLanguage,
                ),
                const SizedBox(height: 10),
                _PrefSegRow<DistanceUnit>(
                  label: s.unitsLabel,
                  options: const [
                    (DistanceUnit.km, 'km'),
                    (DistanceUnit.mi, 'mi'),
                  ],
                  selected: c.prefs.distanceUnit,
                  onSelect: (u) =>
                      c.updatePrefs(c.prefs.copyWith(distanceUnit: u)),
                ),
                const SizedBox(height: 10),
                _PrefSegRow<TimeFormat>(
                  label: s.timeFormatLabel,
                  options: const [
                    (TimeFormat.h12, '12h'),
                    (TimeFormat.h24, '24h'),
                  ],
                  selected: c.prefs.timeFormat,
                  onSelect: (tf) =>
                      c.updatePrefs(c.prefs.copyWith(timeFormat: tf)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // About, Support & Updates Card (from Remote Config)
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
                          ? 'التحديثات والدعم الفني'
                          : 'Updates & Support',
                      style: const TextStyle(
                        color: AppColors.accentDim,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(
                        color: RemoteConfigService.hasNewerVersion
                            ? const Color(0xFFFFEAD6)
                            : const Color(0xFFE8F7EE),
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                      child: Text(
                        RemoteConfigService.hasNewerVersion
                            ? (isAr
                                ? 'تحديث ${RemoteConfigService.latestVersion}'
                                : 'v${RemoteConfigService.latestVersion} available')
                            : 'v${RemoteConfigService.currentAppVersion}',
                        style: TextStyle(
                          color: RemoteConfigService.hasNewerVersion
                              ? AppColors.sunBright
                              : AppColors.ok,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  RemoteConfigService.hasNewerVersion
                      ? (isAr
                          ? 'يتوفر إصدار جديد (${RemoteConfigService.latestVersion}) — الإصدار الحالي ${RemoteConfigService.currentAppVersion}'
                          : 'Version ${RemoteConfigService.latestVersion} available (Current: ${RemoteConfigService.currentAppVersion})')
                      : (isAr
                          ? 'أنت تستخدم أحدث إصدار من ضِل (${RemoteConfigService.currentAppVersion})'
                          : 'You are on the latest version of Dill (${RemoteConfigService.currentAppVersion})'),
                  style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () async {
                          await RemoteConfigService.refresh();
                          if (!mounted) return;
                          setState(() {});
                          _showToast(RemoteConfigService.hasNewerVersion
                              ? (isAr
                                  ? 'يتوفر إصدار جديد (${RemoteConfigService.latestVersion})!'
                                  : 'New version (${RemoteConfigService.latestVersion}) available!')
                              : (isAr
                                  ? 'لديك أحدث إصدار متاح.'
                                  : 'You are up to date.'));
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: AppColors.btnDark,
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            isAr ? 'فحص التحديثات' : 'Check Updates',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: GestureDetector(
                        onTap: () async {
                          final url = RemoteConfigService.hasNewerVersion
                              ? RemoteConfigService.updateUrl
                              : RemoteConfigService.supportUrl;
                          try {
                            await const MethodChannel('com.dill.app/launcher')
                                .invokeMethod('openUrl', {'url': url});
                          } catch (_) {}
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFEAD6),
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            RemoteConfigService.hasNewerVersion
                                ? (isAr ? 'تنزيل التحديث' : 'Download Update')
                                : (isAr ? 'تواصل مع الدعم' : 'Contact Support'),
                            style: const TextStyle(
                              color: AppColors.sunBright,
                              fontSize: 12,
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

          // Methodology
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.cardWhite,
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(color: AppColors.borderSubtle),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.howItWorksTitle,
                  style: const TextStyle(
                    color: AppColors.accentDim,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  s.howItWorksBody,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12.5,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}

class _PrefSegRow<T> extends StatelessWidget {
  final String label;
  final List<(T, String)> options;
  final T selected;
  final ValueChanged<T> onSelect;

  const _PrefSegRow({
    required this.label,
    required this.options,
    required this.selected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: AppColors.bgCanvas,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(color: AppColors.borderStrong),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: options.map((opt) {
              final act = opt.$1 == selected;
              return GestureDetector(
                onTap: () => onSelect(opt.$1),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                  decoration: BoxDecoration(
                    color: act ? Colors.white : Colors.transparent,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    border:
                        act ? Border.all(color: AppColors.borderSubtle) : null,
                  ),
                  child: Text(
                    opt.$2,
                    style: TextStyle(
                      color:
                          act ? AppColors.textPrimary : AppColors.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }
}
