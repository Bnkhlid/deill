import 'dart:convert';
import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import '../firebase/firebase_options.dart';
import '../models/app_models.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform);
    }
  } catch (_) {}
  await NotificationsService.recordRemoteMessage(message);
}

class ScheduledAlertInfo {
  final int id;
  final String title;
  final String body;
  final DateTime? scheduledFor;
  const ScheduledAlertInfo(
      {required this.id,
      required this.title,
      required this.body,
      this.scheduledFor});
}

class NotificationsService {
  static const String _inboxKey = 'dill_app_notifications_inbox_v1';
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _initialized = false;
  static final StreamController<String> _tapController =
      StreamController<String>.broadcast();
  static final StreamController<void> _inboxUpdatesController =
      StreamController<void>.broadcast();
  static String? _pendingTap;
  static Stream<String> get taps => _tapController.stream;
  static Stream<void> get inboxUpdates => _inboxUpdatesController.stream;
  static String? takePendingTap() {
    final value = _pendingTap;
    _pendingTap = null;
    return value;
  }

  static void _onTap(NotificationResponse response) {
    final payload = response.payload;
    if (payload == null || payload.isEmpty) return;
    if (_tapController.hasListener) {
      _tapController.add(payload);
    } else {
      _pendingTap = payload;
    }
  }

  static Future<void> init() async {
    if (_initialized) return;
    try {
      tzdata.initializeTimeZones();
      const androidSettings =
          AndroidInitializationSettings('@mipmap/ic_launcher');
      const darwinSettings = DarwinInitializationSettings();
      const settings = InitializationSettings(
        android: androidSettings,
        iOS: darwinSettings,
        macOS: darwinSettings,
      );
      await _plugin.initialize(settings,
          onDidReceiveNotificationResponse: _onTap);
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp == true) {
        final payload = launch?.notificationResponse?.payload;
        if (payload != null && payload.isNotEmpty) _pendingTap = payload;
      }
      _initialized = true;
    } catch (_) {}
  }

  static Future<bool> requestPermission() async {
    await init();
    try {
      final androidImpl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (androidImpl != null) {
        final granted = await androidImpl.requestNotificationsPermission();
        return granted ?? true;
      }
      final iosImpl = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      if (iosImpl != null) {
        final granted = await iosImpl.requestPermissions(
            alert: true, badge: true, sound: true);
        return granted ?? false;
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> isPermissionGranted() async {
    await init();
    try {
      final androidImpl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (androidImpl != null) {
        return (await androidImpl.areNotificationsEnabled()) ?? false;
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<List<NotificationItem>> loadInbox() async {
    try {
      final sp = await SharedPreferences.getInstance();
      final raw = sp.getString(_inboxKey);
      if (raw != null && raw.isNotEmpty) {
        final list = jsonDecode(raw) as List<dynamic>;
        return list
            .map((e) =>
                NotificationItem.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      }
    } catch (_) {}

    final starter = [
      NotificationItem(
        id: 'welcome-tip-1',
        category: NotificationCategory.sunTip,
        titleAr: 'مرحباً بك في ضِل · تنبيهات الشمس',
        titleEn: 'ضِل · Sun Alerts',
        bodyAr: 'سننبّهك قبل انطلاق رحلتك وعند كل منعطف تتغيّر فيه جهة الشمس.',
        bodyEn:
            'We notify you before departure and whenever a major route turn shifts sunlight.',
        createdAtIso: DateTime.now().toIso8601String(),
        read: false,
      ),
    ];
    await _saveInbox(starter);
    return starter;
  }

  static Future<void> _saveInbox(List<NotificationItem> list) async {
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setString(
          _inboxKey, jsonEncode(list.map((e) => e.toJson()).toList()));
      if (!_inboxUpdatesController.isClosed) {
        _inboxUpdatesController.add(null);
      }
    } catch (_) {}
  }

  static Future<List<NotificationItem>> appendToInbox(
      NotificationItem item) async {
    final current = await loadInbox();
    final filtered = current.where((n) => n.id != item.id).toList();
    final updated = [item, ...filtered].take(40).toList();
    await _saveInbox(updated);
    return updated;
  }

  static Future<List<NotificationItem>> markRead(String id) async {
    final current = await loadInbox();
    final updated =
        current.map((n) => n.id == id ? n.copyWith(read: true) : n).toList();
    await _saveInbox(updated);
    return updated;
  }

  static Future<List<NotificationItem>> markAllRead() async {
    final current = await loadInbox();
    final updated = current.map((n) => n.copyWith(read: true)).toList();
    await _saveInbox(updated);
    return updated;
  }

  static Future<List<NotificationItem>> clearInbox() async {
    await _saveInbox([]);
    return [];
  }

  static Future<List<ScheduledAlertInfo>> getScheduledAlerts() async {
    await init();
    try {
      final pending = await _plugin.pendingNotificationRequests();
      return pending
          .map((p) => ScheduledAlertInfo(
              id: p.id,
              title: p.title ?? '',
              body: p.body ?? '',
              scheduledFor: _scheduledTime(p.payload)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static DateTime? _scheduledTime(String? payload) {
    try {
      final raw = (jsonDecode(payload ?? '') as Map)['scheduledFor'] as String?;
      return raw == null ? null : DateTime.parse(raw);
    } catch (_) {
      return null;
    }
  }

  static Future<void> cancelAlert(int id) async {
    await init();
    await _plugin.cancel(id);
  }

  static Future<void> cancelAllAlerts() async {
    await init();
    try {
      await _plugin.cancelAll();
    } catch (_) {}
  }

  static Future<bool> sendInstantTestNotification(bool isAr) async {
    await appendToInbox(NotificationItem(
      id: 'test-${DateTime.now().millisecondsSinceEpoch}',
      category: NotificationCategory.sunTip,
      titleAr: 'ضِل · تنبيه الشمس جاهز',
      titleEn: 'ضِل · Sun Alerts Active',
      bodyAr:
          'تم اختبار التنبيه بنجاح — سننبّهك عند تغيّر جهة الشمس قبل المنعطفات.',
      bodyEn:
          'Alert verified — you will be notified before route turns when sunlight shifts.',
      createdAtIso: DateTime.now().toIso8601String(),
      read: false,
    ));

    final granted = await requestPermission();
    if (!granted) return false;

    try {
      await _plugin.show(
        9001,
        'ضِل · Sun Alerts Active',
        isAr
            ? 'سيتم تنبيهك عند تغيّر اتجاه الشمس أو قبل المنعطفات المهمة في رحلتك.'
            : 'You will be notified before major route turns when sunlight switches sides.',
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'sun-alerts',
            'Sun & Turn Alerts',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
          ),
          iOS: DarwinNotificationDetails(),
        ),
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<int> scheduleTripTurnAlerts({
    required List<SegmentSunlightAnalysis> analyses,
    required bool isAr,
    required String routeLabel,
    required String routeKey,
    required Map<String, dynamic> tripPayload,
    int leadMinutes = 10,
    bool notifyBeforeDeparture = true,
    bool notifyBeforeTurn = true,
  }) async {
    final pending = await _plugin.pendingNotificationRequests();
    for (final item in pending) {
      try {
        if ((jsonDecode(item.payload ?? '') as Map)['routeKey'] == routeKey) {
          await _plugin.cancel(item.id);
        }
      } catch (_) {}
    }

    final granted = await requestPermission();
    if (!granted || analyses.isEmpty) return 0;

    int scheduled = 0;
    final now = DateTime.now();

    if (notifyBeforeDeparture) {
      final first = analyses.first;
      final dep = DateTime.parse(first.segment.startTimeIso);
      final remind = dep.subtract(Duration(minutes: leadMinutes));
      final diffSec = remind.difference(now).inSeconds;
      final bestSideAr = first.sunSide == SunSide.right
          ? 'اليسار (2A / 3A)'
          : (first.sunSide == SunSide.left
              ? 'اليمين (2C / 3C)'
              : 'معظم المقاعد مظللة');
      final bestSideEn = first.sunSide == SunSide.right
          ? 'Left (2A / 3A)'
          : (first.sunSide == SunSide.left
              ? 'Right (2C / 3C)'
              : 'Mostly shaded');

      if (diffSec >= 15) {
        final id = _alertId(routeKey, 'departure');
        final payload = jsonEncode({
          ...tripPayload,
          'routeKey': routeKey,
          'scheduledFor': remind.toIso8601String()
        });
        try {
          await _plugin.zonedSchedule(
            id,
            isAr
                ? 'موعد رحلتك اقترب ($routeLabel)'
                : 'Departure coming up ($routeLabel)',
            isAr
                ? 'انطلاقك خلال $leadMinutes دقيقة — أفضل جهة مظللة الآن: $bestSideAr.'
                : 'Departing in $leadMinutes min — best shaded side: $bestSideEn.',
            tz.TZDateTime.from(remind, tz.local),
            const NotificationDetails(
              android:
                  AndroidNotificationDetails('sun-alerts', 'Sun & Turn Alerts'),
              iOS: DarwinNotificationDetails(),
            ),
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            payload: payload,
            uiLocalNotificationDateInterpretation:
                UILocalNotificationDateInterpretation.absoluteTime,
          );
        } catch (e) {
          throw StateError('Could not schedule departure alert: $e');
        }

        await appendToInbox(NotificationItem(
          id: 'dep-${DateTime.now().millisecondsSinceEpoch}',
          category: NotificationCategory.departure,
          titleAr: 'تذكير الانطلاق · $routeLabel',
          titleEn: 'Departure Reminder · $routeLabel',
          bodyAr:
              'قبل الموعد بـ $leadMinutes دقيقة: المقعد الموصى به في جهة $bestSideAr.',
          bodyEn:
              '$leadMinutes min before departure: recommended shaded seats on $bestSideEn.',
          createdAtIso: DateTime.now().toIso8601String(),
          scheduledForIso: remind.toIso8601String(),
          read: false,
        ));
        scheduled++;
      }
    }

    if (notifyBeforeTurn) {
      for (int i = 1; i < analyses.length; i++) {
        final prev = analyses[i - 1];
        final curr = analyses[i];
        if (prev.sunSide == curr.sunSide || curr.isAfterSunset) continue;

        final turnTime = DateTime.parse(curr.segment.startTimeIso);
        final remind = turnTime.subtract(Duration(minutes: leadMinutes));
        final diffSec = remind.difference(now).inSeconds;
        if (diffSec < 15) continue;
        final id = _alertId(routeKey, 'turn-$i');
        final payload = jsonEncode({
          ...tripPayload,
          'routeKey': routeKey,
          'scheduledFor': remind.toIso8601String()
        });

        final bestSideAr = curr.sunSide == SunSide.right ? 'اليسار' : 'اليمين';
        final bestSideEn =
            curr.sunSide == SunSide.right ? 'Left side' : 'Right side';

        try {
          await _plugin.zonedSchedule(
            id,
            isAr
                ? 'تغيّر الشمس في رحلتك ($routeLabel)'
                : 'Sunlight shift ahead ($routeLabel)',
            isAr
                ? 'بعد $leadMinutes دقائق تبدأ المرحلة ${i + 1} وتنتقل الشمس — الجهة الأفضل: $bestSideAr.'
                : 'Leg ${i + 1} starts in $leadMinutes min — sunlight shifts. Best shaded side: $bestSideEn.',
            tz.TZDateTime.from(remind, tz.local),
            const NotificationDetails(
              android:
                  AndroidNotificationDetails('sun-alerts', 'Sun & Turn Alerts'),
              iOS: DarwinNotificationDetails(),
            ),
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            payload: payload,
            uiLocalNotificationDateInterpretation:
                UILocalNotificationDateInterpretation.absoluteTime,
          );
        } catch (e) {
          throw StateError('Could not schedule turn alert: $e');
        }

        await appendToInbox(NotificationItem(
          id: 'turn-$i-${DateTime.now().millisecondsSinceEpoch}',
          category: NotificationCategory.turnShift,
          titleAr: 'تنبيه منعطف المرحلة ${i + 1} · $routeLabel',
          titleEn: 'Leg ${i + 1} Sun Shift · $routeLabel',
          bodyAr:
              'تنتقل الشمس قبل المرحلة ${i + 1} — الجهة المظللة الأفضل: $bestSideAr.',
          bodyEn:
              'Sunlight switches before leg ${i + 1} — shaded side becomes $bestSideEn.',
          createdAtIso: DateTime.now().toIso8601String(),
          scheduledForIso: remind.toIso8601String(),
          read: false,
        ));
        scheduled++;
      }
    }

    return scheduled;
  }

  static int _alertId(String routeKey, String kind) {
    var hash = 0x811c9dc5;
    for (final unit in '$routeKey:$kind'.codeUnits) {
      hash = ((hash ^ unit) * 0x01000193) & 0x7fffffff;
    }
    return hash == 0 ? 1 : hash;
  }

  static bool _fcmInitialized = false;
  static String? _fcmUid;

  static Future<void> recordRemoteMessage(
    RemoteMessage msg, {
    bool showLocalBanner = false,
  }) async {
    final title = (msg.notification?.title ??
            msg.data['title']?.toString() ??
            'ضِل · Dill')
        .trim();
    final body = (msg.notification?.body ??
            msg.data['body']?.toString() ??
            msg.data['message']?.toString() ??
            '')
        .trim();
    if (body.isEmpty && msg.notification == null) return;

    final msgId = (msg.messageId != null && msg.messageId!.isNotEmpty)
        ? 'fcm-${msg.messageId}'
        : 'fcm-${title.hashCode}-${body.hashCode}-${DateTime.now().millisecondsSinceEpoch ~/ 60000}';

    await appendToInbox(NotificationItem(
      id: msgId,
      category: NotificationCategory.system,
      titleAr: title.isEmpty ? 'إشعار جديد' : title,
      titleEn: title.isEmpty ? 'New Notification' : title,
      bodyAr: body,
      bodyEn: body,
      createdAtIso: (msg.sentTime ?? DateTime.now()).toIso8601String(),
      read: false,
    ));

    if (showLocalBanner) {
      await init();
      try {
        await _plugin.show(
          msgId.hashCode & 0x7fffffff,
          title,
          body,
          const NotificationDetails(
            android: AndroidNotificationDetails(
              'fcm-push',
              'Push Notifications',
              importance: Importance.high,
              priority: Priority.high,
            ),
            iOS: DarwinNotificationDetails(),
          ),
          payload: jsonEncode({'kind': 'inbox'}),
        );
      } catch (_) {}
    }
  }

  static Future<void> initFcm() async {
    if (_fcmInitialized || Firebase.apps.isEmpty) return;
    _fcmInitialized = true;
    try {
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission(alert: true, badge: true, sound: true);
      FirebaseMessaging.onMessage.listen((RemoteMessage msg) async {
        await recordRemoteMessage(msg, showLocalBanner: true);
      });
      FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage msg) async {
        await recordRemoteMessage(msg, showLocalBanner: false);
        const payload = '{"kind":"inbox"}';
        if (_tapController.hasListener) {
          _tapController.add(payload);
        } else {
          _pendingTap = payload;
        }
      });
      final initialMsg = await messaging.getInitialMessage();
      if (initialMsg != null) {
        await recordRemoteMessage(initialMsg, showLocalBanner: false);
        _pendingTap = '{"kind":"inbox"}';
      }
      messaging.onTokenRefresh.listen((token) {
        final uid = _fcmUid;
        if (uid != null && token.isNotEmpty) {
          _saveFcmToken(uid, token);
        }
      });
    } catch (_) {}
  }

  static Future<void> syncFcmToken(String uid) async {
    _fcmUid = uid;
    if (Firebase.apps.isEmpty) return;
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && token.isNotEmpty) {
        await _saveFcmToken(uid, token);
      }
    } catch (_) {}
  }

  static Future<void> _saveFcmToken(String uid, String token) async {
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('devices')
          .doc('android')
          .set({
        'fcmToken': token,
        'platform': 'android',
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {}
  }
}
