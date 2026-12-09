import 'dart:async';
import 'package:flutter/material.dart';
import '../models/app_models.dart';
import '../solar/sun_calculator.dart';
import '../state/app_controller.dart';
import '../theme/tokens.dart';

List<List<int?>> _buildCalendarGrid(int year, int month) {
  final daysInMonth = DateTime(year, month + 1, 0).day;
  final firstWeekday = DateTime(year, month, 1).weekday; // Mon=1..Sun=7
  // Egypt week starts Saturday (Sat=0, Sun=1, Mon=2, ..., Fri=6)
  final satOffset = firstWeekday == DateTime.saturday
      ? 0
      : (firstWeekday == DateTime.sunday ? 1 : firstWeekday + 1);

  final cells = <int?>[
    ...List.filled(satOffset, null),
    for (int d = 1; d <= daysInMonth; d++) d
  ];
  while (cells.length % 7 != 0) {
    cells.add(null);
  }
  final rows = <List<int?>>[];
  for (int i = 0; i < cells.length; i += 7) {
    rows.add(cells.sublist(i, i + 7));
  }
  return rows;
}

String _formatHourAxis(int hour, TimeFormat tf, bool isAr) {
  if (tf == TimeFormat.h24) return hour.toString().padLeft(2, '0');
  if (hour == 0 || hour == 24) return isAr ? '12ص' : '12a';
  if (hour == 12) return isAr ? '12م' : '12p';
  if (hour < 12) return '$hour${isAr ? "ص" : "a"}';
  return '${hour - 12}${isAr ? "م" : "p"}';
}

class TimelineScreen extends StatefulWidget {
  final AppController ctrl;

  const TimelineScreen({super.key, required this.ctrl});

  @override
  State<TimelineScreen> createState() => _TimelineScreenState();
}

class _TimelineScreenState extends State<TimelineScreen>
    with SingleTickerProviderStateMixin {
  String _viewMode = 'timeline'; // 'timeline' | 'calendar'
  DateTime _now = DateTime.now();
  bool _followLive = false;
  late int _scrubMinute;
  Timer? _clockTimer;
  final ValueNotifier<DateTime> _clockNow = ValueNotifier(DateTime.now());
  String? _solarCacheKey;
  DaySolarSummary? _solarCache;
  late AnimationController _pulseCtrl;

  @override
  void initState() {
    super.initState();
    final dep = widget.ctrl.departureDate;
    _scrubMinute = dep.hour * 60 + dep.minute;

    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);

    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final cur = DateTime.now();
      _clockNow.value = cur;
      if (cur.year != _now.year ||
          cur.month != _now.month ||
          cur.day != _now.day ||
          cur.hour != _now.hour ||
          cur.minute != _now.minute) {
        setState(() {
          _now = cur;
          if (_followLive) _scrubMinute = cur.hour * 60 + cur.minute;
        });
      }
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _clockNow.dispose();
    _pulseCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.ctrl;
    final isAr = c.isRTL;
    final s = c.s;
    final analyses = c.analyses;
    final activeDate = c.departureDate;
    final depMinute = activeDate.hour * 60 + activeDate.minute;

    final activeSeg = analyses.isNotEmpty
        ? analyses[c.selectedSegIdx.clamp(0, analyses.length - 1)]
        : null;
    final refLat = activeSeg?.segment.midLat ?? 30.0444;
    final refLng = activeSeg?.segment.midLng ?? 31.2357;
    final refHeading = activeSeg?.segment.headingDeg ?? 325;

    final cacheKey =
        '${activeDate.year}-${activeDate.month}-${activeDate.day}:$refLat:$refLng:$refHeading';
    if (_solarCacheKey != cacheKey || _solarCache == null) {
      _solarCacheKey = cacheKey;
      _solarCache = buildDaySolarCurve(activeDate, refLat, refLng, refHeading);
    }
    final solarDay = _solarCache!;
    final liveMinute = _now.hour * 60 + _now.minute;
    final livePoint =
        evaluateSolarAtMinute(_now, liveMinute, refLat, refLng, refHeading);
    final scrubPoint = evaluateSolarAtMinute(
        activeDate, _scrubMinute, refLat, refLng, refHeading);

    final tripStartMin = analyses.isNotEmpty
        ? (() {
            final dt = DateTime.parse(analyses.first.segment.startTimeIso);
            return dt.hour * 60 + dt.minute;
          })()
        : depMinute;
    final tripEndMin = analyses.isNotEmpty
        ? (() {
            final dt = DateTime.parse(analyses.last.segment.endTimeIso);
            return dt.hour * 60 + dt.minute;
          })()
        : (tripStartMin + 90).clamp(0, 1439);

    final isViewingToday = activeDate.year == _now.year &&
        activeDate.month == _now.month &&
        activeDate.day == _now.day;

    String fmtMinLabel(int min) {
      final d = DateTime(activeDate.year, activeDate.month, activeDate.day,
          min ~/ 60, min % 60);
      return formatTimeDisplay(d, c.prefs.timeFormat, isAr);
    }

    String fmtDist(double km) => c.prefs.distanceUnit == DistanceUnit.mi
        ? '${(km * 0.621371).toStringAsFixed(1)} mi'
        : '${km.toStringAsFixed(1)} ${isAr ? "كم" : "km"}';

    final scrubImpact = scrubPoint.altitudeDeg <= 0
        ? (isAr
            ? 'الشمس غائبة — كل المقاعد مظللة بالكامل'
            : 'Nighttime — all seats completely shaded')
        : scrubPoint.sunSide == SunSide.right
            ? (isAr
                ? 'الشمس على اليمين · مقاعد اليسار (A) مظللة'
                : 'Sun on right · Left seats (A) shaded')
            : scrubPoint.sunSide == SunSide.left
                ? (isAr
                    ? 'الشمس على اليسار · مقاعد اليمين (C) مظللة'
                    : 'Sun on left · Right seats (C) shaded')
                : scrubPoint.sunSide == SunSide.ahead
                    ? (isAr
                        ? 'الشمس من الأمام · السقف يظلل معظم الركاب'
                        : 'Sun ahead · Roof shades most seats')
                    : (isAr
                        ? 'الشمس من الخلف · الصف الأخير يتعرض جزئياً'
                        : 'Sun behind · Rear bench gets partial light');

    final calRows = _buildCalendarGrid(activeDate.year, activeDate.month);
    const weekHeadersAr = ['س', 'ح', 'ن', 'ث', 'ر', 'خ', 'ج'];
    const weekHeadersEn = ['Sa', 'Su', 'Mo', 'Tu', 'We', 'Th', 'Fr'];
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
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December'
    ];
    final monthTitle = isAr
        ? '${monthsAr[activeDate.month - 1]} ${activeDate.year}'
        : '${monthsEn[activeDate.month - 1]} ${activeDate.year}';

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top Head + Live Ticking Clock
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _viewMode == 'calendar'
                          ? (isAr ? 'التقويم وتاريخ الرحلة' : 'Trip Calendar')
                          : s.timelineTitle,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      _viewMode == 'calendar'
                          ? (isAr
                              ? 'الأسبوع يبدأ من السبت · اختر اليوم'
                              : 'Week starts Saturday · Pick trip date')
                          : (isAr
                              ? 'تحليل فلكي حي لمسار الشمس ساعة بساعة'
                              : 'Live astronomical solar arc hour by hour'),
                      style: const TextStyle(
                          color: AppColors.textSecondary, fontSize: 12),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFF141414),
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ScaleTransition(
                      scale: Tween<double>(begin: 0.85, end: 1.25)
                          .animate(_pulseCtrl),
                      child: Container(
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(
                          color: Color(0xFF2EE59D),
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    ValueListenableBuilder<DateTime>(
                        valueListenable: _clockNow,
                        builder: (_, now, __) => Text(
                              '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            )),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Switcher
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF0E2),
              borderRadius: BorderRadius.circular(AppRadius.pill),
              border: Border.all(color: AppColors.borderStrong),
            ),
            child: Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _viewMode = 'timeline'),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: _viewMode == 'timeline'
                            ? Colors.white
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        border: _viewMode == 'timeline'
                            ? Border.all(color: AppColors.borderSubtle)
                            : null,
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        isAr
                            ? 'منحنى الشمس الحي والساعات'
                            : 'Live Sun Curve & Hours',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: _viewMode == 'timeline'
                              ? FontWeight.w800
                              : FontWeight.w600,
                          color: _viewMode == 'timeline'
                              ? AppColors.textPrimary
                              : AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _viewMode = 'calendar'),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: _viewMode == 'calendar'
                            ? Colors.white
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        border: _viewMode == 'calendar'
                            ? Border.all(color: AppColors.borderSubtle)
                            : null,
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        isAr ? 'التقويم (اختيار التاريخ)' : 'Calendar Picker',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: _viewMode == 'calendar'
                              ? FontWeight.w800
                              : FontWeight.w600,
                          color: _viewMode == 'calendar'
                              ? AppColors.textPrimary
                              : AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          if (_viewMode == 'calendar')
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.cardWhite,
                borderRadius: BorderRadius.circular(AppRadius.lg),
                border: Border.all(color: AppColors.borderSubtle),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        monthTitle,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Row(
                        children: [
                          GestureDetector(
                            onTap: () {
                              final t = DateTime.now();
                              c.setDepartureDate(DateTime(t.year, t.month,
                                  t.day, activeDate.hour, activeDate.minute));
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFEAD6),
                                borderRadius:
                                    BorderRadius.circular(AppRadius.pill),
                              ),
                              child: Text(
                                isAr ? 'اليوم' : 'Today',
                                style: const TextStyle(
                                  color: AppColors.sunBright,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          GestureDetector(
                            onTap: () =>
                                c.setDepartureDate(_shiftMonth(activeDate, -1)),
                            child: Container(
                              width: 32,
                              height: 32,
                              decoration: const BoxDecoration(
                                  color: AppColors.bgCanvas,
                                  shape: BoxShape.circle),
                              child: const Icon(Icons.chevron_left,
                                  size: 18, color: AppColors.textPrimary),
                            ),
                          ),
                          const SizedBox(width: 6),
                          GestureDetector(
                            onTap: () =>
                                c.setDepartureDate(_shiftMonth(activeDate, 1)),
                            child: Container(
                              width: 32,
                              height: 32,
                              decoration: const BoxDecoration(
                                  color: AppColors.bgCanvas,
                                  shape: BoxShape.circle),
                              child: const Icon(Icons.chevron_right,
                                  size: 18, color: AppColors.textPrimary),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: (isAr ? weekHeadersAr : weekHeadersEn)
                        .map((w) => SizedBox(
                              width: 40,
                              child: Text(
                                w,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: AppColors.textMuted,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ))
                        .toList(),
                  ),
                  const SizedBox(height: 8),
                  ...calRows.map((row) => Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: row.map((day) {
                            if (day == null) {
                              return const SizedBox(width: 40, height: 40);
                            }
                            final isSel = day == activeDate.day;
                            final isRealToday = day == _now.day &&
                                activeDate.month == _now.month &&
                                activeDate.year == _now.year;
                            return GestureDetector(
                              onTap: () => c.setDepartureDate(
                                DateTime(activeDate.year, activeDate.month, day,
                                    activeDate.hour, activeDate.minute),
                              ),
                              child: Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: isSel
                                      ? const Color(0xFF141414)
                                      : Colors.transparent,
                                  shape: BoxShape.circle,
                                  border: (isRealToday && !isSel)
                                      ? Border.all(
                                          color: AppColors.shadeBorder,
                                          width: 1.5)
                                      : null,
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      '$day',
                                      style: TextStyle(
                                        color: isSel
                                            ? Colors.white
                                            : AppColors.textPrimary,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    if (isSel || isRealToday)
                                      Container(
                                        width: 4,
                                        height: 4,
                                        decoration: BoxDecoration(
                                          color: isSel
                                              ? AppColors.sunDirect
                                              : AppColors.shadeBorder,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      )),
                ],
              ),
            )
          else ...[
            // LIVE 24H SOLAR CURVE CARD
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
                      Row(
                        children: [
                          Text(
                            isAr
                                ? 'حركة الشمس على مدار اليوم'
                                : '24h Live Solar Curve',
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE8F7EE),
                              borderRadius:
                                  BorderRadius.circular(AppRadius.pill),
                            ),
                            child: Text(
                              isAr ? 'مباشر' : 'LIVE',
                              style: const TextStyle(
                                color: AppColors.ok,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      GestureDetector(
                        onTap: () {
                          final cur = DateTime.now();
                          setState(() {
                            _followLive = true;
                            _scrubMinute = cur.hour * 60 + cur.minute;
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: _followLive
                                ? AppColors.accent
                                : const Color(0xFFFFEAD6),
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.sensors,
                                size: 13,
                                color: _followLive
                                    ? Colors.white
                                    : AppColors.sunBright,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                isAr ? 'الآن' : 'Now',
                                style: TextStyle(
                                  color: _followLive
                                      ? Colors.white
                                      : AppColors.sunBright,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // Sunrise / Noon / Sunset Strip
                  Container(
                    padding:
                        const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                    decoration: BoxDecoration(
                      color: AppColors.bgElevated,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(color: AppColors.borderSubtle),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _AstroCell(
                            label: isAr ? 'الشروق' : 'Sunrise',
                            value: formatTimeDisplay(
                                solarDay.sunrise, c.prefs.timeFormat, isAr),
                          ),
                        ),
                        Container(
                            width: 1,
                            height: 24,
                            color: AppColors.borderSubtle),
                        Expanded(
                          child: _AstroCell(
                            label: isAr ? 'الذروة' : 'Solar Noon',
                            value:
                                '${formatTimeDisplay(solarDay.solarNoon, c.prefs.timeFormat, isAr)} (${solarDay.maxAltitudeDeg}°)',
                          ),
                        ),
                        Container(
                            width: 1,
                            height: 24,
                            color: AppColors.borderSubtle),
                        Expanded(
                          child: _AstroCell(
                            label: isAr ? 'الغروب' : 'Sunset',
                            value: formatTimeDisplay(
                                solarDay.sunset, c.prefs.timeFormat, isAr),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Interactive SVG-equivalent CustomPainter Solar Curve (always LTR time axis 0..24)
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: LayoutBuilder(
                      builder: (_, constraints) {
                        final chartW = constraints.maxWidth;
                        const chartH = 168.0;
                        const padX = 12.0;
                        final plotW = chartW - padX * 2;
                        void scrubAt(double dx) {
                          final ratio = ((dx - padX) / plotW).clamp(0.0, 1.0);
                          final min = ((ratio * 1439) / 5).round() * 5;
                          setState(() {
                            _followLive = false;
                            _scrubMinute = min.clamp(0, 1435);
                          });
                        }

                        return GestureDetector(
                          onTapDown: (d) => scrubAt(d.localPosition.dx),
                          onHorizontalDragStart: (d) =>
                              scrubAt(d.localPosition.dx),
                          onHorizontalDragUpdate: (d) =>
                              scrubAt(d.localPosition.dx),
                          child: SizedBox(
                            width: chartW,
                            height: chartH,
                            child: RepaintBoundary(
                                child: CustomPaint(
                              painter: _SolarCurvePainter(
                                solarDay: solarDay,
                                scrubPoint: scrubPoint,
                                livePoint: livePoint,
                                showLiveOrb: isViewingToday,
                                tripStartMin: tripStartMin,
                                tripEndMin: tripEndMin,
                                timeFormat: c.prefs.timeFormat,
                                isAr: isAr,
                              ),
                            )),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Step & Quick Hour Chips
                  Row(
                    children: [
                      GestureDetector(
                        onTap: () => setState(() {
                          _followLive = false;
                          _scrubMinute = (_scrubMinute - 30).clamp(0, 1435);
                        }),
                        child: _StepPill(label: '-30${isAr ? "د" : "m"}'),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children:
                                [390, 540, 720, 900, 1020, 1200].map((min) {
                              final active = (_scrubMinute - min).abs() <= 15 &&
                                  !_followLive;
                              return Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 3),
                                child: GestureDetector(
                                  onTap: () => setState(() {
                                    _followLive = false;
                                    _scrubMinute = min;
                                  }),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 5),
                                    decoration: BoxDecoration(
                                      color: active
                                          ? const Color(0xFF141414)
                                          : Colors.white,
                                      borderRadius:
                                          BorderRadius.circular(AppRadius.pill),
                                      border: Border.all(
                                        color: active
                                            ? const Color(0xFF141414)
                                            : AppColors.borderSubtle,
                                      ),
                                    ),
                                    child: Text(
                                      fmtMinLabel(min),
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: active
                                            ? Colors.white
                                            : AppColors.textSecondary,
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      GestureDetector(
                        onTap: () => setState(() {
                          _followLive = false;
                          _scrubMinute = (_scrubMinute + 30).clamp(0, 1435);
                        }),
                        child: _StepPill(label: '+30${isAr ? "د" : "m"}'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // Live Readout Box
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.bgElevated,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(color: AppColors.borderStrong),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '${fmtMinLabel(scrubPoint.minuteOfDay)}${_followLive ? (isAr ? " · الآن" : " · Live") : ""}',
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: scrubPoint.altitudeDeg > 0
                                    ? AppColors.sunBg
                                    : AppColors.shadeSeat,
                                borderRadius:
                                    BorderRadius.circular(AppRadius.pill),
                              ),
                              child: Text(
                                isAr
                                    ? scrubPoint.intensityLabelAr
                                    : scrubPoint.intensityLabelEn,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: scrubPoint.altitudeDeg > 0
                                      ? AppColors.sunBright
                                      : const Color(0xFF2C4E85),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              isAr
                                  ? 'الارتفاع: ${scrubPoint.altitudeDeg}°'
                                  : 'Altitude: ${scrubPoint.altitudeDeg}°',
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              isAr
                                  ? 'الاتجاه: ${scrubPoint.azimuthDeg}° (${getCompassLabel(scrubPoint.azimuthDeg, true)})'
                                  : 'Azimuth: ${scrubPoint.azimuthDeg}° (${getCompassLabel(scrubPoint.azimuthDeg, false)})',
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          scrubImpact,
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if ((_scrubMinute - depMinute).abs() >= 5) ...[
                          const SizedBox(height: 8),
                          GestureDetector(
                            onTap: () {
                              final updated = DateTime(
                                activeDate.year,
                                activeDate.month,
                                activeDate.day,
                                _scrubMinute ~/ 60,
                                _scrubMinute % 60,
                              );
                              setState(() => _followLive = false);
                              c.setDepartureDate(updated);
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 9),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFEAD6),
                                borderRadius:
                                    BorderRadius.circular(AppRadius.pill),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                isAr
                                    ? 'اعتماد ${fmtMinLabel(_scrubMinute)} كوقت انطلاق الرحلة'
                                    : 'Set ${fmtMinLabel(_scrubMinute)} as Trip Departure',
                                style: const TextStyle(
                                  color: AppColors.sunBright,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Per-side Exposure Horizontal Bars
                  ...['left', 'right', 'behind'].map((sideKey) {
                    final lbl = sideKey == 'left'
                        ? (isAr ? 'يسار' : 'Left')
                        : (sideKey == 'right'
                            ? (isAr ? 'يمين' : 'Right')
                            : (isAr ? 'خلف' : 'Rear'));
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 5),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 36,
                            child: Text(
                              lbl,
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Expanded(
                            child: SizedBox(
                              height: 8,
                              child: Row(
                                children: analyses.map((a) {
                                  final sideMatch = (sideKey == 'left' &&
                                          a.sunSide == SunSide.left) ||
                                      (sideKey == 'right' &&
                                          a.sunSide == SunSide.right) ||
                                      (sideKey == 'behind' &&
                                          a.sunSide == SunSide.behind);
                                  final barColor = a.isAfterSunset
                                      ? AppColors.shadeBorder
                                      : sideMatch
                                          ? AppColors.sunDirect
                                          : (a.relativeAngleDeg.abs() > 105 &&
                                                  sideKey == 'behind'
                                              ? AppColors.sunPartial
                                              : AppColors.shadeBorder);
                                  return Expanded(
                                    child: Container(
                                      margin: const EdgeInsets.symmetric(
                                          horizontal: 1),
                                      decoration: BoxDecoration(
                                        color: barColor,
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],

          // Route Segment Cards
          ...List.generate(analyses.length, (idx) {
            final a = analyses[idx];
            final isSel = idx == c.selectedSegIdx;
            final prev = idx > 0 ? analyses[idx - 1] : null;
            final shifted =
                prev != null && prev.sunSide != a.sunSide && !a.isAfterSunset;
            final startStr = formatTimeDisplay(
                DateTime.parse(a.segment.startTimeIso),
                c.prefs.timeFormat,
                isAr);
            final endStr = formatTimeDisplay(
                DateTime.parse(a.segment.endTimeIso), c.prefs.timeFormat, isAr);
            final startName =
                isAr ? a.segment.startNameAr : a.segment.startNameEn;
            final endName = isAr ? a.segment.endNameAr : a.segment.endNameEn;

            final sideChip = a.isAfterSunset
                ? s.noDirectSun
                : a.sunSide == SunSide.right
                    ? (isAr ? 'اليسار ظل' : 'Left Shade')
                    : a.sunSide == SunSide.left
                        ? (isAr ? 'اليمين ظل' : 'Right Shade')
                        : s.mostlyShaded;

            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: GestureDetector(
                onTap: () => c.selectSegment(idx),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.cardWhite,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(
                      color: isSel
                          ? const Color(0xFF141414)
                          : AppColors.borderSubtle,
                      width: isSel ? 2 : 1,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        '${s.segmentLabel} ${idx + 1} · $startStr – $endStr',
                        maxLines: 2,
                        softWrap: true,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 9, vertical: 3),
                          constraints: const BoxConstraints(maxWidth: 240),
                          decoration: BoxDecoration(
                            color: AppColors.shadeSeat,
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                          child: Text(
                            sideChip,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFF2C4E85),
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        isAr
                            ? '$startName ← $endName'
                            : '$startName → $endName',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (shifted) ...[
                        const SizedBox(height: 4),
                        Text(
                          s.shiftWarning,
                          style: const TextStyle(
                            color: Color(0xFFC25900),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              fmtDist(a.segment.distanceKm),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  color: AppColors.textSecondary, fontSize: 11),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 2,
                            child: Text(
                              '${s.vehicleHeading} ${a.segment.headingDeg}° · ${s.sunAzimuth} ${a.solarAzimuthDeg}°',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.end,
                              style: const TextStyle(
                                  color: AppColors.textSecondary, fontSize: 11),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),

          const SizedBox(height: 2),
          SizedBox(
            height: 54,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.btnDark,
                foregroundColor: Colors.white,
                shape: const StadiumBorder(),
                elevation: 0,
              ),
              onPressed: () => c.setTab(MainTab.seats),
              child: Text(
                isAr
                    ? 'مقاعد المرحلة ${c.selectedSegIdx + 1}'
                    : 'View Seats · Leg ${c.selectedSegIdx + 1}',
                style:
                    const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

DateTime _shiftMonth(DateTime date, int delta) {
  final first = DateTime(date.year, date.month + delta, 1);
  final lastDay = DateTime(first.year, first.month + 1, 0).day;
  final day = date.day < lastDay ? date.day : lastDay;
  return DateTime(
      first.year, first.month, day, date.hour, date.minute, date.second);
}

class _AstroCell extends StatelessWidget {
  final String label;
  final String value;
  const _AstroCell({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppColors.textMuted,
            fontSize: 10,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 11,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _StepPill extends StatelessWidget {
  final String label;
  const _StepPill({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.bgCanvas,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: AppColors.borderStrong),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: AppColors.textPrimary,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _SolarCurvePainter extends CustomPainter {
  final DaySolarSummary solarDay;
  final DaySolarPoint scrubPoint;
  final DaySolarPoint livePoint;
  final bool showLiveOrb;
  final int tripStartMin;
  final int tripEndMin;
  final TimeFormat timeFormat;
  final bool isAr;

  _SolarCurvePainter({
    required this.solarDay,
    required this.scrubPoint,
    required this.livePoint,
    required this.showLiveOrb,
    required this.tripStartMin,
    required this.tripEndMin,
    required this.timeFormat,
    required this.isAr,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const padX = 12.0;
    const topY = 18.0;
    const bottomY = 136.0;
    const horizonY = 104.0;
    final plotW = size.width - padX * 2;
    final maxAltScale = solarDay.maxAltitudeDeg + 8 > 65
        ? (solarDay.maxAltitudeDeg + 8).toDouble()
        : 65.0;

    double minToX(int min) => padX + (min.clamp(0, 1440) / 1440.0) * plotW;
    double altToY(double alt) {
      if (alt >= 0) return horizonY - (alt / maxAltScale) * (horizonY - topY);
      final neg = alt.abs().clamp(0.0, 45.0);
      return horizonY + (neg / 45.0) * (bottomY - horizonY);
    }

    // Night baseline shading
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(padX, horizonY, plotW, bottomY - horizonY),
        const Radius.circular(6),
      ),
      Paint()..color = const Color(0xFFF3EFEA),
    );

    // Trip time band
    final tx1 = minToX(tripStartMin);
    final tx2 = (minToX(tripEndMin) > tx1 + 6) ? minToX(tripEndMin) : tx1 + 6;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(tx1, topY, tx2 - tx1, bottomY - topY),
        const Radius.circular(4),
      ),
      Paint()..color = AppColors.accent.withValues(alpha: 0.11),
    );

    // 3h grid lines + labels
    final gridPaint = Paint()
      ..color = const Color(0xFFEFE4DA)
      ..strokeWidth = 1;
    for (int hr = 0; hr <= 24; hr += 3) {
      final gx = minToX(hr * 60);
      for (double y = topY; y < bottomY; y += 6) {
        canvas.drawLine(
            Offset(gx, y), Offset(gx, (y + 3).clamp(topY, bottomY)), gridPaint);
      }
      if (hr < 24) {
        final tp = TextPainter(
          text: TextSpan(
            text: _formatHourAxis(hr, timeFormat, isAr),
            style: const TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFF8B8077),
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(gx - tp.width / 2, size.height - 15));
      }
    }

    // Horizon line
    canvas.drawLine(
      const Offset(padX, horizonY),
      Offset(padX + plotW, horizonY),
      Paint()
        ..color = const Color(0xFFDFD2C5)
        ..strokeWidth = 1.5,
    );

    // Daylight gradient fill + curve path
    final pts = solarDay.points;
    if (pts.isNotEmpty) {
      final coords = pts
          .map((p) => Offset(minToX(p.minuteOfDay), altToY(p.altitudeDeg)))
          .toList();
      final linePath = Path()..moveTo(coords[0].dx, coords[0].dy);
      for (int i = 1; i < coords.length; i++) {
        final prev = coords[i - 1];
        final curr = coords[i];
        linePath.quadraticBezierTo(
            prev.dx, prev.dy, (prev.dx + curr.dx) / 2, (prev.dy + curr.dy) / 2);
      }
      linePath.lineTo(coords.last.dx, coords.last.dy);

      final sunriseMin = solarDay.sunrise.hour * 60 + solarDay.sunrise.minute;
      final sunsetMin = solarDay.sunset.hour * 60 + solarDay.sunset.minute;
      final dayPts = pts
          .where(
              (p) => p.minuteOfDay >= sunriseMin && p.minuteOfDay <= sunsetMin)
          .map((p) => Offset(
              minToX(p.minuteOfDay), altToY(p.altitudeDeg).clamp(0, horizonY)))
          .toList();

      if (dayPts.isNotEmpty) {
        final areaPath = Path()..moveTo(minToX(sunriseMin), horizonY);
        for (final pt in dayPts) {
          areaPath.lineTo(pt.dx, pt.dy);
        }
        areaPath
          ..lineTo(minToX(sunsetMin), horizonY)
          ..close();

        canvas.drawPath(
          areaPath,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                AppColors.sunDirect.withValues(alpha: 0.36),
                AppColors.sunDirect.withValues(alpha: 0.02),
              ],
            ).createShader(Rect.fromLTWH(padX, topY, plotW, horizonY - topY)),
        );
      }

      canvas.drawPath(
        linePath,
        Paint()
          ..color = AppColors.sunDirect
          ..strokeWidth = 3
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round,
      );
    }

    // Live sun orb
    if (showLiveOrb) {
      final lx = minToX(livePoint.minuteOfDay);
      final ly = altToY(livePoint.altitudeDeg);
      final lColor = livePoint.altitudeDeg > 0
          ? AppColors.sunDirect
          : AppColors.shadeBorder;
      canvas.drawCircle(
          Offset(lx, ly), 11, Paint()..color = lColor.withValues(alpha: 0.22));
      canvas.drawCircle(Offset(lx, ly), 5.5, Paint()..color = lColor);
      canvas.drawCircle(
        Offset(lx, ly),
        5.5,
        Paint()
          ..color = Colors.white
          ..strokeWidth = 1.8
          ..style = PaintingStyle.stroke,
      );
    }

    // Scrub cursor
    final sx = minToX(scrubPoint.minuteOfDay);
    final sy = altToY(scrubPoint.altitudeDeg);
    final dashPaint = Paint()
      ..color = const Color(0xFF141414)
      ..strokeWidth = 1.5;
    for (double y = topY; y < bottomY; y += 5) {
      canvas.drawLine(
          Offset(sx, y), Offset(sx, (y + 3).clamp(topY, bottomY)), dashPaint);
    }
    canvas.drawCircle(
      Offset(sx, sy),
      7.5,
      Paint()
        ..color = scrubPoint.altitudeDeg > 0
            ? AppColors.sunDirect
            : AppColors.shadeBorder,
    );
    canvas.drawCircle(
      Offset(sx, sy),
      7.5,
      Paint()
        ..color = const Color(0xFF141414)
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(covariant _SolarCurvePainter old) =>
      !identical(solarDay, old.solarDay) ||
      scrubPoint.minuteOfDay != old.scrubPoint.minuteOfDay ||
      scrubPoint.altitudeDeg != old.scrubPoint.altitudeDeg ||
      scrubPoint.sunSide != old.scrubPoint.sunSide ||
      livePoint.minuteOfDay != old.livePoint.minuteOfDay ||
      livePoint.altitudeDeg != old.livePoint.altitudeDeg ||
      showLiveOrb != old.showLiveOrb ||
      tripStartMin != old.tripStartMin ||
      tripEndMin != old.tripEndMin ||
      timeFormat != old.timeFormat ||
      isAr != old.isAr;
}
