import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../firebase/auth_service.dart';
import '../firebase/trips_sync.dart';
import '../i18n/translations.dart';
import '../models/app_models.dart';
import '../routing/places_catalog.dart';
import '../routing/route_service.dart';
import '../services/analytics_service.dart';
import '../services/notifications_service.dart';
import '../solar/sun_calculator.dart';
import '../storage/local_store.dart';

DateTime _defaultDeparture() {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day, 8, 30);
}

class AppController extends ChangeNotifier {
  AppPreferences prefs = const AppPreferences();
  bool hydrated = false;
  MainTab activeTab = MainTab.plan;

  Place fromPlace = offlinePlaces[0];
  Place toPlace = offlinePlaces[1];
  DateTime departureDate = _defaultDeparture();
  VehicleType vehicle = VehicleType.microbus;
  late RouteResult routeResult;
  bool isCheckingRoute = false;
  int selectedSegIdx = 0;
  String? selectedSeatId = '2A';
  SeatResult? inspectedSeat;

  String searchTarget = 'to'; // 'from' | 'to'
  List<SavedTrip> savedTrips = [];

  User? user;
  StreamSubscription<User?>? _authSub;
  int unreadNotificationsCount = 0;

  AppController() {
    routeResult = buildStraightLineFallback(fromPlace, toPlace, departureDate, 'offline');
    _init();
  }

  bool get isRTL => prefs.language == LanguageMode.ar;
  AppStrings get s => AppStrings(isRTL);
  TextDirection get textDirection => isRTL ? TextDirection.rtl : TextDirection.ltr;

  List<SegmentSunlightAnalysis> get analyses =>
      routeResult.segments.map((seg) => analyzeSegmentSunlight(seg, vehicle)).toList();

  bool get hasShiftAcrossTrip {
    final list = analyses;
    for (int i = 1; i < list.length; i++) {
      if (list[i].sunSide != list[i - 1].sunSide) return true;
    }
    return false;
  }

  Future<void> _init() async {
    final loadedPrefs = await LocalStore.loadPreferences();
    final loadedTrips = await LocalStore.loadSavedTrips();
    final inbox = await NotificationsService.loadInbox();

    prefs = loadedPrefs;
    vehicle = loadedPrefs.preferredVehicle;
    unreadNotificationsCount = inbox.where((n) => !n.read).length;

    if (loadedTrips.isNotEmpty) {
      savedTrips = loadedTrips;
    } else {
      savedTrips = [
        SavedTrip(
          id: 'sample-cairo-alex',
          from: offlinePlaces[0],
          to: offlinePlaces[1],
          departureIso: _defaultDeparture().toIso8601String(),
          vehicle: loadedPrefs.preferredVehicle,
          createdAt: DateTime.now().toIso8601String(),
        ),
      ];
    }

    hydrated = true;
    notifyListeners();

    AnalyticsService.trackEvent(
      'app_open',
      params: {'lang': prefs.language.name},
      enabled: prefs.analyticsEnabled,
    );

    _authSub = AuthService.authStateChanges().listen((u) async {
      user = u;
      notifyListeners();
      if (u != null) {
        try {
          final cloud = await TripsSyncService.fetchCloudTrips(u.uid);
          if (cloud.isNotEmpty) {
            final map = {for (final t in savedTrips) t.id: t};
            for (final ct in cloud) {
              map[ct.id] = ct;
            }
            savedTrips = map.values.toList();
            await LocalStore.persistSavedTrips(savedTrips);
            notifyListeners();
          }
        } catch (_) {}
      }
    });
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }

  void setTab(MainTab tab) {
    activeTab = tab;
    notifyListeners();
  }

  void updatePrefs(AppPreferences next) {
    prefs = next;
    LocalStore.savePreferences(next);
    if (user != null) {
      TripsSyncService.syncUserPreferencesToCloud(user!.uid, next).catchError((_) {});
    }
    notifyListeners();
  }

  void setLanguage(LanguageMode lang) {
    updatePrefs(prefs.copyWith(language: lang));
  }

  void setVehicle(VehicleType v, {bool persistDefault = false}) {
    vehicle = v;
    if (persistDefault) {
      updatePrefs(prefs.copyWith(preferredVehicle: v));
    } else {
      notifyListeners();
    }
  }

  void setFromPlace(Place p) {
    fromPlace = p;
    routeResult = buildStraightLineFallback(fromPlace, toPlace, departureDate, 'offline');
    notifyListeners();
  }

  void setToPlace(Place p) {
    toPlace = p;
    routeResult = buildStraightLineFallback(fromPlace, toPlace, departureDate, 'offline');
    notifyListeners();
  }

  void swapPlaces() {
    final tmp = fromPlace;
    fromPlace = toPlace;
    toPlace = tmp;
    routeResult = buildStraightLineFallback(fromPlace, toPlace, departureDate, 'offline');
    notifyListeners();
  }

  void setDepartureDate(DateTime nextDep) {
    departureDate = nextDep;
    if (routeResult.source == 'osrm' && routeResult.segments.isNotEmpty) {
      final origStart = DateTime.parse(routeResult.segments.first.startTimeIso);
      final delta = nextDep.difference(origStart);
      routeResult = RouteResult(
        segments: routeResult.segments
            .map((seg) => seg.copyWith(
                  startTimeIso: DateTime.parse(seg.startTimeIso).add(delta).toIso8601String(),
                  endTimeIso: DateTime.parse(seg.endTimeIso).add(delta).toIso8601String(),
                ))
            .toList(),
        polyline: routeResult.polyline,
        totalDistanceKm: routeResult.totalDistanceKm,
        totalDurationMinutes: routeResult.totalDurationMinutes,
        source: routeResult.source,
        warningReason: routeResult.warningReason,
      );
    } else {
      routeResult = buildStraightLineFallback(
        fromPlace,
        toPlace,
        nextDep,
        routeResult.warningReason ?? 'offline',
      );
    }
    notifyListeners();
  }

  void selectSegment(int idx) {
    selectedSegIdx = idx.clamp(0, analyses.isEmpty ? 0 : analyses.length - 1);
    notifyListeners();
  }

  void selectSeat(SeatResult seat) {
    if (!seat.isDriver) selectedSeatId = seat.id;
    inspectedSeat = seat;
    notifyListeners();
  }

  void closeSeatDetails() {
    inspectedSeat = null;
    notifyListeners();
  }

  void openSearchFor(String target) {
    searchTarget = target;
    activeTab = MainTab.saved;
    notifyListeners();
  }

  void setSearchTarget(String target) {
    searchTarget = target;
    notifyListeners();
  }

  void selectPlaceFromSearch(Place p) {
    if (searchTarget == 'from') {
      setFromPlace(p);
    } else {
      setToPlace(p);
    }
    activeTab = MainTab.plan;
    notifyListeners();
  }

  Future<void> checkSunlight() async {
    isCheckingRoute = true;
    notifyListeners();
    final res = await fetchTripRoute(fromPlace, toPlace, departureDate);
    routeResult = res;
    selectedSegIdx = 0;
    isCheckingRoute = false;
    activeTab = MainTab.seats;
    notifyListeners();

    AnalyticsService.trackEvent(
      'sun_check_run',
      params: {'vehicle': vehicle.name, 'segments': res.segments.length, 'source': res.source},
      userId: user?.uid,
      enabled: prefs.analyticsEnabled,
    );

    if (prefs.notificationsEnabled) {
      await scheduleCurrentRouteAlerts();
    }
  }

  Future<int> scheduleCurrentRouteAlerts() async {
    final routeLabel = isRTL
        ? '${fromPlace.nameAr} ← ${toPlace.nameAr}'
        : '${fromPlace.nameEn} → ${toPlace.nameEn}';
    final count = await NotificationsService.scheduleTripTurnAlerts(
      analyses: analyses,
      isAr: isRTL,
      routeLabel: routeLabel,
      leadMinutes: prefs.notifyLeadMinutes,
      notifyBeforeDeparture: prefs.notifyBeforeDeparture,
      notifyBeforeTurn: prefs.notifyBeforeTurn,
    );
    await refreshUnreadCount();
    return count;
  }

  Future<void> refreshUnreadCount() async {
    final inbox = await NotificationsService.loadInbox();
    unreadNotificationsCount = inbox.where((n) => !n.read).length;
    notifyListeners();
  }

  void setUnreadCount(int count) {
    unreadNotificationsCount = count;
    notifyListeners();
  }

  Future<void> saveCurrentTrip() async {
    final trip = SavedTrip(
      id: '${fromPlace.id}-${toPlace.id}-${DateTime.now().millisecondsSinceEpoch}',
      from: fromPlace,
      to: toPlace,
      departureIso: departureDate.toIso8601String(),
      vehicle: vehicle,
      createdAt: DateTime.now().toIso8601String(),
    );
    savedTrips = [trip, ...savedTrips].take(20).toList();
    await LocalStore.persistSavedTrips(savedTrips);
    notifyListeners();

    if (user != null) {
      try {
        final synced = await TripsSyncService.pushTripToCloud(user!.uid, trip);
        savedTrips = savedTrips.map((t) => t.id == synced.id ? synced : t).toList();
        await LocalStore.persistSavedTrips(savedTrips);
        notifyListeners();
      } catch (_) {}
    }
  }

  Future<void> deleteTrip(String tripId) async {
    savedTrips = savedTrips.where((t) => t.id != tripId).toList();
    await LocalStore.persistSavedTrips(savedTrips);
    notifyListeners();
    if (user != null) {
      TripsSyncService.removeTripFromCloud(user!.uid, tripId).catchError((_) {});
    }
  }

  Future<void> loadSavedTrip(SavedTrip trip) async {
    final dep = DateTime.parse(trip.departureIso);
    fromPlace = trip.from;
    toPlace = trip.to;
    departureDate = dep;
    vehicle = trip.vehicle;
    isCheckingRoute = true;
    notifyListeners();

    final res = await fetchTripRoute(trip.from, trip.to, dep);
    routeResult = res;
    selectedSegIdx = 0;
    isCheckingRoute = false;
    activeTab = MainTab.seats;
    notifyListeners();
  }

  Future<void> syncNow() async {
    if (user == null) return;
    final synced = <SavedTrip>[];
    for (final t in savedTrips) {
      try {
        synced.add(await TripsSyncService.pushTripToCloud(user!.uid, t));
      } catch (_) {
        synced.add(t);
      }
    }
    savedTrips = synced;
    await LocalStore.persistSavedTrips(savedTrips);
    notifyListeners();
  }

  void completeOnboarding({
    Place? startPlace,
    required bool notificationsEnabled,
    required bool skippedIntro,
  }) {
    if (startPlace != null) {
      fromPlace = startPlace;
      routeResult = buildStraightLineFallback(
        startPlace,
        toPlace,
        departureDate,
        routeResult.warningReason ?? 'offline',
      );
    }
    updatePrefs(prefs.copyWith(
      hasSeenOnboarding: true,
      notificationsEnabled: notificationsEnabled,
    ));
    AnalyticsService.trackEvent(
      'onboarding_completed',
      params: {'vehicle': vehicle.name, 'skippedIntro': skippedIntro},
      userId: user?.uid,
      enabled: prefs.analyticsEnabled,
    );
  }
}

String formatTimeDisplay(DateTime date, TimeFormat format, bool isAr) {
  final h = date.hour;
  final m = date.minute.toString().padLeft(2, '0');
  if (format == TimeFormat.h24) {
    return '${h.toString().padLeft(2, '0')}:$m';
  }
  final suffix = h >= 12 ? (isAr ? 'م' : 'PM') : (isAr ? 'ص' : 'AM');
  final h12 = h % 12 == 0 ? 12 : h % 12;
  return '$h12:$m $suffix';
}

String formatDateDisplay(DateTime date, bool isAr) {
  const daysAr = ['الأحد', 'الإثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت'];
  const daysEn = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
  const monthsAr = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];
  const monthsEn = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final wd = date.weekday % 7; // Sunday=7->0, Mon=1..Sat=6
  if (isAr) {
    return '${daysAr[wd]}، ${date.day} ${monthsAr[date.month - 1]}';
  }
  return '${daysEn[wd]}, ${monthsEn[date.month - 1]} ${date.day}';
}
