enum LanguageMode { en, ar }

enum VehicleType { microbus, coach, car }

enum SeatExposure { direct, partial, shade, unavailable }

enum SunSide { left, right, ahead, behind, none }

enum DistanceUnit { km, mi }

enum TimeFormat { h12, h24 }

enum NotificationCategory { departure, turnShift, sunTip, system }

enum MainTab { plan, seats, timeline, saved, settings }

class LatLngPoint {
  final double lat;
  final double lng;

  const LatLngPoint({required this.lat, required this.lng});

  Map<String, dynamic> toJson() => {'lat': lat, 'lng': lng};

  factory LatLngPoint.fromJson(Map<String, dynamic> json) => LatLngPoint(
        lat: (json['lat'] as num).toDouble(),
        lng: (json['lng'] as num).toDouble(),
      );
}

class Place {
  final String id;
  final String nameEn;
  final String nameAr;
  final double lat;
  final double lng;
  final String? region;

  const Place({
    required this.id,
    required this.nameEn,
    required this.nameAr,
    required this.lat,
    required this.lng,
    this.region,
  });

  String label(bool isAr) => isAr ? nameAr : nameEn;

  Map<String, dynamic> toJson() => {
        'id': id,
        'nameEn': nameEn,
        'nameAr': nameAr,
        'lat': lat,
        'lng': lng,
        if (region != null) 'region': region,
      };

  factory Place.fromJson(Map<String, dynamic> json) => Place(
        id: (json['id'] as String?) ?? 'place',
        nameEn: (json['nameEn'] as String?) ?? '',
        nameAr: (json['nameAr'] as String?) ?? '',
        lat: (json['lat'] as num?)?.toDouble() ?? 30.0444,
        lng: (json['lng'] as num?)?.toDouble() ?? 31.2357,
        region: json['region'] as String?,
      );
}

class RouteSegment {
  final String id;
  final int index;
  final String startNameEn;
  final String startNameAr;
  final String endNameEn;
  final String endNameAr;
  final double startLat;
  final double startLng;
  final double endLat;
  final double endLng;
  final double midLat;
  final double midLng;
  final int headingDeg;
  final String startTimeIso;
  final String endTimeIso;
  final int durationMinutes;
  final double distanceKm;
  final bool isApproximate;

  const RouteSegment({
    required this.id,
    required this.index,
    required this.startNameEn,
    required this.startNameAr,
    required this.endNameEn,
    required this.endNameAr,
    required this.startLat,
    required this.startLng,
    required this.endLat,
    required this.endLng,
    required this.midLat,
    required this.midLng,
    required this.headingDeg,
    required this.startTimeIso,
    required this.endTimeIso,
    required this.durationMinutes,
    required this.distanceKm,
    required this.isApproximate,
  });

  RouteSegment copyWith({String? startTimeIso, String? endTimeIso}) =>
      RouteSegment(
        id: id,
        index: index,
        startNameEn: startNameEn,
        startNameAr: startNameAr,
        endNameEn: endNameEn,
        endNameAr: endNameAr,
        startLat: startLat,
        startLng: startLng,
        endLat: endLat,
        endLng: endLng,
        midLat: midLat,
        midLng: midLng,
        headingDeg: headingDeg,
        startTimeIso: startTimeIso ?? this.startTimeIso,
        endTimeIso: endTimeIso ?? this.endTimeIso,
        durationMinutes: durationMinutes,
        distanceKm: distanceKm,
        isApproximate: isApproximate,
      );
}

class RouteResult {
  final List<RouteSegment> segments;
  final List<LatLngPoint> polyline;
  final double totalDistanceKm;
  final int totalDurationMinutes;
  final String source; // 'osrm' | 'straight-line-fallback'
  final String? warningReason;

  const RouteResult({
    required this.segments,
    required this.polyline,
    required this.totalDistanceKm,
    required this.totalDurationMinutes,
    required this.source,
    this.warningReason,
  });
}

class SeatSpec {
  final String id;
  final int row;
  final String side; // 'left' | 'center' | 'right'
  final bool isWindow;
  final bool isDriver;
  final bool isJumpSeat;
  final bool isRearBench;

  const SeatSpec({
    required this.id,
    required this.row,
    required this.side,
    required this.isWindow,
    this.isDriver = false,
    this.isJumpSeat = false,
    this.isRearBench = false,
  });
}

class SeatResult extends SeatSpec {
  final SeatExposure exposure;
  final String explanationEn;
  final String explanationAr;

  const SeatResult({
    required super.id,
    required super.row,
    required super.side,
    required super.isWindow,
    super.isDriver,
    super.isJumpSeat,
    super.isRearBench,
    required this.exposure,
    required this.explanationEn,
    required this.explanationAr,
  });
}

class SegmentSunlightAnalysis {
  final RouteSegment segment;
  final SunSide sunSide;
  final int solarAzimuthDeg;
  final int solarAltitudeDeg;
  final int relativeAngleDeg;
  final bool isAfterSunset;
  final bool isOverhead;
  final bool isApproximate;
  final List<SeatResult> seats;
  final int directCount;
  final int partialCount;
  final int shadeCount;

  const SegmentSunlightAnalysis({
    required this.segment,
    required this.sunSide,
    required this.solarAzimuthDeg,
    required this.solarAltitudeDeg,
    required this.relativeAngleDeg,
    required this.isAfterSunset,
    required this.isOverhead,
    required this.isApproximate,
    required this.seats,
    required this.directCount,
    required this.partialCount,
    required this.shadeCount,
  });
}

class TripSunlightSummary {
  final int directPercent;
  final int partialPercent;
  final int shadePercent;
  final int segmentCount;
  final int seatCount;
  final bool isApproximate;

  const TripSunlightSummary(
      {required this.directPercent,
      required this.partialPercent,
      required this.shadePercent,
      required this.segmentCount,
      required this.seatCount,
      required this.isApproximate});

  factory TripSunlightSummary.fromAnalyses(
      List<SegmentSunlightAnalysis> analyses,
      {required bool isApproximate}) {
    final direct = analyses.fold<int>(0, (n, a) => n + a.directCount);
    final partial = analyses.fold<int>(0, (n, a) => n + a.partialCount);
    final shade = analyses.fold<int>(0, (n, a) => n + a.shadeCount);
    final total = direct + partial + shade;
    if (total == 0) {
      return TripSunlightSummary(
          directPercent: 0,
          partialPercent: 0,
          shadePercent: 0,
          segmentCount: analyses.length,
          seatCount: 0,
          isApproximate: isApproximate);
    }
    return TripSunlightSummary(
        directPercent: (direct * 100 / total).round(),
        partialPercent: (partial * 100 / total).round(),
        shadePercent: (shade * 100 / total).round(),
        segmentCount: analyses.length,
        seatCount: (total / analyses.length).round(),
        isApproximate: isApproximate);
  }

  Map<String, dynamic> toJson() => {
        'directPercent': directPercent,
        'partialPercent': partialPercent,
        'shadePercent': shadePercent,
        'segmentCount': segmentCount,
        'seatCount': seatCount,
        'isApproximate': isApproximate
      };
  factory TripSunlightSummary.fromJson(Map<String, dynamic> json) =>
      TripSunlightSummary(
          directPercent: json['directPercent'] as int? ?? 0,
          partialPercent: json['partialPercent'] as int? ?? 0,
          shadePercent: json['shadePercent'] as int? ?? 0,
          segmentCount: json['segmentCount'] as int? ?? 0,
          seatCount: json['seatCount'] as int? ?? 0,
          isApproximate: json['isApproximate'] as bool? ?? true);
}

class SavedTrip {
  final String id;
  final Place from;
  final Place to;
  final String departureIso;
  final VehicleType vehicle;
  final String createdAt;
  final bool syncedToCloud;
  final TripSunlightSummary? sunlightSummary;
  final bool sunroofOpen;
  final bool tinted;

  const SavedTrip({
    required this.id,
    required this.from,
    required this.to,
    required this.departureIso,
    required this.vehicle,
    required this.createdAt,
    this.syncedToCloud = false,
    this.sunlightSummary,
    this.sunroofOpen = false,
    this.tinted = false,
  });

  SavedTrip copyWith(
          {bool? syncedToCloud, TripSunlightSummary? sunlightSummary}) =>
      SavedTrip(
        id: id,
        from: from,
        to: to,
        departureIso: departureIso,
        vehicle: vehicle,
        createdAt: createdAt,
        syncedToCloud: syncedToCloud ?? this.syncedToCloud,
        sunlightSummary: sunlightSummary ?? this.sunlightSummary,
        sunroofOpen: sunroofOpen,
        tinted: tinted,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'from': from.toJson(),
        'to': to.toJson(),
        'departureIso': departureIso,
        'vehicle': vehicle.name,
        'createdAt': createdAt,
        'syncedToCloud': syncedToCloud,
        'sunlightSummary': sunlightSummary?.toJson(),
        'sunroofOpen': sunroofOpen,
        'tinted': tinted,
      };

  factory SavedTrip.fromJson(Map<String, dynamic> json) {
    final vName = (json['vehicle'] as String?) ?? 'microbus';
    final veh = VehicleType.values.firstWhere(
      (e) => e.name == vName,
      orElse: () => VehicleType.microbus,
    );
    return SavedTrip(
      id: (json['id'] as String?) ?? '',
      from: Place.fromJson(
          Map<String, dynamic>.from((json['from'] as Map?) ?? {})),
      to: Place.fromJson(Map<String, dynamic>.from((json['to'] as Map?) ?? {})),
      departureIso:
          (json['departureIso'] as String?) ?? DateTime.now().toIso8601String(),
      vehicle: veh,
      createdAt:
          (json['createdAt'] as String?) ?? DateTime.now().toIso8601String(),
      syncedToCloud: (json['syncedToCloud'] as bool?) ?? false,
      sunlightSummary: json['sunlightSummary'] is Map
          ? TripSunlightSummary.fromJson(
              Map<String, dynamic>.from(json['sunlightSummary'] as Map))
          : null,
      sunroofOpen: json['sunroofOpen'] as bool? ?? false,
      tinted: json['tinted'] as bool? ?? false,
    );
  }
}

class AppPreferences {
  final LanguageMode language;
  final DistanceUnit distanceUnit;
  final TimeFormat timeFormat;
  final bool hasSeenOnboarding;
  final VehicleType preferredVehicle;
  final bool notificationsEnabled;
  final bool notifyBeforeDeparture;
  final bool notifyBeforeTurn;
  final int notifyLeadMinutes; // 10 | 20 | 30
  final bool analyticsEnabled;

  const AppPreferences({
    this.language = LanguageMode.ar,
    this.distanceUnit = DistanceUnit.km,
    this.timeFormat = TimeFormat.h12,
    this.hasSeenOnboarding = false,
    this.preferredVehicle = VehicleType.microbus,
    this.notificationsEnabled = true,
    this.notifyBeforeDeparture = true,
    this.notifyBeforeTurn = true,
    this.notifyLeadMinutes = 10,
    this.analyticsEnabled = true,
  });

  AppPreferences copyWith({
    LanguageMode? language,
    DistanceUnit? distanceUnit,
    TimeFormat? timeFormat,
    bool? hasSeenOnboarding,
    VehicleType? preferredVehicle,
    bool? notificationsEnabled,
    bool? notifyBeforeDeparture,
    bool? notifyBeforeTurn,
    int? notifyLeadMinutes,
    bool? analyticsEnabled,
  }) =>
      AppPreferences(
        language: language ?? this.language,
        distanceUnit: distanceUnit ?? this.distanceUnit,
        timeFormat: timeFormat ?? this.timeFormat,
        hasSeenOnboarding: hasSeenOnboarding ?? this.hasSeenOnboarding,
        preferredVehicle: preferredVehicle ?? this.preferredVehicle,
        notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
        notifyBeforeDeparture:
            notifyBeforeDeparture ?? this.notifyBeforeDeparture,
        notifyBeforeTurn: notifyBeforeTurn ?? this.notifyBeforeTurn,
        notifyLeadMinutes: notifyLeadMinutes ?? this.notifyLeadMinutes,
        analyticsEnabled: analyticsEnabled ?? this.analyticsEnabled,
      );

  Map<String, dynamic> toJson() => {
        'language': language.name,
        'distanceUnit': distanceUnit.name,
        'timeFormat': timeFormat == TimeFormat.h24 ? '24h' : '12h',
        'hasSeenOnboarding': hasSeenOnboarding,
        'preferredVehicle': preferredVehicle.name,
        'notificationsEnabled': notificationsEnabled,
        'notifyBeforeDeparture': notifyBeforeDeparture,
        'notifyBeforeTurn': notifyBeforeTurn,
        'notifyLeadMinutes': notifyLeadMinutes,
        'analyticsEnabled': analyticsEnabled,
      };

  factory AppPreferences.fromJson(Map<String, dynamic> json) {
    final lang = (json['language'] == 'en') ? LanguageMode.en : LanguageMode.ar;
    final unit =
        (json['distanceUnit'] == 'mi') ? DistanceUnit.mi : DistanceUnit.km;
    final tf = (json['timeFormat'] == '24h') ? TimeFormat.h24 : TimeFormat.h12;
    final veh = VehicleType.values.firstWhere(
      (e) => e.name == json['preferredVehicle'],
      orElse: () => VehicleType.microbus,
    );
    final lead = (json['notifyLeadMinutes'] as num?)?.toInt() ?? 10;
    return AppPreferences(
      language: lang,
      distanceUnit: unit,
      timeFormat: tf,
      hasSeenOnboarding: (json['hasSeenOnboarding'] as bool?) ?? false,
      preferredVehicle: veh,
      notificationsEnabled: (json['notificationsEnabled'] as bool?) ?? true,
      notifyBeforeDeparture: (json['notifyBeforeDeparture'] as bool?) ?? true,
      notifyBeforeTurn: (json['notifyBeforeTurn'] as bool?) ?? true,
      notifyLeadMinutes: (lead == 20 || lead == 30) ? lead : 10,
      analyticsEnabled: (json['analyticsEnabled'] as bool?) ?? true,
    );
  }
}

class NotificationItem {
  final String id;
  final String titleAr;
  final String titleEn;
  final String bodyAr;
  final String bodyEn;
  final NotificationCategory category;
  final String createdAtIso;
  final String? scheduledForIso;
  final bool read;

  const NotificationItem({
    required this.id,
    required this.titleAr,
    required this.titleEn,
    required this.bodyAr,
    required this.bodyEn,
    required this.category,
    required this.createdAtIso,
    this.scheduledForIso,
    this.read = false,
  });

  NotificationItem copyWith({bool? read}) => NotificationItem(
        id: id,
        titleAr: titleAr,
        titleEn: titleEn,
        bodyAr: bodyAr,
        bodyEn: bodyEn,
        category: category,
        createdAtIso: createdAtIso,
        scheduledForIso: scheduledForIso,
        read: read ?? this.read,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'titleAr': titleAr,
        'titleEn': titleEn,
        'bodyAr': bodyAr,
        'bodyEn': bodyEn,
        'category': category.name,
        'createdAtIso': createdAtIso,
        if (scheduledForIso != null) 'scheduledForIso': scheduledForIso,
        'read': read,
      };

  factory NotificationItem.fromJson(Map<String, dynamic> json) {
    final cat = NotificationCategory.values.firstWhere(
      (e) => e.name == json['category'],
      orElse: () => NotificationCategory.system,
    );
    return NotificationItem(
      id: (json['id'] as String?) ?? '',
      titleAr: (json['titleAr'] as String?) ?? '',
      titleEn: (json['titleEn'] as String?) ?? '',
      bodyAr: (json['bodyAr'] as String?) ?? '',
      bodyEn: (json['bodyEn'] as String?) ?? '',
      category: cat,
      createdAtIso:
          (json['createdAtIso'] as String?) ?? DateTime.now().toIso8601String(),
      scheduledForIso: json['scheduledForIso'] as String?,
      read: (json['read'] as bool?) ?? false,
    );
  }
}

class DaySolarPoint {
  final int minuteOfDay;
  final String timeIso;
  final int azimuthDeg;
  final double altitudeDeg;
  final SunSide sunSide;
  final String intensityLabelAr;
  final String intensityLabelEn;

  const DaySolarPoint({
    required this.minuteOfDay,
    required this.timeIso,
    required this.azimuthDeg,
    required this.altitudeDeg,
    required this.sunSide,
    required this.intensityLabelAr,
    required this.intensityLabelEn,
  });
}

class DaySolarSummary {
  final DateTime sunrise;
  final DateTime solarNoon;
  final DateTime sunset;
  final DateTime goldenHour;
  final int maxAltitudeDeg;
  final List<DaySolarPoint> points;

  const DaySolarSummary({
    required this.sunrise,
    required this.solarNoon,
    required this.sunset,
    required this.goldenHour,
    required this.maxAltitudeDeg,
    required this.points,
  });
}
