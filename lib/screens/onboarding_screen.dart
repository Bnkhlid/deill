import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import '../i18n/translations.dart';
import '../models/app_models.dart';
import '../routing/places_catalog.dart';
import '../services/analytics_service.dart';
import '../services/notifications_service.dart';
import '../theme/tokens.dart';
import '../widgets/auth_form_content.dart';
import '../widgets/dill_logo_mark.dart';

enum _OnboardingStep { splash, slide1, slide2, slide3, primer, auth }

class OnboardingScreen extends StatefulWidget {
  final bool isRTL;
  final AppStrings strings;
  final void Function({
    Place? startPlace,
    required bool notificationsEnabled,
    required bool skippedIntro,
  }) onComplete;

  const OnboardingScreen({
    super.key,
    required this.isRTL,
    required this.strings,
    required this.onComplete,
  });

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  _OnboardingStep _step = _OnboardingStep.splash;
  Timer? _splashTimer;
  bool _skippedIntro = false;

  bool _permissionDenied = false;
  bool _locLoading = false;
  Place? _pickedStart;
  bool _compassOptIn = true;
  bool _alertsOptIn = true;

  @override
  void initState() {
    super.initState();
    _splashTimer = Timer(const Duration(milliseconds: 1350), () {
      if (mounted && _step == _OnboardingStep.splash) {
        setState(() => _step = _OnboardingStep.slide1);
      }
    });
  }

  @override
  void dispose() {
    _splashTimer?.cancel();
    super.dispose();
  }

  void _handleSkipIntro() {
    _skippedIntro = true;
    AnalyticsService.trackEvent('onboarding_skipped',
        params: {'fromStep': _step.name});
    setState(() => _step = _OnboardingStep.primer);
  }

  Future<void> _handleAllowLocation() async {
    setState(() => _locLoading = true);
    try {
      LocationPermission perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        AnalyticsService.trackEvent('location_permission_denied');
        if (mounted) {
          setState(() {
            _permissionDenied = true;
            _locLoading = false;
          });
        }
        return;
      }

      AnalyticsService.trackEvent('location_permission_granted');
      try {
        final pos = await Geolocator.getCurrentPosition(
          locationSettings:
              const LocationSettings(accuracy: LocationAccuracy.medium),
        ).timeout(const Duration(seconds: 6));
        String label = widget.isRTL ? 'موقعي الحالي' : 'Current Location';
        try {
          final placemarks =
              await placemarkFromCoordinates(pos.latitude, pos.longitude);
          if (placemarks.isNotEmpty) {
            final pm = placemarks.first;
            final area = pm.locality ??
                pm.subAdministrativeArea ??
                pm.administrativeArea;
            if (area != null && area.isNotEmpty) label = area;
          }
        } catch (_) {}
        _pickedStart = Place(
          id: 'gps-current',
          nameEn: label,
          nameAr: label,
          lat: pos.latitude,
          lng: pos.longitude,
        );
      } catch (_) {}

      if (_alertsOptIn) {
        await NotificationsService.requestPermission();
      }
      if (mounted) setState(() => _step = _OnboardingStep.auth);
    } finally {
      if (mounted) setState(() => _locLoading = false);
    }
  }

  void _finish() {
    widget.onComplete(
      startPlace: _pickedStart,
      notificationsEnabled: _alertsOptIn,
      skippedIntro: _skippedIntro,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAr = widget.isRTL;
    final s = widget.strings;

    // 0. SPLASH
    if (_step == _OnboardingStep.splash) {
      return Scaffold(
        backgroundColor: AppColors.bgCanvas,
        body: SafeArea(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => _step = _OnboardingStep.slide1),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 96,
                    height: 96,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      border:
                          Border.all(color: AppColors.borderSubtle, width: 1.5),
                      boxShadow: [
                        BoxShadow(
                          color:
                              const Color(0xFF784614).withValues(alpha: 0.08),
                          blurRadius: 20,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    alignment: Alignment.center,
                    child: const DillLogoMark(size: 56),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    s.appName,
                    style: const TextStyle(
                      fontSize: 38,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    s.tagline,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _Dot(color: Color(0xFFF47B20)),
                      SizedBox(width: 6),
                      _Dot(color: Color(0xFFF7B787)),
                      SizedBox(width: 6),
                      _Dot(color: Color(0xFFEADFD5)),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    // 1 - 3. INTRO SLIDES (Exact Figma SVGs)
    if (_step == _OnboardingStep.slide1 ||
        _step == _OnboardingStep.slide2 ||
        _step == _OnboardingStep.slide3) {
      final activeNum = _step == _OnboardingStep.slide1
          ? 1
          : (_step == _OnboardingStep.slide2 ? 2 : 3);
      final assetPath = activeNum == 1
          ? 'assets/svg/slide1.svg'
          : (activeNum == 2
              ? 'assets/svg/slide2.svg'
              : 'assets/svg/slide3.svg');
      final title = activeNum == 1
          ? s.slide1Title
          : (activeNum == 2 ? s.slide2Title : s.slide3Title);
      final body = activeNum == 1
          ? s.slide1Body
          : (activeNum == 2 ? s.slide2Body : s.slide3Body);

      final mq = MediaQuery.of(context);
      final cardW = (mq.size.width - 40)
          .clamp(240.0, mq.size.height * 0.45 * (350.0 / 357.0))
          .clamp(240.0, 370.0);
      final cardH = cardW * (357.0 / 350.0);

      // In RTL, Slide 1 puts active orange pill on the right (index 0 visually in RTL Row)
      final pills = [1, 2, 3].map((idx) {
        final isAct = idx == activeNum;
        final isDone = idx < activeNum;
        return Container(
          width: isAct ? 28 : 14,
          height: 6,
          margin: const EdgeInsets.symmetric(horizontal: 3),
          decoration: BoxDecoration(
            color: isAct
                ? const Color(0xFFF47B20)
                : (isDone ? const Color(0xFF141414) : const Color(0xFFE5DDD5)),
            borderRadius: BorderRadius.circular(999),
          ),
        );
      }).toList();

      return Scaffold(
        backgroundColor: AppColors.bgCanvas,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Top bar: Progress pills + Skip
                    SizedBox(
                      height: 44,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(children: pills),
                          TextButton(
                            onPressed: _handleSkipIntro,
                            child: Text(
                              s.skip,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    // Exact Figma Card Illustration
                    Center(
                      child: Container(
                        width: cardW,
                        height: cardH,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(28),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF784614)
                                  .withValues(alpha: 0.06),
                              blurRadius: 18,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: isAr
                            ? SvgPicture.asset(assetPath, fit: BoxFit.contain)
                            : _EnglishSlideFallback(stepNum: activeNum),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      body,
                      style: const TextStyle(
                        fontSize: 14.5,
                        color: AppColors.textSecondary,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.btnDark,
                      foregroundColor: Colors.white,
                      shape: const StadiumBorder(),
                      elevation: 0,
                    ),
                    onPressed: () {
                      setState(() {
                        if (_step == _OnboardingStep.slide1) {
                          _step = _OnboardingStep.slide2;
                        } else if (_step == _OnboardingStep.slide2) {
                          _step = _OnboardingStep.slide3;
                        } else {
                          _step = _OnboardingStep.primer;
                        }
                      });
                    },
                    child: Text(
                      s.next,
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // 4. LOCATION PERMISSION PRIMER (Only location + optional switches, NO vehicle picker!)
    if (_step == _OnboardingStep.primer) {
      return Scaffold(
        backgroundColor: AppColors.bgCanvas,
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  decoration: BoxDecoration(
                    color: AppColors.cardWhite,
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    border: Border.all(color: AppColors.borderSubtle),
                  ),
                  child: Column(
                    children: [
                      Container(
                        width: 102,
                        height: 102,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _permissionDenied
                              ? const Color(0xFFF1ECE6)
                              : const Color(0xFFFFF3E8),
                          border: Border.all(
                            color: _permissionDenied
                                ? const Color(0xFFC8BEB5)
                                : const Color(0xFFF7C9A3),
                            width: 1.5,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Container(
                          width: 60,
                          height: 60,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _permissionDenied
                                ? AppColors.textSecondary
                                : AppColors.accent,
                          ),
                          child: Icon(
                            _permissionDenied
                                ? Icons.my_location
                                : Icons.location_on,
                            color: Colors.white,
                            size: 28,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _permissionDenied
                            ? (isAr
                                ? 'إدخال يدوي متاح دائماً'
                                : 'Manual stand selection active')
                            : (isAr
                                ? 'تحديد الموقف الأقرب لك'
                                : 'Find nearest microbus stand'),
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  isAr ? 'نحتاج موقعك' : 'We need your location',
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  isAr
                      ? 'عشان نعرف مكانك واتجاه الشمس. بنستخدمه وقت التخطيط بس.'
                      : 'To find your spot and estimate sunlight. Used only while planning.',
                  style: const TextStyle(
                    fontSize: 14.5,
                    color: AppColors.textSecondary,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 14),
                if (_permissionDenied) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.cardWhite,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border:
                          Border.all(color: AppColors.sunDirect, width: 1.5),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isAr
                              ? 'تم رفض إذن الموقع — اختر موقف الانطلاق يدوياً:'
                              : 'Permission denied — choose your starting stand:',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: AppColors.accentDim,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: offlinePlaces.take(4).map((p) {
                            final act = _pickedStart?.id == p.id;
                            return GestureDetector(
                              onTap: () => setState(() => _pickedStart = p),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 11, vertical: 6),
                                decoration: BoxDecoration(
                                  color: act
                                      ? const Color(0xFFFFEAD6)
                                      : AppColors.bgElevated,
                                  borderRadius:
                                      BorderRadius.circular(AppRadius.pill),
                                  border: Border.all(
                                    color: act
                                        ? AppColors.sunDirect
                                        : AppColors.borderStrong,
                                  ),
                                ),
                                child: Text(
                                  p.label(isAr),
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight:
                                        act ? FontWeight.w800 : FontWeight.w600,
                                    color: act
                                        ? AppColors.sunBright
                                        : AppColors.textPrimary,
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                _OptSwitchCard(
                  title: isAr
                      ? 'البوصلة والحركة (اختياري)'
                      : 'Compass & motion (optional)',
                  subtitle: isAr
                      ? 'لضبط اتجاه المركبة أثناء السير'
                      : 'Helps verify vehicle heading on turns',
                  value: _compassOptIn,
                  onChanged: (v) => setState(() => _compassOptIn = v),
                ),
                const SizedBox(height: 10),
                _OptSwitchCard(
                  title: isAr
                      ? 'تنبيهات تغيّر الشمس (اختياري)'
                      : 'Sun shift alerts (optional)',
                  subtitle: isAr
                      ? 'إشعار قبل المنعطفات عند تغيّر اتجاه الشمس'
                      : 'Remind before route turns when sun flips sides',
                  value: _alertsOptIn,
                  onChanged: (v) => setState(() => _alertsOptIn = v),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  height: 56,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.btnDark,
                      foregroundColor: Colors.white,
                      shape: const StadiumBorder(),
                      elevation: 0,
                    ),
                    onPressed: _locLoading
                        ? null
                        : (_permissionDenied
                            ? () => setState(() => _step = _OnboardingStep.auth)
                            : _handleAllowLocation),
                    child: _locLoading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                                color: Colors.white, strokeWidth: 2),
                          )
                        : Text(
                            _permissionDenied
                                ? (isAr
                                    ? 'متابعة بالموقف المحدد'
                                    : 'Continue with selected stand')
                                : (isAr ? 'السماح بالموقع' : 'Allow Location'),
                            style: const TextStyle(
                                fontSize: 15, fontWeight: FontWeight.w800),
                          ),
                  ),
                ),
                if (!_permissionDenied)
                  TextButton(
                    onPressed: () => setState(() => _permissionDenied = true),
                    child: Text(
                      isAr ? 'إدخال المكان يدوياً' : 'Enter location manually',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: AppColors.accentDim,
                      ),
                    ),
                  ),
                const SizedBox(height: 4),
                Text(
                  isAr
                      ? 'الخصوصية: لا يتم تتبع موقعك في الخلفية أو مشاركته بدون إذنك.'
                      : 'Privacy: Location is never tracked in the background or shared.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                      height: 1.5),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // 5. ACCOUNT REGISTRATION / SIGN IN AT BEGINNING (with Guest Continue)
    return Scaffold(
      backgroundColor: AppColors.bgCanvas,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          child: Column(
            children: [
              SizedBox(
                height: 44,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    GestureDetector(
                      onTap: () =>
                          setState(() => _step = _OnboardingStep.primer),
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: AppColors.cardWhite,
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.borderSubtle),
                        ),
                        child: const Icon(Icons.arrow_back,
                            size: 19, color: AppColors.textPrimary),
                      ),
                    ),
                    const DillLockup(size: 24),
                    TextButton(
                      onPressed: _finish,
                      child: Text(
                        s.skip,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              AuthFormContent(
                isRTL: isAr,
                strings: s,
                initialMode: AuthMode.signup,
                onSuccess: _finish,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  final Color color;
  const _Dot({required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

class _OptSwitchCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _OptSwitchCard({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.cardWhite,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(
                      fontSize: 11, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeTrackColor: AppColors.accent,
            thumbColor: const WidgetStatePropertyAll(Colors.white),
          ),
        ],
      ),
    );
  }
}

class _EnglishSlideFallback extends StatelessWidget {
  final int stepNum;
  const _EnglishSlideFallback({required this.stepNum});

  @override
  Widget build(BuildContext context) {
    final icons = [
      Icons.wb_sunny_outlined,
      Icons.route_outlined,
      Icons.event_seat_outlined
    ];
    final labels = [
      'Direct Sun · Partial · Shaded',
      'Cairo → Tanta Turn → Alexandria',
      '3A · Shaded until Tanta',
    ];
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const DillLockup(size: 30),
          const SizedBox(height: 24),
          Container(
            width: 110,
            height: 110,
            decoration: BoxDecoration(
              color: const Color(0xFFFFF3E8),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppColors.accent),
            ),
            child: Icon(icons[stepNum - 1], size: 52, color: AppColors.accent),
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
            decoration: BoxDecoration(
              color: AppColors.btnDark,
              borderRadius: BorderRadius.circular(AppRadius.pill),
            ),
            child: Text(
              labels[stepNum - 1],
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}
