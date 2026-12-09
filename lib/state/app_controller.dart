import 'dart:async';
import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../firebase/auth_service.dart';
import '../firebase/trips_sync.dart';
import '../i18n/translations.dart';
import '../models/app_models.dart';
import '../routing/places_catalog.dart';
import '../routing/route_service.dart';
import '../services/analytics_service.dart';
import '../services/notifications_service.dart';
import '../services/weather_service.dart';
import '../solar/live_eta_heading.dart';
import '../solar/shade_calibration.dart';
import '../solar/sun_calculator.dart';
import '../storage/local_store.dart';

DateTime _defaultDeparture() {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day, 8, 30);
}

class AppController extends ChangeNotifier {
  AppPreferences prefs = const AppPreferences();
  bool hydrated = false;
  bool authInitialized = false;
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
  bool sunroofOpen = false;
  bool tinted = false;
  bool leftCurtainClosed = false;
  bool rightCurtainClosed = false;
  RouteResult? _analysisRoute;
  VehicleType? _analysisVehicle;
  bool? _analysisSunroof;
  bool? _analysisTint;
  bool? _analysisLeftCurtain;
  bool? _analysisRightCurtain;
  bool? _analysisWeatherDowngrade;
  int _analysisCalVersion = -1;
  int _analysisGpsVersion = -1;
  List<SegmentSunlightAnalysis>? _analysisCache;

  final CircularHeadingSmoother _headingSmoother = CircularHeadingSmoother();
  GpsFixSample? _latestGpsFix;
  StreamSubscription<Position>? _gpsSub;
  int _gpsVersion = 0;
  int _calibrationVersion = 0;
  List<({DateTime eta, HeadingSource headingSource, int headingDeg})>
      segmentDebugMeta = [];

  String searchTarget = 'to'; // 'from' | 'to'
  List<SavedTrip> savedTrips = [];

  User? user;
  StreamSubscription<User?>? _authSub;
  StreamSubscription<String>? _notificationTapSub;
  StreamSubscription<void>? _inboxUpdatesSub;
  String? _queuedNotificationPayload;
  int unreadNotificationsCount = 0;
  TripWeather? weather;
  bool weatherLoading = false;
  int _weatherReqSeq = 0;

  AppController() {
    routeResult =
        buildStraightLineFallback(fromPlace, toPlace, departureDate, 'offline');
    _init();
    _notificationTapSub = NotificationsService.taps.listen((payload) {
      _queuedNotificationPayload = payload;
      _openQueuedNotificationTrip();
    });
    _inboxUpdatesSub = NotificationsService.inboxUpdates.listen((_) async {
      final inbox = await NotificationsService.loadInbox();
      unreadNotificationsCount = inbox.where((n) => !n.read).length;
      notifyListeners();
    });
    _queuedNotificationPayload = NotificationsService.takePendingTap();
  }

  bool get isRTL => prefs.language == LanguageMode.ar;
  AppStrings get s => AppStrings(isRTL);
  TextDirection get textDirection =>
      isRTL ? TextDirection.rtl : TextDirection.ltr;

  List<SegmentSunlightAnalysis> get analyses {
    final weatherDowngrade = weather?.shouldDowngradeDirectSun ?? false;
    if (identical(_analysisRoute, routeResult) &&
        _analysisVehicle == vehicle &&
        _analysisSunroof == sunroofOpen &&
        _analysisTint == tinted &&
        _analysisLeftCurtain == leftCurtainClosed &&
        _analysisRightCurtain == rightCurtainClosed &&
        _analysisWeatherDowngrade == weatherDowngrade &&
        _analysisCalVersion == _calibrationVersion &&
        _analysisGpsVersion == _gpsVersion &&
        _analysisCache != null) {
      return _analysisCache!;
    }
    _analysisRoute = routeResult;
    _analysisVehicle = vehicle;
    _analysisSunroof = sunroofOpen;
    _analysisTint = tinted;
    _analysisLeftCurtain = leftCurtainClosed;
    _analysisRightCurtain = rightCurtainClosed;
    _analysisWeatherDowngrade = weatherDowngrade;
    _analysisCalVersion = _calibrationVersion;
    _analysisGpsVersion = _gpsVersion;

    final nextMeta =
        <({DateTime eta, HeadingSource headingSource, int headingDeg})>[];
    _analysisCache = List.unmodifiable(routeResult.segments.map((seg) {
      final eta = estimateSegmentMidpointEta(
        midLat: seg.midLat,
        midLng: seg.midLng,
        scheduledStart: DateTime.parse(seg.startTimeIso),
        scheduledEnd: DateTime.parse(seg.endTimeIso),
        latestFix: _latestGpsFix,
        averageSpeedMps: _headingSmoother.averageSpeedMps,
      );
      final resolved = _headingSmoother.resolveHeading(
        seg.headingDeg,
        _latestGpsFix,
      );
      nextMeta.add((
        eta: eta,
        headingSource: resolved.source,
        headingDeg: resolved.headingDeg,
      ));
      return analyzeSegmentSunlight(
        seg,
        vehicle,
        sunroofOpen: sunroofOpen,
        tinted: tinted,
        etaOverride: eta,
        headingOverride: resolved.headingDeg,
        leftCurtainClosed: leftCurtainClosed,
        rightCurtainClosed: rightCurtainClosed,
        downgradeDirectSun: weatherDowngrade,
      );
    }));
    segmentDebugMeta = nextMeta;
    return _analysisCache!;
  }

  TripSunlightSummary? _summaryFor(RouteResult route, VehicleType v,
      {required bool roofOpen, required bool glassTinted}) {
    if (route.segments.isEmpty) return null;
    return TripSunlightSummary.fromAnalyses(
      route.segments
          .map((seg) => analyzeSegmentSunlight(seg, v,
              sunroofOpen: roofOpen, tinted: glassTinted))
          .toList(),
      isApproximate: route.source != 'osrm' || route.warningReason != null,
    );
  }

  void setVehicleConditions({bool? roofOpen, bool? glassTinted}) {
    if (roofOpen != null) sunroofOpen = roofOpen;
    if (glassTinted != null) tinted = glassTinted;
    notifyListeners();
  }

  bool get hasShiftAcrossTrip {
    final list = analyses;
    for (int i = 1; i < list.length; i++) {
      if (list[i].sunSide != list[i - 1].sunSide) return true;
    }
    return false;
  }

  Future<void> _init() async {
    await LocalShadeCalibrationService.instance.init();
    final loadedPrefs = await LocalStore.loadPreferences();
    final inbox = await NotificationsService.loadInbox();
    _startGpsTrackingIfPermitted();

    prefs = loadedPrefs;
    vehicle = loadedPrefs.preferredVehicle;
    unreadNotificationsCount = inbox.where((n) => !n.read).length;

    hydrated = true;
    notifyListeners();

    AnalyticsService.setCollectionEnabled(prefs.analyticsEnabled);
    refreshWeather();
    _prefetchRoute();
    AnalyticsService.trackEvent(
      'app_open',
      params: {'lang': prefs.language.name},
      enabled: prefs.analyticsEnabled,
    );

    _authSub = AuthService.authStateChanges().listen((u) async {
      final previousUid = user?.uid;
      user = u;
      authInitialized = true;
      activeTab = MainTab.plan;
      if (previousUid != u?.uid) {
        fromPlace = offlinePlaces[0];
        toPlace = offlinePlaces[1];
        departureDate = _defaultDeparture();
        vehicle = prefs.preferredVehicle;
        sunroofOpen = false;
        tinted = false;
        selectedSegIdx = 0;
        selectedSeatId = '2A';
        inspectedSeat = null;
        routeResult = buildStraightLineFallback(
            fromPlace, toPlace, departureDate, 'account-session');
      }
      if (u != null && !prefs.hasSeenOnboarding) {
        prefs = prefs.copyWith(hasSeenOnboarding: true);
        await LocalStore.savePreferences(prefs);
      }
      if (u == null) {
        savedTrips = [];
      } else {
        unawaited(NotificationsService.syncFcmToken(u.uid));
        final loadedTrips = await LocalStore.loadSavedTrips(userId: u.uid);
        if (user?.uid != u.uid) return;
        savedTrips = loadedTrips.map((trip) {
          if (trip.sunlightSummary != null) return trip;
          final dep =
              DateTime.tryParse(trip.departureIso) ?? _defaultDeparture();
          final route = buildStraightLineFallback(
              trip.from, trip.to, dep, 'saved-trip-preview');
          return trip.copyWith(
              sunlightSummary: _summaryFor(route, trip.vehicle,
                  roofOpen: trip.sunroofOpen, glassTinted: trip.tinted));
        }).toList();
      }
      notifyListeners();
      if (u != null) _openQueuedNotificationTrip();
      if (u != null) {
        try {
          final cloud = await TripsSyncService.fetchCloudTrips(u.uid);
          if (cloud.isNotEmpty) {
            if (user?.uid != u.uid) return;
            final map = {for (final t in savedTrips) t.id: t};
            for (final ct in cloud) {
              map[ct.id] = ct.copyWith(
                sunlightSummary:
                    ct.sunlightSummary ?? map[ct.id]?.sunlightSummary,
              );
            }
            savedTrips = map.values.toList();
            await LocalStore.persistSavedTrips(savedTrips, userId: u.uid);
            notifyListeners();
          }
        } catch (error) {
          debugPrint('Cloud trip refresh failed: $error');
        }
      }
    }, onError: (Object _) {
      user = null;
      savedTrips = [];
      authInitialized = true;
      activeTab = MainTab.plan;
      notifyListeners();
    });
  }

  Future<void> _startGpsTrackingIfPermitted() async {
    try {
      final perm = await Geolocator.checkPermission();
      if (perm != LocationPermission.whileInUse &&
          perm != LocationPermission.always) {
        return;
      }
      _gpsSub?.cancel();
      _gpsSub = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          distanceFilter: 15,
        ),
      ).listen((pos) {
        final fix = GpsFixSample(
          lat: pos.latitude,
          lng: pos.longitude,
          speedMps: pos.speed,
          headingDeg: pos.heading,
          timestamp: DateTime.now(),
        );
        _latestGpsFix = fix;
        _headingSmoother.addFix(fix);
        _gpsVersion++;
        notifyListeners();
      }, onError: (_) {});
    } catch (_) {}
  }

  void setLeftCurtainClosed(bool v) {
    leftCurtainClosed = v;
    notifyListeners();
  }

  void setRightCurtainClosed(bool v) {
    rightCurtainClosed = v;
    notifyListeners();
  }

  Future<void> recordShadeFeedback({
    required bool accurate,
    required double altitudeDeg,
    required double relativeAngleDeg,
  }) async {
    await LocalShadeCalibrationService.instance.recordRating(
      accurate: accurate,
      altitudeDeg: altitudeDeg,
      relativeAngleDeg: relativeAngleDeg,
    );
    _calibrationVersion++;
    notifyListeners();
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _notificationTapSub?.cancel();
    _inboxUpdatesSub?.cancel();
    _gpsSub?.cancel();
    super.dispose();
  }

  void setTab(MainTab tab) {
    activeTab = tab;
    notifyListeners();
  }

  void updatePrefs(AppPreferences next) {
    final analyticsChanged = prefs.analyticsEnabled != next.analyticsEnabled;
    prefs = next;
    LocalStore.savePreferences(next);
    if (analyticsChanged) {
      AnalyticsService.setCollectionEnabled(next.analyticsEnabled);
    }
    if (user != null) {
      TripsSyncService.syncUserPreferencesToCloud(user!.uid, next)
          .catchError((_) {});
    }
    notifyListeners();
  }

  void setLanguage(LanguageMode lang) {
    updatePrefs(prefs.copyWith(language: lang));
  }

  void setVehicle(VehicleType v, {bool persistDefault = false}) {
    vehicle = v;
    final available = analyses
        .expand((a) => a.seats)
        .where((s) => !s.isDriver && s.exposure != SeatExposure.unavailable)
        .map((s) => s.id)
        .toSet();
    if (!available.contains(selectedSeatId)) {
      selectedSeatId = available.isEmpty ? null : available.first;
    }
    if (persistDefault) {
      updatePrefs(prefs.copyWith(preferredVehicle: v));
    } else {
      notifyListeners();
    }
  }

  Future<void> refreshWeather() async {
    final seq = ++_weatherReqSeq;
    weatherLoading = true;
    notifyListeners();
    final midLat = (fromPlace.lat + toPlace.lat) / 2.0;
    final midLng = (fromPlace.lng + toPlace.lng) / 2.0;
    final result = await WeatherService.fetchForTrip(
      lat: midLat,
      lng: midLng,
      departureTime: departureDate,
    );
    if (seq != _weatherReqSeq) return;
    weather = result;
    weatherLoading = false;
    notifyListeners();
  }

  int _routeReqSeq = 0;

  Future<void> _prefetchRoute() async {
    final seq = ++_routeReqSeq;
    try {
      final res = await fetchTripRoute(fromPlace, toPlace, departureDate);
      if (seq != _routeReqSeq) return;
      if (res.source == 'osrm') {
        routeResult = res;
        selectedSegIdx = 0;
        notifyListeners();
      }
    } catch (_) {}
  }

  void setFromPlace(Place p) {
    fromPlace = p;
    routeResult =
        buildStraightLineFallback(fromPlace, toPlace, departureDate, 'offline');
    notifyListeners();
    refreshWeather();
    _prefetchRoute();
  }

  void setToPlace(Place p) {
    toPlace = p;
    routeResult =
        buildStraightLineFallback(fromPlace, toPlace, departureDate, 'offline');
    notifyListeners();
    refreshWeather();
    _prefetchRoute();
  }

  void swapPlaces() {
    final tmp = fromPlace;
    fromPlace = toPlace;
    toPlace = tmp;
    routeResult =
        buildStraightLineFallback(fromPlace, toPlace, departureDate, 'offline');
    notifyListeners();
    refreshWeather();
    _prefetchRoute();
  }

  void setDepartureDate(DateTime nextDep) {
    departureDate = nextDep;
    if (routeResult.source == 'osrm' && routeResult.segments.isNotEmpty) {
      final origStart = DateTime.parse(routeResult.segments.first.startTimeIso);
      final delta = nextDep.difference(origStart);
      routeResult = RouteResult(
        segments: routeResult.segments
            .map((seg) => seg.copyWith(
                  startTimeIso: DateTime.parse(seg.startTimeIso)
                      .add(delta)
                      .toIso8601String(),
                  endTimeIso: DateTime.parse(seg.endTimeIso)
                      .add(delta)
                      .toIso8601String(),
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

  void inspectSeat(SeatResult seat) {
    if (seat.isDriver || seat.exposure == SeatExposure.unavailable) return;
    inspectedSeat = seat;
    notifyListeners();
  }

  void selectSeat(SeatResult seat) {
    if (seat.isDriver || seat.exposure == SeatExposure.unavailable) return;
    selectedSeatId = seat.id;
    inspectedSeat = null;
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
    refreshWeather();

    AnalyticsService.trackEvent(
      'sun_check_run',
      params: {
        'vehicle': vehicle.name,
        'segments': res.segments.length,
        'source': res.source
      },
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
      routeKey:
          '${fromPlace.id}:${toPlace.id}:${departureDate.toIso8601String()}',
      tripPayload: {
        'from': fromPlace.toJson(),
        'to': toPlace.toJson(),
        'departure': departureDate.toIso8601String(),
        'vehicle': vehicle.name,
      },
      leadMinutes: prefs.notifyLeadMinutes,
      notifyBeforeDeparture: prefs.notifyBeforeDeparture,
      notifyBeforeTurn: prefs.notifyBeforeTurn,
    );
    await refreshUnreadCount();
    return count;
  }

  Future<void> _openQueuedNotificationTrip() async {
    if (user == null ||
        !authInitialized ||
        _queuedNotificationPayload == null) {
      return;
    }
    final raw = _queuedNotificationPayload!;
    _queuedNotificationPayload = null;
    try {
      final data = jsonDecode(raw) as Map<String, dynamic>;
      fromPlace =
          Place.fromJson(Map<String, dynamic>.from(data['from'] as Map));
      toPlace = Place.fromJson(Map<String, dynamic>.from(data['to'] as Map));
      final departure = DateTime.tryParse(data['departure'] as String? ?? '');
      if (departure != null) departureDate = departure;
      final name = data['vehicle'] as String?;
      vehicle = VehicleType.values
          .firstWhere((v) => v.name == name, orElse: () => vehicle);
      activeTab = MainTab.plan;
      notifyListeners();
      await checkSunlight();
    } catch (e) {
      debugPrint('Unable to open notification trip: $e');
    }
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
    final userId = user?.uid;
    if (userId == null) return;
    final trip = SavedTrip(
      id: '${fromPlace.id}-${toPlace.id}-${DateTime.now().millisecondsSinceEpoch}',
      from: fromPlace,
      to: toPlace,
      departureIso: departureDate.toIso8601String(),
      vehicle: vehicle,
      createdAt: DateTime.now().toIso8601String(),
      sunlightSummary: _summaryFor(routeResult, vehicle,
          roofOpen: sunroofOpen, glassTinted: tinted),
      sunroofOpen: sunroofOpen,
      tinted: tinted,
    );
    savedTrips = [trip, ...savedTrips].take(20).toList();
    await LocalStore.persistSavedTrips(savedTrips, userId: userId);
    notifyListeners();

    if (user?.uid == userId) {
      try {
        final synced = await TripsSyncService.pushTripToCloud(userId, trip);
        if (user?.uid != userId) return;
        savedTrips =
            savedTrips.map((t) => t.id == synced.id ? synced : t).toList();
        await LocalStore.persistSavedTrips(savedTrips, userId: userId);
        notifyListeners();
      } catch (error) {
        throw StateError(
            'Trip was saved locally but cloud sync failed: $error');
      }
    }
  }

  Future<void> deleteTrip(String tripId) async {
    final userId = user?.uid;
    if (userId == null) return;
    savedTrips = savedTrips.where((t) => t.id != tripId).toList();
    await LocalStore.persistSavedTrips(savedTrips, userId: userId);
    notifyListeners();
    if (user?.uid == userId) {
      await TripsSyncService.removeTripFromCloud(userId, tripId);
    }
  }

  Future<void> loadSavedTrip(SavedTrip trip) async {
    final userId = user?.uid;
    if (userId == null) return;
    final dep = DateTime.parse(trip.departureIso);
    fromPlace = trip.from;
    toPlace = trip.to;
    departureDate = dep;
    vehicle = trip.vehicle;
    sunroofOpen = trip.sunroofOpen;
    tinted = trip.tinted;
    isCheckingRoute = true;
    notifyListeners();

    final res = await fetchTripRoute(trip.from, trip.to, dep);
    if (user?.uid != userId) return;
    routeResult = res;
    final updatedTrip = trip.copyWith(
        sunlightSummary: _summaryFor(res, trip.vehicle,
            roofOpen: trip.sunroofOpen, glassTinted: trip.tinted));
    savedTrips =
        savedTrips.map((t) => t.id == trip.id ? updatedTrip : t).toList();
    await LocalStore.persistSavedTrips(savedTrips, userId: userId);
    selectedSegIdx = 0;
    isCheckingRoute = false;
    activeTab = MainTab.seats;
    notifyListeners();
  }

  Future<void> syncNow() async {
    final userId = user?.uid;
    if (userId == null) return;
    final synced = <SavedTrip>[];
    var failed = false;
    for (final t in savedTrips) {
      try {
        synced.add(await TripsSyncService.pushTripToCloud(userId, t));
      } catch (error) {
        debugPrint('Trip cloud sync failed for ${t.id}: $error');
        failed = true;
        synced.add(t);
      }
    }
    if (user?.uid != userId) return;
    savedTrips = synced;
    await LocalStore.persistSavedTrips(savedTrips, userId: userId);
    notifyListeners();
    if (failed) throw StateError('Some trips could not be synchronized.');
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
  const daysAr = [
    'الأحد',
    'الإثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
    'السبت'
  ];
  const daysEn = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
  const monthsAr = [
    'يناير',
    'فبراير',
    'مارس',
    'أبريل',
    'مايو',
    'يونيو',
    'يوليو',
    'أغسطس',
    'سبتمبر',
    'أكتوبر',
    'نوفمبر',
    'ديسمبر'
  ];
  const monthsEn = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec'
  ];
  final wd = date.weekday % 7; // Sunday=7->0, Mon=1..Sat=6
  if (isAr) {
    return '${daysAr[wd]}، ${date.day} ${monthsAr[date.month - 1]}';
  }
  return '${daysEn[wd]}, ${monthsEn[date.month - 1]} ${date.day}';
}
