import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import '../models/app_models.dart';
import '../services/remote_config_service.dart';
import '../solar/sun_calculator.dart';
import '../state/app_controller.dart';
import '../theme/tokens.dart';

class PlanTripScreen extends StatefulWidget {
  final AppController ctrl;
  final VoidCallback onOpenNotifications;

  const PlanTripScreen({
    super.key,
    required this.ctrl,
    required this.onOpenNotifications,
  });

  @override
  State<PlanTripScreen> createState() => _PlanTripScreenState();
}

class _PlanTripScreenState extends State<PlanTripScreen> {
  String? _gpsStatus;
  bool _gpsLoading = false;
  bool _savedNotice = false;

  Future<void> _useCurrentLocation() async {
    setState(() {
      _gpsStatus = null;
      _gpsLoading = true;
    });
    final s = widget.ctrl.s;
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        setState(() {
          _gpsStatus = s.gpsDenied;
          _gpsLoading = false;
        });
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings:
            const LocationSettings(accuracy: LocationAccuracy.medium),
      ).timeout(const Duration(seconds: 6));
      String label =
          '${pos.latitude.toStringAsFixed(3)}, ${pos.longitude.toStringAsFixed(3)}';
      try {
        final placemarks =
            await placemarkFromCoordinates(pos.latitude, pos.longitude);
        if (placemarks.isNotEmpty) {
          final area = placemarks.first.locality ??
              placemarks.first.subAdministrativeArea ??
              placemarks.first.administrativeArea;
          if (area != null && area.isNotEmpty) label = area;
        }
      } catch (_) {}

      widget.ctrl.setFromPlace(Place(
        id: 'gps-current',
        nameEn: label,
        nameAr: label,
        lat: pos.latitude,
        lng: pos.longitude,
      ));
    } catch (_) {
      setState(() => _gpsStatus = s.gpsWeak);
    } finally {
      if (mounted) setState(() => _gpsLoading = false);
    }
  }

  Future<void> _handleSave() async {
    try {
      await widget.ctrl.saveCurrentTrip();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(widget.ctrl.isRTL
              ? 'حُفظت الرحلة على الجهاز لكن تعذرت مزامنتها مع السحابة.'
              : 'Trip saved on this device, but cloud sync failed.'),
        ));
      }
    }
    if (!mounted) return;
    setState(() => _savedNotice = true);
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _savedNotice = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.ctrl;
    final s = c.s;
    final isAr = c.isRTL;
    final analyses = c.analyses;
    final currentAnalysis = analyses.isNotEmpty
        ? analyses[c.selectedSegIdx.clamp(0, analyses.length - 1)]
        : null;

    final direct = currentAnalysis?.directCount ?? 0;
    final partial = currentAnalysis?.partialCount ?? 0;
    final shade = currentAnalysis?.shadeCount ?? 0;
    final total = math.max(1, direct + partial + shade);
    final directPct = ((direct / total) * 100).round();
    final partialPct = ((partial / total) * 100).round();
    final shadePct = math.max(0, 100 - directPct - partialPct);

    final bestSideLabel = currentAnalysis == null
        ? s.analysisNotReady
        : currentAnalysis.isAfterSunset
            ? (isAr ? 'مظلّل بالكامل' : 'Full Shade')
            : currentAnalysis.sunSide == SunSide.right
                ? (isAr ? 'أفضل جهة: اليسار' : 'Best: Left Side')
                : currentAnalysis.sunSide == SunSide.left
                    ? (isAr ? 'أفضل جهة: اليمين' : 'Best: Right Side')
                    : (isAr ? 'شمس متوسطة' : 'Balanced Shade');

    final routeTitle = isAr
        ? '${c.fromPlace.nameAr} ← ${c.toPlace.nameAr}'
        : '${c.fromPlace.nameEn} → ${c.toPlace.nameEn}';

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 18),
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
                      formatDateDisplay(c.departureDate, isAr),
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      isAr
                          ? 'صباح الخير، خطّط لمقعدك'
                          : 'Plan Your Shaded Seat',
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              GestureDetector(
                onTap: () =>
                    c.setLanguage(isAr ? LanguageMode.en : LanguageMode.ar),
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.cardWhite,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.borderSubtle),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    isAr ? 'EN' : 'ع',
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: widget.onOpenNotifications,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppColors.cardWhite,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.borderSubtle),
                      ),
                      child: const Icon(Icons.notifications_none,
                          size: 19, color: AppColors.textPrimary),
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
          const SizedBox(height: 12),

          // Remote Config Promo Tip
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: AppColors.cardWhite,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: AppColors.borderSubtle),
            ),
            child: Row(
              children: [
                const Icon(Icons.wb_sunny_outlined,
                    size: 16, color: AppColors.sunBright),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isAr
                        ? RemoteConfigService.promoTipAr
                        : RemoteConfigService.promoTipEn,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // Orange Hero Card
          Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: AppColors.sunDirect,
              borderRadius: BorderRadius.circular(AppRadius.lg),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFD9640F).withValues(alpha: 0.20),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Stack(
              children: [
                Positioned(
                  left: -34,
                  bottom: -44,
                  child: Container(
                    width: 120,
                    height: 120,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                          color: Colors.white.withValues(alpha: 0.16),
                          width: 16),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.18),
                              borderRadius:
                                  BorderRadius.circular(AppRadius.pill),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.directions_bus_outlined,
                                    size: 13, color: Colors.white),
                                const SizedBox(width: 5),
                                Text(
                                  s.vehicleLabel(c.vehicle),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.24),
                              borderRadius:
                                  BorderRadius.circular(AppRadius.pill),
                            ),
                            child: Text(
                              bestSideLabel,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        isAr ? 'رحلتك $routeTitle' : routeTitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            isAr
                                ? 'الانطلاق ${formatTimeDisplay(c.departureDate, c.prefs.timeFormat, isAr)}'
                                : 'Departs ${formatTimeDisplay(c.departureDate, c.prefs.timeFormat, isAr)}',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.88),
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          GestureDetector(
                            onTap: () => c.setTab(MainTab.seats),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 8),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius:
                                    BorderRadius.circular(AppRadius.pill),
                              ),
                              child: Text(
                                isAr ? 'اعرض المقاعد' : 'View Seats',
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Trip Form Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.cardWhite,
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(color: AppColors.borderSubtle),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF784614).withValues(alpha: 0.06),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      s.planTitle,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Row(
                      children: [
                        GestureDetector(
                          onTap: _gpsLoading ? null : _useCurrentLocation,
                          child: Row(
                            children: [
                              if (_gpsLoading)
                                const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppColors.sunDirect),
                                )
                              else
                                const Icon(Icons.my_location,
                                    size: 14, color: AppColors.sunDirect),
                              const SizedBox(width: 4),
                              Text(
                                isAr ? 'موقعي' : 'GPS',
                                style: const TextStyle(
                                  color: AppColors.accentDim,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        GestureDetector(
                          onTap: c.swapPlaces,
                          child: Row(
                            children: [
                              const Icon(Icons.swap_vert,
                                  size: 15, color: AppColors.sunDirect),
                              const SizedBox(width: 3),
                              Text(
                                isAr ? 'تبديل' : 'Swap',
                                style: const TextStyle(
                                  color: AppColors.accentDim,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                if (_gpsStatus != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _gpsStatus!,
                    style: const TextStyle(
                      color: AppColors.sunBright,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                _PlaceRow(
                  icon: Icons.radio_button_checked,
                  label: isAr
                      ? 'نقطة الانطلاق (موقف أو موقعك)'
                      : 'From (Stand or GPS)',
                  value: c.fromPlace.label(isAr),
                  onTap: () => c.openSearchFor('from'),
                ),
                const SizedBox(height: 10),
                _PlaceRow(
                  icon: Icons.location_on,
                  label: isAr ? 'الوجهة (موقف الوصول)' : 'Destination Stand',
                  value: c.toPlace.label(isAr),
                  onTap: () => c.openSearchFor('to'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _StepperChip(
                        value: formatDateDisplay(c.departureDate, isAr),
                        onMinus: () => c.setDepartureDate(
                            c.departureDate.subtract(const Duration(days: 1))),
                        onPlus: () => c.setDepartureDate(
                            c.departureDate.add(const Duration(days: 1))),
                        onCenterTap: () => c.setTab(MainTab.timeline),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _StepperChip(
                        value: formatTimeDisplay(
                            c.departureDate, c.prefs.timeFormat, isAr),
                        onMinus: () => c.setDepartureDate(c.departureDate
                            .subtract(const Duration(minutes: 30))),
                        onPlus: () => c.setDepartureDate(
                            c.departureDate.add(const Duration(minutes: 30))),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                // Vehicle Segmented Toggle
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: AppColors.bgCanvas,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    border: Border.all(color: AppColors.borderStrong),
                  ),
                  child: Row(
                    children: VehicleType.values.map((v) {
                      final act = v == c.vehicle;
                      return Expanded(
                        child: GestureDetector(
                          onTap: () => c.setVehicle(v),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              color: act
                                  ? AppColors.cardWhite
                                  : Colors.transparent,
                              borderRadius:
                                  BorderRadius.circular(AppRadius.pill),
                              border: act
                                  ? Border.all(color: AppColors.borderSubtle)
                                  : null,
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              s.vehicleLabel(v),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight:
                                    act ? FontWeight.w800 : FontWeight.w600,
                                color: act
                                    ? AppColors.textPrimary
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 54,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.btnDark,
                      foregroundColor: Colors.white,
                      shape: const StadiumBorder(),
                      elevation: 0,
                    ),
                    onPressed: c.isCheckingRoute ? null : c.checkSunlight,
                    child: c.isCheckingRoute
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                                color: Colors.white, strokeWidth: 2),
                          )
                        : Text(
                            s.checkSunlight,
                            style: const TextStyle(
                                fontSize: 15, fontWeight: FontWeight.w800),
                          ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Today's & Saved Trips
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                isAr ? 'رحلات اليوم والمحفوظة' : "Today's & Saved Trips",
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              GestureDetector(
                onTap: _handleSave,
                child: Text(
                  _savedNotice ? s.tripSaved : s.saveTrip,
                  style: const TextStyle(
                    color: AppColors.accentDim,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ...c.savedTrips.take(2).map((trip) {
            final label = isAr
                ? '${trip.from.nameAr} ← ${trip.to.nameAr}'
                : '${trip.from.nameEn} → ${trip.to.nameEn}';
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: GestureDetector(
                onTap: () => c.loadSavedTrip(trip),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.cardWhite,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(color: AppColors.borderSubtle),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 4,
                        height: 36,
                        decoration: BoxDecoration(
                          color: AppColors.sunDirect,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              '${formatTimeDisplay(DateTime.parse(trip.departureIso), c.prefs.timeFormat, isAr)} · ${s.vehicleLabel(trip.vehicle)}',
                              style: const TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 11.5),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFEAD6),
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                        child: Text(
                          trip.sunlightSummary == null
                              ? s.tripAnalysisPending
                              : s.tripSunlightSummary(trip.sunlightSummary!),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.sunBright,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
          const SizedBox(height: 6),

          if (currentAnalysis == null)
            Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                    color: AppColors.cardWhite,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(color: AppColors.borderSubtle)),
                child: Text(s.analysisNotReady,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.textSecondary)))
          else
            // 3 Stat Ring Cards
            Row(
              children: [
                Expanded(
                  child: _StatRingCard(
                    percent: directPct,
                    color: AppColors.sunDirect,
                    track: const Color(0xFFFFEAD6),
                    label: s.directSun,
                    countText: isAr ? '$direct من $total' : '$direct / $total',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _StatRingCard(
                    percent: partialPct,
                    color: AppColors.sunPartial,
                    track: const Color(0xFFFFF1D1),
                    label: s.partialSun,
                    countText:
                        isAr ? '$partial من $total' : '$partial / $total',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _StatRingCard(
                    percent: shadePct,
                    color: AppColors.shadeBorder,
                    track: const Color(0xFFE3ECF9),
                    label: s.shade,
                    countText: isAr ? '$shade من $total' : '$shade / $total',
                  ),
                ),
              ],
            ),
          if (c.weather != null || c.weatherLoading) ...[
            const SizedBox(height: 12),
            _WeatherTripCard(
              weather: c.weather,
              loading: c.weatherLoading,
              isAr: isAr,
            ),
          ],
          if (c.routeResult.segments.isNotEmpty) ...[
            const SizedBox(height: 12),
            _BestDepartureStrip(
              ctrl: c,
              isAr: isAr,
            ),
            const SizedBox(height: 12),
            _GoldenRoundTripCard(
              ctrl: c,
              isAr: isAr,
            ),
          ],
          const SizedBox(height: 12),
          GestureDetector(
            onTap: () async {
              final fromName = isAr ? c.fromPlace.nameAr : c.fromPlace.nameEn;
              final toName = isAr ? c.toPlace.nameAr : c.toPlace.nameEn;
              final timeStr = formatTimeDisplay(
                  c.departureDate, c.prefs.timeFormat, isAr);
              final seatId = c.selectedSeatId;
              final weatherLine = c.weather != null
                  ? (isAr
                      ? '\nالطقس المتوقع: ${c.weather!.label(true)} (${c.weather!.temperatureC.round()}° · مطر ${c.weather!.rainProbability}%)'
                      : '\nWeather: ${c.weather!.label(false)} (${c.weather!.temperatureC.round()}°C · Rain ${c.weather!.rainProbability}%)')
                  : '';
              final shareMsg = isAr
                  ? 'رحلتي على تطبيق ضِل ☀️\nمن: $fromName\nإلى: $toName\nالموعد: $timeStr\nأفضل مقعد مظلل: $seatId$weatherLine'
                  : 'My Dill trip ☀️\nFrom: $fromName\nTo: $toName\nDeparture: $timeStr\nBest shaded seat: $seatId$weatherLine';
              try {
                await const MethodChannel('com.dill.app/launcher')
                    .invokeMethod('shareText', {'text': shareMsg});
              } catch (_) {}
            },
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
                  const Icon(Icons.share_outlined,
                      size: 17, color: AppColors.textPrimary),
                  const SizedBox(width: 8),
                  Text(
                    isAr
                        ? 'مشاركة تفاصيل الرحلة والمقعد'
                        : 'Share Trip & Shaded Seat',
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 12.5,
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

class _WeatherTripCard extends StatelessWidget {
  final dynamic weather;
  final bool loading;
  final bool isAr;

  const _WeatherTripCard({
    required this.weather,
    required this.loading,
    required this.isAr,
  });

  @override
  Widget build(BuildContext context) {
    if (weather == null && loading) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.cardWhite,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: AppColors.borderSubtle),
        ),
        child: Row(
          children: [
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                  strokeWidth: 2, color: AppColors.accent),
            ),
            const SizedBox(width: 10),
            Text(
              isAr ? 'جاري جلب حالة الطقس والمطر...' : 'Loading trip weather...',
              style: const TextStyle(
                  color: AppColors.textSecondary, fontSize: 12),
            ),
          ],
        ),
      );
    }
    if (weather == null) return const SizedBox.shrink();

    final isRainy = weather.isRainy as bool;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isRainy ? const Color(0xFFF0F6FF) : AppColors.cardWhite,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(
          color: isRainy ? const Color(0xFFBFD7FA) : AppColors.borderSubtle,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: isRainy
                      ? const Color(0xFFDDEBFF)
                      : const Color(0xFFFFF3E8),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  weather.icon as IconData,
                  size: 21,
                  color: isRainy ? const Color(0xFF1A73E8) : AppColors.sunBright,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${weather.label(isAr)} · ${weather.temperatureC.round()}°C',
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      isAr
                          ? 'مطر ${weather.rainProbability}% · غيوم ${weather.cloudCover}% · UV ${weather.uvIndex.round()}'
                          : 'Rain ${weather.rainProbability}% · Clouds ${weather.cloudCover}% · UV ${weather.uvIndex.round()}',
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            weather.comfortTip(isAr) as String,
            style: TextStyle(
              color: isRainy ? const Color(0xFF1A56B8) : AppColors.accentDim,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

class _BestDepartureStrip extends StatelessWidget {
  final AppController ctrl;
  final bool isAr;

  const _BestDepartureStrip({required this.ctrl, required this.isAr});

  @override
  Widget build(BuildContext context) {
    final seg = ctrl.routeResult.segments.first;
    final offsets = [-1, 0, 1, 2];

    return Container(
      padding: const EdgeInsets.all(14),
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
              const Icon(Icons.schedule_rounded,
                  size: 16, color: AppColors.accentDim),
              const SizedBox(width: 6),
              Text(
                isAr
                    ? 'مقارنة أفضل وقت للانطلاق (نسبة الظل)'
                    : 'Best Departure Time (Shade %)',
                style: const TextStyle(
                  color: AppColors.accentDim,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: offsets.map((h) {
              final dt = ctrl.departureDate.add(Duration(hours: h));
              final shifted = seg.copyWith(
                startTimeIso: DateTime.parse(seg.startTimeIso)
                    .add(Duration(hours: h))
                    .toIso8601String(),
                endTimeIso: DateTime.parse(seg.endTimeIso)
                    .add(Duration(hours: h))
                    .toIso8601String(),
              );
              final an = analyzeSegmentSunlight(
                shifted,
                ctrl.vehicle,
                sunroofOpen: ctrl.sunroofOpen,
                tinted: ctrl.tinted,
              );
              final pax = an.seats.where(
                  (s) => !s.isDriver && s.exposure != SeatExposure.unavailable);
              final shadeCount =
                  pax.where((s) => s.exposure == SeatExposure.shade).length;
              final pct =
                  pax.isEmpty ? 0 : ((shadeCount / pax.length) * 100).round();
              final active = h == 0;

              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: GestureDetector(
                    onTap: active ? null : () => ctrl.setDepartureDate(dt),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: active ? AppColors.btnDark : AppColors.bgCanvas,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        border: Border.all(
                          color: active
                              ? AppColors.btnDark
                              : AppColors.borderSubtle,
                        ),
                      ),
                      child: Column(
                        children: [
                          Text(
                            formatTimeDisplay(dt, ctrl.prefs.timeFormat, isAr),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: active
                                  ? Colors.white
                                  : AppColors.textPrimary,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '$pct%',
                            style: TextStyle(
                              color: active
                                  ? const Color(0xFFFFD8B5)
                                  : AppColors.shadeCool,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

class _GoldenRoundTripCard extends StatefulWidget {
  final AppController ctrl;
  final bool isAr;

  const _GoldenRoundTripCard({required this.ctrl, required this.isAr});

  @override
  State<_GoldenRoundTripCard> createState() => _GoldenRoundTripCardState();
}

class _GoldenRoundTripCardState extends State<_GoldenRoundTripCard> {
  bool _enabled = false;
  int _returnHours = 6;

  @override
  Widget build(BuildContext context) {
    final isAr = widget.isAr;
    final c = widget.ctrl;
    final seg = c.routeResult.segments.first;

    final goingSeats = c.analyses.isNotEmpty
        ? c.analyses.first.seats
            .where((s) => !s.isDriver && s.exposure == SeatExposure.shade)
            .toList()
        : const [];
    final goingBest = goingSeats.isNotEmpty
        ? goingSeats.first.id
        : (c.selectedSeatId ?? '—');

    final returnSeg = RouteSegment(
      id: '${seg.id}-ret',
      index: 0,
      startNameEn: seg.endNameEn,
      startNameAr: seg.endNameAr,
      endNameEn: seg.startNameEn,
      endNameAr: seg.startNameAr,
      startLat: seg.endLat,
      startLng: seg.endLng,
      endLat: seg.startLat,
      endLng: seg.startLng,
      midLat: seg.midLat,
      midLng: seg.midLng,
      headingDeg: (seg.headingDeg + 180) % 360,
      startTimeIso: DateTime.parse(seg.startTimeIso)
          .add(Duration(hours: _returnHours))
          .toIso8601String(),
      endTimeIso: DateTime.parse(seg.endTimeIso)
          .add(Duration(hours: _returnHours))
          .toIso8601String(),
      durationMinutes: seg.durationMinutes,
      distanceKm: seg.distanceKm,
      isApproximate: seg.isApproximate,
    );
    final retAnalysis = analyzeSegmentSunlight(
      returnSeg,
      c.vehicle,
      sunroofOpen: c.sunroofOpen,
      tinted: c.tinted,
    );
    final retShaded = retAnalysis.seats
        .where((s) => !s.isDriver && s.exposure == SeatExposure.shade)
        .toList();
    final returnBest =
        retShaded.isNotEmpty ? retShaded.first.id : (c.selectedSeatId ?? '—');

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.cardWhite,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(
          color: _enabled ? const Color(0xFFF5C493) : AppColors.borderSubtle,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.workspace_premium_outlined,
                  size: 18, color: AppColors.sunBright),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isAr
                      ? 'المقعد الذهبي (ذهاب وعودة)'
                      : 'Golden Seat (Round-Trip)',
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Switch(
                value: _enabled,
                onChanged: (v) => setState(() => _enabled = v),
                activeTrackColor: AppColors.accent,
                thumbColor: const WidgetStatePropertyAll(Colors.white),
              ),
            ],
          ),
          if (_enabled) ...[
            const SizedBox(height: 6),
            Row(
              children: [4, 6, 8].map((h) {
                final act = _returnHours == h;
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: GestureDetector(
                      onTap: () => setState(() => _returnHours = h),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        decoration: BoxDecoration(
                          color: act ? AppColors.btnDark : AppColors.bgCanvas,
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                          border: Border.all(
                            color:
                                act ? AppColors.btnDark : AppColors.borderSubtle,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          isAr ? 'العودة بعد $h س' : 'Return +${h}h',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: act ? Colors.white : AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF8F0),
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          isAr ? 'مقعد الذهاب' : 'Going Seat',
                          style: const TextStyle(
                              fontSize: 11, color: AppColors.textSecondary),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          goingBest,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                            color: AppColors.sunBright,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                      width: 1, height: 32, color: const Color(0xFFEBD9C5)),
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          isAr ? 'مقعد العودة' : 'Return Seat',
                          style: const TextStyle(
                              fontSize: 11, color: AppColors.textSecondary),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          returnBest,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                            color: AppColors.shadeCool,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PlaceRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  const _PlaceRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: AppColors.bgElevated,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppColors.borderStrong),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: AppColors.sunDirect),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                        color: AppColors.textMuted, fontSize: 10.5),
                  ),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right,
                size: 18, color: AppColors.textMuted),
          ],
        ),
      ),
    );
  }
}

class _StepperChip extends StatelessWidget {
  final String value;
  final VoidCallback onMinus;
  final VoidCallback onPlus;
  final VoidCallback? onCenterTap;

  const _StepperChip({
    required this.value,
    required this.onMinus,
    required this.onPlus,
    this.onCenterTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.bgElevated,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.borderStrong),
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: onMinus,
            child: Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: AppColors.cardWhite,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.borderSubtle),
              ),
              alignment: Alignment.center,
              child: const Text('-',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            ),
          ),
          Expanded(
            child: GestureDetector(
              onTap: onCenterTap,
              child: Text(
                value,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          GestureDetector(
            onTap: onPlus,
            child: Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: AppColors.cardWhite,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.borderSubtle),
              ),
              alignment: Alignment.center,
              child: const Text('+',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatRingCard extends StatelessWidget {
  final int percent;
  final Color color;
  final Color track;
  final String label;
  final String countText;

  const _StatRingCard({
    required this.percent,
    required this.color,
    required this.track,
    required this.label,
    required this.countText,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
      decoration: BoxDecoration(
        color: AppColors.cardWhite,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        children: [
          SizedBox(
            width: 52,
            height: 52,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CustomPaint(
                  size: const Size(52, 52),
                  painter: _RingPainter(
                      percent: percent, color: color, track: track),
                ),
                Text(
                  '$percent%',
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            countText,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style:
                const TextStyle(color: AppColors.textSecondary, fontSize: 10),
          ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final int percent;
  final Color color;
  final Color track;

  _RingPainter(
      {required this.percent, required this.color, required this.track});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const radius = 20.0;
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = track
        ..strokeWidth = 5
        ..style = PaintingStyle.stroke,
    );
    final sweep = (percent.clamp(0, 100) / 100.0) * 2 * math.pi;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      sweep,
      false,
      Paint()
        ..color = color
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) =>
      oldDelegate.percent != percent || oldDelegate.color != color;
}
