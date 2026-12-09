import 'dart:convert';
import 'dart:ui' as ui;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/app_models.dart';

class LocalStore {
  static const String _prefsKey = 'dill_app_prefs_v2';
  static String _tripsKey(String userId) => 'dill_app_saved_trips_v2_$userId';

  static LanguageMode detectDeviceLanguage() {
    try {
      final code =
          ui.PlatformDispatcher.instance.locale.languageCode.toLowerCase();
      return code == 'ar' ? LanguageMode.ar : LanguageMode.en;
    } catch (_) {
      return LanguageMode.ar;
    }
  }

  static Future<AppPreferences> loadPreferences() async {
    try {
      final sp = await SharedPreferences.getInstance();
      final raw = sp.getString(_prefsKey);
      if (raw == null || raw.isEmpty) {
        return AppPreferences(language: detectDeviceLanguage());
      }
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return AppPreferences.fromJson(map);
    } catch (_) {
      return AppPreferences(language: detectDeviceLanguage());
    }
  }

  static Future<void> savePreferences(AppPreferences prefs) async {
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setString(_prefsKey, jsonEncode(prefs.toJson()));
    } catch (_) {}
  }

  static Future<List<SavedTrip>> loadSavedTrips(
      {required String userId}) async {
    if (userId.isEmpty) return [];
    try {
      final sp = await SharedPreferences.getInstance();
      final raw = sp.getString(_tripsKey(userId));
      if (raw == null || raw.isEmpty) return [];
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => SavedTrip.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> persistSavedTrips(List<SavedTrip> trips,
      {required String userId}) async {
    if (userId.isEmpty) return;
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setString(
          _tripsKey(userId), jsonEncode(trips.map((t) => t.toJson()).toList()));
    } catch (_) {}
  }
}
