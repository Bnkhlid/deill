import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';

class RemoteConfigService {
  static const String currentAppVersion = '1.0.0';

  static bool _maintenanceMode = false;
  static String _maintenanceTitleAr = 'التطبيق تحت الصيانة';
  static String _maintenanceTitleEn = 'Under Maintenance';
  static String _maintenanceMessageAr =
      'نقوم حالياً بتحديث وتحسين الخدمة، سنعود للعمل خلال دقائق.';
  static String _maintenanceMessageEn =
      'We are upgrading our servers and will be back shortly.';

  static bool _forceUpdate = false;
  static String _latestVersion = '1.0.0';
  static String _minSupportedVersion = '1.0.0';
  static String _updateUrl =
      'https://play.google.com/store/apps/details?id=com.dill.app.dill_app';
  static String _updateNotesAr =
      'يتوفر إصدار جديد بتحسينات في دقة الشمس وسرعة المسارات.';
  static String _updateNotesEn =
      'A new version is available with improved solar accuracy and routing.';

  static bool _showAnnouncement = false;
  static String _announcementTitleAr = 'تنبيه هام';
  static String _announcementTitleEn = 'Important Notice';
  static String _announcementBodyAr =
      'تأكد من تفعيل الإشعارات ليصلك تنبيه قبل تحوّل الشمس في رحلتك.';
  static String _announcementBodyEn =
      'Enable notifications to get alerted before the sun shifts on your route.';

  static String _supportUrl = 'https://dill.app/support';
  static String _contactEmail = 'support@dill.app';

  static double _lowSunThresholdDeg = 18.0;
  static int _defaultLeadMinutes = 15;
  static int _osrmTimeoutMs = 8000;
  static bool _enableLiveSolarCurve = true;
  static String _promoTipAr =
      'اختر المقعد المظلل تلقائياً حسب حركة الشمس في مسارك.';
  static String _promoTipEn =
      'Automatically pick the shaded seat along your route sun path.';

  static bool get maintenanceMode => _maintenanceMode;
  static String get maintenanceTitleAr => _maintenanceTitleAr;
  static String get maintenanceTitleEn => _maintenanceTitleEn;
  static String get maintenanceMessageAr => _maintenanceMessageAr;
  static String get maintenanceMessageEn => _maintenanceMessageEn;

  static bool get forceUpdate => _forceUpdate;
  static String get latestVersion => _latestVersion;
  static String get minSupportedVersion => _minSupportedVersion;
  static String get updateUrl => _updateUrl;
  static String get updateNotesAr => _updateNotesAr;
  static String get updateNotesEn => _updateNotesEn;

  static bool get showAnnouncement => _showAnnouncement;
  static String get announcementTitleAr => _announcementTitleAr;
  static String get announcementTitleEn => _announcementTitleEn;
  static String get announcementBodyAr => _announcementBodyAr;
  static String get announcementBodyEn => _announcementBodyEn;

  static String get supportUrl => _supportUrl;
  static String get contactEmail => _contactEmail;

  static double get lowSunThresholdDeg => _lowSunThresholdDeg;
  static int get defaultLeadMinutes => _defaultLeadMinutes;
  static int get osrmTimeoutMs => _osrmTimeoutMs;
  static bool get enableLiveSolarCurve => _enableLiveSolarCurve;
  static String get promoTipAr => _promoTipAr;
  static String get promoTipEn => _promoTipEn;

  static bool get needsForceUpdate =>
      _forceUpdate ||
      _compareVersions(currentAppVersion, _minSupportedVersion) < 0;

  static bool get hasNewerVersion =>
      _compareVersions(currentAppVersion, _latestVersion) < 0;

  static int _compareVersions(String a, String b) {
    final pa = a.split('.').map((e) => int.tryParse(e.trim()) ?? 0).toList();
    final pb = b.split('.').map((e) => int.tryParse(e.trim()) ?? 0).toList();
    final len = pa.length > pb.length ? pa.length : pb.length;
    for (var i = 0; i < len; i++) {
      final va = i < pa.length ? pa[i] : 0;
      final vb = i < pb.length ? pb[i] : 0;
      if (va != vb) return va.compareTo(vb);
    }
    return 0;
  }

  static Future<void> init({bool forceRefresh = false}) async {
    if (Firebase.apps.isEmpty) return;
    try {
      final rc = FirebaseRemoteConfig.instance;
      await rc.setConfigSettings(
        RemoteConfigSettings(
          fetchTimeout: const Duration(seconds: 8),
          minimumFetchInterval:
              forceRefresh ? Duration.zero : const Duration(minutes: 1),
        ),
      );
      await rc.setDefaults(const {
        'maintenance_mode': false,
        'maintenance_title_ar': 'التطبيق تحت الصيانة',
        'maintenance_title_en': 'Under Maintenance',
        'maintenance_message_ar':
            'نقوم حالياً بتحديث وتحسين الخدمة، سنعود للعمل خلال دقائق.',
        'maintenance_message_en':
            'We are upgrading our servers and will be back shortly.',
        'force_update': false,
        'latest_version': '1.0.0',
        'min_supported_version': '1.0.0',
        'update_url':
            'https://play.google.com/store/apps/details?id=com.dill.app.dill_app',
        'update_notes_ar':
            'يتوفر إصدار جديد بتحسينات في دقة الشمس وسرعة المسارات.',
        'update_notes_en':
            'A new version is available with improved solar accuracy and routing.',
        'show_announcement': false,
        'announcement_title_ar': 'تنبيه هام',
        'announcement_title_en': 'Important Notice',
        'announcement_body_ar':
            'تأكد من تفعيل الإشعارات ليصلك تنبيه قبل تحوّل الشمس في رحلتك.',
        'announcement_body_en':
            'Enable notifications to get alerted before the sun shifts on your route.',
        'support_url': 'https://dill.app/support',
        'contact_email': 'support@dill.app',
        'solar_low_sun_threshold_deg': 18.0,
        'default_lead_minutes': 15,
        'osrm_timeout_ms': 8000,
        'enable_live_solar_curve': true,
        'promo_tip_ar':
            'اختر المقعد المظلل تلقائياً حسب حركة الشمس في مسارك.',
        'promo_tip_en':
            'Automatically pick the shaded seat along your route sun path.',
      });
      await rc.fetchAndActivate();
      _apply(rc);
    } catch (_) {
      // Keep safe defaults offline
    }
  }

  static Future<void> refresh() => init(forceRefresh: true);

  static void _apply(FirebaseRemoteConfig rc) {
    _maintenanceMode = rc.getBool('maintenance_mode');
    final mtAr = rc.getString('maintenance_title_ar');
    if (mtAr.isNotEmpty) _maintenanceTitleAr = mtAr;
    final mtEn = rc.getString('maintenance_title_en');
    if (mtEn.isNotEmpty) _maintenanceTitleEn = mtEn;
    final mmAr = rc.getString('maintenance_message_ar');
    if (mmAr.isNotEmpty) _maintenanceMessageAr = mmAr;
    final mmEn = rc.getString('maintenance_message_en');
    if (mmEn.isNotEmpty) _maintenanceMessageEn = mmEn;

    _forceUpdate = rc.getBool('force_update');
    final lv = rc.getString('latest_version');
    if (lv.isNotEmpty) _latestVersion = lv;
    final mv = rc.getString('min_supported_version');
    if (mv.isNotEmpty) _minSupportedVersion = mv;
    final uu = rc.getString('update_url');
    if (uu.isNotEmpty) _updateUrl = uu;
    final unAr = rc.getString('update_notes_ar');
    if (unAr.isNotEmpty) _updateNotesAr = unAr;
    final unEn = rc.getString('update_notes_en');
    if (unEn.isNotEmpty) _updateNotesEn = unEn;

    _showAnnouncement = rc.getBool('show_announcement');
    final atAr = rc.getString('announcement_title_ar');
    if (atAr.isNotEmpty) _announcementTitleAr = atAr;
    final atEn = rc.getString('announcement_title_en');
    if (atEn.isNotEmpty) _announcementTitleEn = atEn;
    final abAr = rc.getString('announcement_body_ar');
    if (abAr.isNotEmpty) _announcementBodyAr = abAr;
    final abEn = rc.getString('announcement_body_en');
    if (abEn.isNotEmpty) _announcementBodyEn = abEn;

    final su = rc.getString('support_url');
    if (su.isNotEmpty) _supportUrl = su;
    final ce = rc.getString('contact_email');
    if (ce.isNotEmpty) _contactEmail = ce;

    _lowSunThresholdDeg = rc.getDouble('solar_low_sun_threshold_deg');
    _defaultLeadMinutes = rc.getInt('default_lead_minutes');
    _osrmTimeoutMs = rc.getInt('osrm_timeout_ms');
    _enableLiveSolarCurve = rc.getBool('enable_live_solar_curve');
    final ar = rc.getString('promo_tip_ar');
    if (ar.isNotEmpty) _promoTipAr = ar;
    final en = rc.getString('promo_tip_en');
    if (en.isNotEmpty) _promoTipEn = en;
  }
}
