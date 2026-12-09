import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'firebase/firebase_options.dart';
import 'models/app_models.dart';
import 'screens/notifications_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/plan_trip_screen.dart';
import 'screens/search_saved_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/timeline_screen.dart';
import 'screens/vehicle_seats_screen.dart';
import 'screens/auth_modal.dart';
import 'services/notifications_service.dart';
import 'services/remote_config_service.dart';
import 'state/app_controller.dart';
import 'theme/tokens.dart';
import 'widgets/bottom_nav.dart';
import 'widgets/seat_details_modal.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: Color(0xFFFFF9F4),
      systemNavigationBarIconBrightness: Brightness.dark,
      systemNavigationBarContrastEnforced: false,
    ),
  );
  runApp(const _StartupGate());
}

class _StartupGate extends StatefulWidget {
  const _StartupGate();

  @override
  State<_StartupGate> createState() => _StartupGateState();
}

class _StartupGateState extends State<_StartupGate> {
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    unawaited(_initializeServices());
  }

  Future<void> _initializeServices() async {
    try {
      await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform);
    } catch (error) {
      debugPrint('Firebase initialization failed: $error');
    }

    try {
      await NotificationsService.init();
    } catch (error) {
      debugPrint('Notification initialization failed: $error');
    }

    // Remote Config has an 8-second timeout; the branded Flutter splash stays
    // visible while it loads instead of leaving Android's launch screen up.
    await RemoteConfigService.init();
    if (!mounted) return;
    setState(() => _ready = true);

    unawaited(NotificationsService.initFcm().catchError((Object error) {
      debugPrint('FCM initialization failed: $error');
    }));
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return const MaterialApp(
        debugShowCheckedModeBanner: false,
        home: _DillSplashScreen(),
      );
    }
    return ChangeNotifierProvider(
      create: (_) => AppController(),
      child: const DillApp(),
    );
  }
}

class DillApp extends StatelessWidget {
  const DillApp({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<AppController>();

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'ضِل',
      locale: Locale(ctrl.isRTL ? 'ar' : 'en'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: AppColors.bgCanvas,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.accent,
          surface: AppColors.cardWhite,
        ),
      ),
      home: Directionality(
        textDirection: ctrl.textDirection,
        child: _RootView(ctrl: ctrl),
      ),
    );
  }
}

class _RootView extends StatefulWidget {
  final AppController ctrl;
  const _RootView({required this.ctrl});

  @override
  State<_RootView> createState() => _RootViewState();
}

class _RootViewState extends State<_RootView> {
  String? _shownModalSeatKey;
  bool _announcementDismissed = false;
  bool _refreshingRc = false;
  bool _splashDone = false;
  Timer? _splashTimer;
  static const _launcherChannel = MethodChannel('com.dill.app/launcher');

  @override
  void initState() {
    super.initState();
    // Keep animated in-app splash visible for 700ms so scale/fade finishes smoothly before home fade.
    _splashTimer = Timer(const Duration(milliseconds: 700), () {
      if (mounted) setState(() => _splashDone = true);
    });
  }

  @override
  void dispose() {
    _splashTimer?.cancel();
    super.dispose();
  }

  Future<void> _openExternalUrl(String url) async {
    try {
      await _launcherChannel.invokeMethod('openUrl', {'url': url});
    } catch (_) {}
  }

  Future<void> _refreshRemoteConfig() async {
    if (_refreshingRc) return;
    setState(() => _refreshingRc = true);
    await RemoteConfigService.refresh();
    if (mounted) setState(() => _refreshingRc = false);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.ctrl;

    if (!c.hydrated || !c.authInitialized || !_splashDone) {
      return const _DillSplashScreen();
    }

    // Wrap root screens in AnimatedSwitcher for a seamless fade transition from splash to home.
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      child: _buildActiveContent(context, c),
    );
  }

  Widget _buildActiveContent(BuildContext context, AppController c) {
    if (RemoteConfigService.maintenanceMode) {
      return _RemoteGateScreen(
        icon: Icons.build_circle_outlined,
        iconBg: const Color(0xFFFFEAD6),
        iconColor: AppColors.sunBright,
        title: c.isRTL
            ? RemoteConfigService.maintenanceTitleAr
            : RemoteConfigService.maintenanceTitleEn,
        message: c.isRTL
            ? RemoteConfigService.maintenanceMessageAr
            : RemoteConfigService.maintenanceMessageEn,
        primaryLabel: _refreshingRc
            ? (c.isRTL ? 'جاري التحقق...' : 'Checking...')
            : (c.isRTL ? 'تحديث الحالة' : 'Check Again'),
        onPrimary: _refreshingRc ? null : _refreshRemoteConfig,
      );
    }

    if (RemoteConfigService.needsForceUpdate) {
      return _RemoteGateScreen(
        icon: Icons.system_update_outlined,
        iconBg: const Color(0xFFE8F4FF),
        iconColor: const Color(0xFF1A73E8),
        title: c.isRTL
            ? 'يتوفر تحديث مهم (${RemoteConfigService.latestVersion})'
            : 'Update Required (${RemoteConfigService.latestVersion})',
        message: c.isRTL
            ? RemoteConfigService.updateNotesAr
            : RemoteConfigService.updateNotesEn,
        primaryLabel: c.isRTL ? 'تحديث الآن' : 'Update Now',
        onPrimary: () => _openExternalUrl(RemoteConfigService.updateUrl),
        secondaryLabel: c.isRTL ? 'تحقق مجدداً' : 'Check Again',
        onSecondary: _refreshingRc ? null : _refreshRemoteConfig,
      );
    }

    if (c.user == null) {
      return AuthModal(ctrl: c);
    }

    if (!c.prefs.hasSeenOnboarding) {
      return OnboardingScreen(
        isRTL: c.isRTL,
        strings: c.s,
        onComplete: c.completeOnboarding,
      );
    }

    // Trigger seat bottom sheet cleanly whenever inspectedSeat is set
    final inspected = c.inspectedSeat;
    if (inspected != null &&
        _shownModalSeatKey != '${inspected.id}-${c.selectedSegIdx}') {
      _shownModalSeatKey = '${inspected.id}-${c.selectedSegIdx}';
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || c.inspectedSeat == null) return;
        final seat = inspected;
        SeatDetailsModal.show(
          context,
          seat: seat,
          allAnalyses: c.analyses,
          strings: c.s,
          isRTL: c.isRTL,
          onClose: () {
            _shownModalSeatKey = null;
            c.closeSeatDetails();
          },
          onChooseSeat: () {
            _shownModalSeatKey = null;
            c.selectSeat(seat);
          },
        ).then((_) {
          _shownModalSeatKey = null;
          if (c.inspectedSeat != null) {
            c.closeSeatDetails();
          }
        });
      });
    }

    Widget body;
    switch (c.activeTab) {
      case MainTab.plan:
        body = PlanTripScreen(
          ctrl: c,
          onOpenNotifications: () => NotificationsScreen.open(context, c),
        );
        break;
      case MainTab.seats:
        body = VehicleSeatsScreen(ctrl: c);
        break;
      case MainTab.timeline:
        body = TimelineScreen(ctrl: c);
        break;
      case MainTab.saved:
        body = SearchSavedScreen(ctrl: c);
        break;
      case MainTab.settings:
        body = SettingsScreen(
          ctrl: c,
          onOpenNotifications: () => NotificationsScreen.open(context, c),
        );
        break;
    }

    return Scaffold(
      backgroundColor: AppColors.bgCanvas,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            if (RemoteConfigService.showAnnouncement && !_announcementDismissed)
              Container(
                margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF5E8),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: const Color(0xFFF5C493)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.campaign_outlined,
                        size: 20, color: AppColors.sunBright),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            c.isRTL
                                ? RemoteConfigService.announcementTitleAr
                                : RemoteConfigService.announcementTitleEn,
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            c.isRTL
                                ? RemoteConfigService.announcementBodyAr
                                : RemoteConfigService.announcementBodyEn,
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    GestureDetector(
                      onTap: () =>
                          setState(() => _announcementDismissed = true),
                      child: const Icon(Icons.close,
                          size: 18, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
            Expanded(child: body),
            BottomNav(
              activeTab: c.activeTab,
              strings: c.s,
              isRTL: c.isRTL,
              onSelectTab: c.setTab,
            ),
          ],
        ),
      ),
    );
  }
}

// Figma "00 / Splash" layout rendered over the cream gradient while keeping one continuous
// 400ms easeOut fade across the _StartupGate -> _RootView transition.
class _DillSplashScreen extends StatelessWidget {
  const _DillSplashScreen();

  static DateTime? _fadeStartedAt;
  static const Duration _fadeDuration = Duration(milliseconds: 400);

  static ({double begin, Duration duration}) _fadeWindow() {
    final now = DateTime.now();
    final started = _fadeStartedAt;
    if (started == null) {
      _fadeStartedAt = now;
      return (begin: 0.0, duration: _fadeDuration);
    }
    final elapsedMs = now.difference(started).inMilliseconds;
    if (elapsedMs <= 0) {
      return (begin: 0.0, duration: _fadeDuration);
    }
    if (elapsedMs >= _fadeDuration.inMilliseconds) {
      return (begin: 1.0, duration: Duration.zero);
    }
    final progress = elapsedMs / _fadeDuration.inMilliseconds;
    return (
      begin: Curves.easeOut.transform(progress),
      duration: Duration(milliseconds: _fadeDuration.inMilliseconds - elapsedMs),
    );
  }

  @override
  Widget build(BuildContext context) {
    final fade = _fadeWindow();
    final maxTaglineWidth = MediaQuery.sizeOf(context).width * 0.8;

    return Scaffold(
      backgroundColor: const Color(0xFFFFF3E8),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFFFFF3E8),
              Color(0xFFFFF9F4),
            ],
          ),
        ),
        child: Center(
          // Shift the centered lockup slightly upward for optical balance matching Figma "00 / Splash".
          child: Transform.translate(
            offset: const Offset(0, -24),
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: fade.begin, end: 1.0),
              duration: fade.duration,
              curve: Curves.easeOut,
              builder: (context, opacity, child) {
                return Opacity(opacity: opacity, child: child);
              },
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 94.5,
                    height: 94.5,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF6EE),
                      borderRadius: BorderRadius.circular(23.25),
                      border: Border.all(
                        color: const Color(0xFFF1E4D8),
                        width: 1.5,
                      ),
                    ),
                    // assets/splash/logo.png renders the jar at 50% canvas height (395:512 aspect),
                    // so a 96x96 box displays the jar at ~37x48 inside transparent padding.
                    child: OverflowBox(
                      maxWidth: 96,
                      maxHeight: 96,
                      child: Image.asset(
                        'assets/splash/logo.png',
                        width: 96,
                        height: 96,
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.medium,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: maxTaglineWidth),
                    child: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Directionality(
                        textDirection: TextDirection.rtl,
                        child: Text(
                          'اعرف مكان الشمس قبل ما تركب',
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          style: TextStyle(
                            color: Color(0xFF6B625B),
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RemoteGateScreen extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String message;
  final String primaryLabel;
  final VoidCallback? onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  const _RemoteGateScreen({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.message,
    required this.primaryLabel,
    required this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgCanvas,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppColors.cardWhite,
                borderRadius: BorderRadius.circular(AppRadius.xl),
                border: Border.all(color: AppColors.borderSubtle),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      color: iconBg,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, size: 34, color: iconColor),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13.5,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: onPrimary,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.btnDark,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                      ),
                      child: Text(
                        primaryLabel,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  if (secondaryLabel != null) ...[
                    const SizedBox(height: 10),
                    TextButton(
                      onPressed: onSecondary,
                      child: Text(
                        secondaryLabel!,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
