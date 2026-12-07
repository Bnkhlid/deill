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
import 'services/notifications_service.dart';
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
    ),
  );
  try {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  } catch (_) {
    // App works fully offline even before native google-services files are added
  }
  await NotificationsService.init();

  runApp(
    ChangeNotifierProvider(
      create: (_) => AppController(),
      child: const DillApp(),
    ),
  );
}

class DillApp extends StatelessWidget {
  const DillApp({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<AppController>();

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'ضِل · Dill',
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

  @override
  Widget build(BuildContext context) {
    final c = widget.ctrl;

    if (!c.hydrated) {
      return const Scaffold(backgroundColor: AppColors.bgCanvas);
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
    if (inspected != null && _shownModalSeatKey != '${inspected.id}-${c.selectedSegIdx}') {
      _shownModalSeatKey = '${inspected.id}-${c.selectedSegIdx}';
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || c.inspectedSeat == null) return;
        SeatDetailsModal.show(
          context,
          seat: c.inspectedSeat!,
          allAnalyses: c.analyses,
          strings: c.s,
          isRTL: c.isRTL,
          onClose: () {
            _shownModalSeatKey = null;
            c.closeSeatDetails();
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
