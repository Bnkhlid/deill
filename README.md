# ضِل (Dill) — Flutter Edition

Full 1:1 Flutter conversion of the **Dill (`ضِل`)** Vehicle Sunlight & Seat Selection app located in `d:\sim\dill_flutter` (separate from `d:\sim\anas-monier-app`).

## Included Features
- **Onboarding & First-Run Auth** (`lib/screens/onboarding_screen.dart`): Splash, 3 Figma vector slides (`assets/svg/slide1.svg`–`slide3.svg`), GPS/manual Egyptian microbus stand primer, and Create Account / Sign In / Continue as Guest (without vehicle picker clutter).
- **Plan Trip** (`lib/screens/plan_trip_screen.dart`): Hero sun guidance card, GPS stand detection (`geolocator` + `geocoding`), OSRM road-turn routing (`lib/routing/route_service.dart`), date/time steppers, vehicle layout selector, saved trips, and stat ring charts.
- **Interactive Vehicle Seat Map** (`lib/widgets/vehicle_seat_map.dart`, `lib/screens/vehicle_seats_screen.dart`, `lib/widgets/seat_details_modal.dart`): Authentic 14-passenger LHD microbus (`DRV`, `1B`, `1C`, rows `2–4`, rear bench `5A–5C`), 5-seat car (sunroof & tint toggles), and 16-seat coach with directional sunlight beams and turn-by-turn scrubber.
- **Live 24h Solar Curve & Calendar** (`lib/screens/timeline_screen.dart`, `lib/solar/sun_calculator.dart`): Pure Dart Meeus/SunCalc astronomical engine with real-time ticking clock, sunrise/solar-noon/sunset readout, touch-draggable 24h solar altitude curve, hour steppers, and Saturday-first month calendar.
- **Notifications Center** (`lib/screens/notifications_screen.dart`, `lib/services/notifications_service.dart`): Pre-departure & turn sun-shift rules, lead-time pills (`10/20/30 min`), scheduled OS notifications, instant test notification, and activity inbox.
- **Search, Saved Trips & Settings** (`lib/screens/search_saved_screen.dart`, `lib/screens/settings_screen.dart`): Offline Egyptian stands + OpenStreetMap Nominatim search, cloud trip sync (`cloud_firestore`), Firebase Auth (`firebase_auth` configured for project `sunseat-9f5a9`).

## Getting Started (with Flutter SDK installed)
```bash
cd d:\sim\dill_flutter
flutter create . --platforms=android,ios
flutter pub get
flutter test
flutter run
```

> Note: Run `flutter create . --platforms=android,ios` once if you need generated `android/` and `ios/` platform runner folders, then place your `google-services.json` (`android/app/`) and enable Authentication (Email/Password) + Firestore in Firebase Console (`sunseat-9f5a9`).
