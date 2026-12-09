import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

class StoredAnalytics {
  final int totalEvents;
  final String? lastEventName;
  final String? lastEventAt;
  final Map<String, int> counts;

  const StoredAnalytics({
    required this.totalEvents,
    this.lastEventName,
    this.lastEventAt,
    required this.counts,
  });

  factory StoredAnalytics.empty() => const StoredAnalytics(totalEvents: 0, counts: {});
}

class AnalyticsService {
  static const String _key = 'dill_app_analytics_v1';

  static Future<void> setCollectionEnabled(bool enabled) async {
    if (Firebase.apps.isEmpty) return;
    try {
      await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(enabled);
    } catch (_) {}
  }

  static Future<StoredAnalytics> getSummary() async {
    try {
      final sp = await SharedPreferences.getInstance();
      final raw = sp.getString(_key);
      if (raw == null || raw.isEmpty) return StoredAnalytics.empty();
      final m = jsonDecode(raw) as Map<String, dynamic>;
      final rawCounts = Map<String, dynamic>.from((m['counts'] as Map?) ?? {});
      return StoredAnalytics(
        totalEvents: (m['totalEvents'] as num?)?.toInt() ?? 0,
        lastEventName: m['lastEventName'] as String?,
        lastEventAt: m['lastEventAt'] as String?,
        counts: rawCounts.map((k, v) => MapEntry(k, (v as num).toInt())),
      );
    } catch (_) {
      return StoredAnalytics.empty();
    }
  }

  static Future<void> trackEvent(
    String name, {
    Map<String, dynamic> params = const {},
    String? userId,
    bool enabled = true,
  }) async {
    if (!enabled) return;
    final nowIso = DateTime.now().toIso8601String();
    try {
      final curr = await getSummary();
      final nextCounts = Map<String, int>.from(curr.counts);
      nextCounts[name] = (nextCounts[name] ?? 0) + 1;
      final sp = await SharedPreferences.getInstance();
      await sp.setString(
        _key,
        jsonEncode({
          'totalEvents': curr.totalEvents + 1,
          'lastEventName': name,
          'lastEventAt': nowIso,
          'counts': nextCounts,
        }),
      );
    } catch (_) {}

    if (Firebase.apps.isNotEmpty) {
      try {
        final safeParams = <String, Object>{};
        params.forEach((k, v) {
          if (v is num || v is String) {
            safeParams[k] = v;
          } else if (v is bool) {
            safeParams[k] = v ? 1 : 0;
          } else if (v != null) {
            safeParams[k] = v.toString();
          }
        });
        await FirebaseAnalytics.instance.logEvent(
          name: name.replaceAll(RegExp(r'[^a-zA-Z0-9_]'), '_'),
          parameters: safeParams.isEmpty ? null : safeParams,
        );
      } catch (_) {}
      try {
        await FirebaseFirestore.instance.collection('analyticsEvents').add({
          'name': name,
          'params': params,
          'userId': userId ?? 'guest',
          'createdAt': nowIso,
        });
      } catch (_) {}
    }
  }
}
