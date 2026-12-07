import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import '../models/app_models.dart';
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
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
        setState(() {
          _gpsStatus = s.gpsDenied;
          _gpsLoading = false;
        });
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.medium),
      ).timeout(const Duration(seconds: 6));
      String label = '${pos.latitude.toStringAsFixed(3)}, ${pos.longitude.toStringAsFixed(3)}';
      try {
        final placemarks = await placemarkFromCoordinates(pos.latitude, pos.longitude);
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

  void _handleSave() {
    widget.ctrl.saveCurrentTrip();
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

    final direct = currentAnalysis?.directCount ?? 6;
    final partial = currentAnalysis?.partialCount ?? 3;
    final shade = currentAnalysis?.shadeCount ?? 5;
    final total = math.max(1, direct + partial + shade);
    final directPct = ((direct / total) * 100).round();
    final partialPct = ((partial / total) * 100).round();
    final shadePct = math.max(0, 100 - directPct - partialPct);

    final bestSideLabel = currentAnalysis == null
        ? (isAr ? 'أفضل جهة: اليسار' : 'Best: Left Side')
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
                      isAr ? 'صباح الخير، خطّط لمقعدك' : 'Plan Your Shaded Seat',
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
                onTap: () => c.setLanguage(isAr ? LanguageMode.en : LanguageMode.ar),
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
                      child: const Icon(Icons.notifications_none, size: 19, color: AppColors.textPrimary),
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
          const SizedBox(height: 14),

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
                      border: Border.all(color: Colors.white.withValues(alpha: 0.16), width: 16),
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
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(AppRadius.pill),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.directions_bus_outlined, size: 13, color: Colors.white),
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
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.24),
                              borderRadius: BorderRadius.circular(AppRadius.pill),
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
                                ? 'الانطلاق ${formatTimeDisplay(c.departureDate, c.prefs.timeFormat, isAr)} · تقدير تقريبي'
                                : 'Departs ${formatTimeDisplay(c.departureDate, c.prefs.timeFormat, isAr)} · Approx.',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.88),
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          GestureDetector(
                            onTap: () => c.setTab(MainTab.seats),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(AppRadius.pill),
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
                                  child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.sunDirect),
                                )
                              else
                                const Icon(Icons.my_location, size: 14, color: AppColors.sunDirect),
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
                              const Icon(Icons.swap_vert, size: 15, color: AppColors.sunDirect),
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
                  label: isAr ? 'نقطة الانطلاق (موقف أو موقعك)' : 'From (Stand or GPS)',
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
                        onMinus: () => c.setDepartureDate(c.departureDate.subtract(const Duration(days: 1))),
                        onPlus: () => c.setDepartureDate(c.departureDate.add(const Duration(days: 1))),
                        onCenterTap: () => c.setTab(MainTab.timeline),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _StepperChip(
                        value: formatTimeDisplay(c.departureDate, c.prefs.timeFormat, isAr),
                        onMinus: () => c.setDepartureDate(c.departureDate.subtract(const Duration(minutes: 30))),
                        onPlus: () => c.setDepartureDate(c.departureDate.add(const Duration(minutes: 30))),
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
                              color: act ? AppColors.cardWhite : Colors.transparent,
                              borderRadius: BorderRadius.circular(AppRadius.pill),
                              border: act ? Border.all(color: AppColors.borderSubtle) : null,
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              s.vehicleLabel(v),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: act ? FontWeight.w800 : FontWeight.w600,
                                color: act ? AppColors.textPrimary : AppColors.textSecondary,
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
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                          )
                        : Text(
                            s.checkSunlight,
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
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
                              style: const TextStyle(color: AppColors.textSecondary, fontSize: 11.5),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFEAD6),
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                        child: Text(
                          bestSideLabel,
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
                  countText: isAr ? '$partial من $total' : '$partial / $total',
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
                    style: const TextStyle(color: AppColors.textMuted, fontSize: 10.5),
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
            const Icon(Icons.chevron_right, size: 18, color: AppColors.textMuted),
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
              child: const Text('-', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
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
              child: const Text('+', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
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
                  painter: _RingPainter(percent: percent, color: color, track: track),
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
            style: const TextStyle(color: AppColors.textSecondary, fontSize: 10),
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

  _RingPainter({required this.percent, required this.color, required this.track});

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
