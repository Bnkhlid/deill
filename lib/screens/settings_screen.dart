import 'package:flutter/material.dart';
import '../firebase/auth_service.dart';
import '../firebase/firebase_options.dart';
import '../models/app_models.dart';
import '../services/analytics_service.dart';
import '../state/app_controller.dart';
import '../theme/tokens.dart';
import 'auth_modal.dart';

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
  StoredAnalytics _stats = StoredAnalytics.empty();
  bool _syncing = false;
  String? _toast;
  bool _editingName = false;
  final _nameCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadStats();
    _nameCtrl.text = widget.ctrl.user?.displayName ?? '';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadStats() async {
    final s = await AnalyticsService.getSummary();
    if (mounted) setState(() => _stats = s);
  }

  void _showToast(String msg) {
    setState(() => _toast = msg);
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) setState(() => _toast = null);
    });
  }

  Future<void> _saveName() async {
    if (_nameCtrl.text.trim().isEmpty) return;
    final isAr = widget.ctrl.isRTL;
    try {
      await AuthService.updateAccountDisplayName(_nameCtrl.text);
      setState(() => _editingName = false);
      _showToast(isAr ? 'تم تحديث اسم الحساب بنجاح.' : 'Profile name updated.');
    } catch (_) {
      _showToast(isAr ? 'تعذر تحديث الاسم حالياً.' : 'Could not update profile name.');
    }
  }

  Future<void> _syncNow() async {
    final isAr = widget.ctrl.isRTL;
    setState(() => _syncing = true);
    try {
      await widget.ctrl.syncNow();
      await AnalyticsService.trackEvent(
        'cloud_sync_manual',
        params: {'count': widget.ctrl.savedTrips.length},
        userId: widget.ctrl.user?.uid,
        enabled: widget.ctrl.prefs.analyticsEnabled,
      );
      await _loadStats();
      _showToast(isAr ? 'تمت مزامنة رحلاتك مع Firebase بنجاح!' : 'Trips synced with Firebase!');
    } catch (_) {
      _showToast(isAr ? 'تعذرت المزامنة — تحقق من الاتصال.' : 'Sync failed.');
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.ctrl;
    final isAr = c.isRTL;
    final s = c.s;
    final user = c.user;
    final initials = ((user?.displayName?.isNotEmpty ?? false)
            ? user!.displayName!
            : (user?.email ?? 'D'))
        .trim()
        .substring(0, 1)
        .toUpperCase();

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
                      isAr ? 'التفضيلات، الإشعارات، وحالة المزامنة' : 'Preferences, Alerts & Sync',
                      style: const TextStyle(color: AppColors.textSecondary, fontSize: 12.5),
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
                      child: const Icon(Icons.notifications_none, size: 20, color: AppColors.textPrimary),
                    ),
                    if (c.unreadNotificationsCount > 0)
                      Positioned(
                        top: -3,
                        right: -3,
                        child: Container(
                          constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          decoration: BoxDecoration(
                            color: AppColors.accent,
                            shape: BoxShape.circle,
                            border: Border.all(color: AppColors.bgCanvas, width: 1.5),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            c.unreadNotificationsCount > 9 ? '9+' : '${c.unreadNotificationsCount}',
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
                style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w700),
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
                                        : (isAr ? 'راكب ضِل' : 'Dill Passenger'),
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
                                  onTap: () => setState(() => _editingName = !_editingName),
                                  child: const Icon(Icons.edit_outlined, size: 16, color: AppColors.textSecondary),
                                ),
                              ],
                            ),
                            Text(
                              user.email ?? '',
                              style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                            ),
                            const SizedBox(height: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                              decoration: BoxDecoration(
                                color: const Color(0xFFE8F7EE),
                                borderRadius: BorderRadius.circular(AppRadius.pill),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: const BoxDecoration(color: AppColors.ok, shape: BoxShape.circle),
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    isAr
                                        ? 'متصل بـ Firebase · ${c.savedTrips.length} رحلات'
                                        : 'Firebase Synced · ${c.savedTrips.length} trips',
                                    style: const TextStyle(
                                      color: AppColors.ok,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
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
                                hintText: isAr ? 'الاسم الجديد' : 'New display name',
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
                              borderRadius: BorderRadius.circular(AppRadius.pill),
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
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: _syncing ? null : _syncNow,
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFEAD6),
                              borderRadius: BorderRadius.circular(AppRadius.pill),
                            ),
                            alignment: Alignment.center,
                            child: _syncing
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.sunBright),
                                  )
                                : Text(
                                    s.syncNow,
                                    style: const TextStyle(
                                      color: AppColors.sunBright,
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
                          onTap: () => AuthService.signOutAccount(),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(AppRadius.pill),
                              border: Border.all(color: AppColors.borderStrong),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              s.signOutBtn,
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            )
          else
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.cardWhite,
                borderRadius: BorderRadius.circular(AppRadius.lg),
                border: Border.all(color: AppColors.borderSubtle),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isAr ? 'وضع الضيف (بدون حساب)' : 'Guest Mode',
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          isAr
                              ? 'رحلاتك محفوظة محلياً (${c.savedTrips.length})'
                              : 'Trips stored locally (${c.savedTrips.length})',
                          style: const TextStyle(color: AppColors.textSecondary, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                  GestureDetector(
                    onTap: () => AuthModal.open(context, c),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFEAD6),
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                      child: Text(
                        isAr ? 'تسجيل' : 'Sign In',
                        style: const TextStyle(
                          color: AppColors.sunBright,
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

          // Notifications Shortcut Card
          GestureDetector(
            onTap: widget.onOpenNotifications,
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.cardWhite,
                borderRadius: BorderRadius.circular(AppRadius.lg),
                border: Border.all(color: AppColors.borderSubtle),
              ),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF3E8),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.notifications, size: 18, color: AppColors.accent),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isAr ? 'مركز الإشعارات وتنبيهات الشمس' : 'Notifications & Sun Alerts',
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          c.prefs.notificationsEnabled
                              ? (isAr
                                  ? 'مفعّل · ${c.unreadNotificationsCount} غير مقروء · اضغط للإدارة'
                                  : 'Active · ${c.unreadNotificationsCount} unread')
                              : (isAr ? 'متوقف · اضغط للتفعيل' : 'Paused · Tap to enable'),
                          style: const TextStyle(color: AppColors.textSecondary, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: c.prefs.notificationsEnabled,
                    onChanged: (v) => c.updatePrefs(c.prefs.copyWith(notificationsEnabled: v)),
                    activeTrackColor: AppColors.accent,
                    thumbColor: const WidgetStatePropertyAll(Colors.white),
                  ),
                  const Icon(Icons.chevron_right, size: 18, color: AppColors.textSecondary),
                ],
              ),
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
                  isAr ? 'تفضيلات المركبة والعرض' : 'Vehicle & Display Preferences',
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
                              color: active ? AppColors.btnDark : AppColors.bgCanvas,
                              borderRadius: BorderRadius.circular(AppRadius.pill),
                              border: Border.all(
                                color: active ? AppColors.btnDark : AppColors.borderStrong,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              s.vehicleLabel(v),
                              style: TextStyle(
                                color: active ? Colors.white : AppColors.textSecondary,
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
                  onSelect: (u) => c.updatePrefs(c.prefs.copyWith(distanceUnit: u)),
                ),
                const SizedBox(height: 10),
                _PrefSegRow<TimeFormat>(
                  label: s.timeFormatLabel,
                  options: const [
                    (TimeFormat.h12, '12h'),
                    (TimeFormat.h24, '24h'),
                  ],
                  selected: c.prefs.timeFormat,
                  onSelect: (tf) => c.updatePrefs(c.prefs.copyWith(timeFormat: tf)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Analytics Card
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
                          ? 'تحليلات Firebase (${DefaultFirebaseOptions.projectId})'
                          : 'Firebase Analytics (${DefaultFirebaseOptions.projectId})',
                      style: const TextStyle(
                        color: AppColors.accentDim,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE6F7EE),
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                      child: Text(
                        isAr ? 'مربوط' : 'Connected',
                        style: const TextStyle(
                          color: AppColors.ok,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isAr ? 'تحليلات الاستخدام لتحسين التقدير' : 'Usage Analytics',
                            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                          ),
                          Text(
                            isAr
                                ? 'أحداث مسجلة: ${_stats.totalEvents}'
                                : 'Logged events: ${_stats.totalEvents}',
                            style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: c.prefs.analyticsEnabled,
                      onChanged: (v) => c.updatePrefs(c.prefs.copyWith(analyticsEnabled: v)),
                      activeTrackColor: AppColors.accent,
                      thumbColor: const WidgetStatePropertyAll(Colors.white),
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

          GestureDetector(
            onTap: () => c.updatePrefs(c.prefs.copyWith(hasSeenOnboarding: false)),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.cardWhite,
                borderRadius: BorderRadius.circular(AppRadius.pill),
                border: Border.all(color: AppColors.borderSubtle),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.refresh, size: 16, color: AppColors.accentDim),
                  const SizedBox(width: 8),
                  Text(
                    s.replayOnboarding,
                    style: const TextStyle(
                      color: AppColors.accentDim,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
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
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                  decoration: BoxDecoration(
                    color: act ? Colors.white : Colors.transparent,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    border: act ? Border.all(color: AppColors.borderSubtle) : null,
                  ),
                  child: Text(
                    opt.$2,
                    style: TextStyle(
                      color: act ? AppColors.textPrimary : AppColors.textSecondary,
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
