import '../models/app_models.dart';

class AppStrings {
  final bool isAr;
  const AppStrings(this.isAr);

  String get appName => 'ضِل';
  String get tagline => isAr
      ? 'اعرف مكان الشمس قبل ما تركب'
      : 'Know where the sun hits before you board.';

  // Tabs
  String get tabPlan => isAr ? 'الرحلة' : 'Plan';
  String get tabSeats => isAr ? 'المقاعد' : 'Seats';
  String get tabTimeline => isAr ? 'الجدول' : 'Timeline';
  String get tabSaved => isAr ? 'المحفوظة' : 'Saved';
  String get tabSettings => isAr ? 'الإعدادات' : 'Settings';

  // Onboarding
  String get skip => isAr ? 'تخطي' : 'Skip';
  String get next => isAr ? 'التالي' : 'Next';
  String get slide1Title =>
      isAr ? 'اعرف الشمس قبل ما تركب' : 'Know the sun before you board';
  String get slide1Body => isAr
      ? 'نحسب اتجاه الشمس لكل مقعد في رحلتك.'
      : 'We estimate sunlight for every seat along your route.';
  String get slide2Title =>
      isAr ? 'بتتغير مع الطريق' : 'Sunlight shifts on turns';
  String get slide2Body => isAr
      ? 'الشمس بتنتقل من جهة للتانية بعد كل منعطف.'
      : 'Turns change which windows face the sun.';
  String get slide3Title => isAr ? 'اختار أحسن مقعد' : 'Pick the coolest seat';
  String get slide3Body => isAr
      ? 'اعرف المقعد المظلل قبل ما تركب.'
      : 'Spot your shaded seat before boarding.';

  // Vehicles
  String vehicleLabel(VehicleType v) {
    switch (v) {
      case VehicleType.microbus:
        return isAr ? 'ميكروباص (١٤)' : 'Microbus (14)';
      case VehicleType.coach:
        return isAr ? 'حافلة (١٦)' : 'Coach (16)';
      case VehicleType.car:
        return isAr ? 'سيارة (٥)' : 'Car (5)';
    }
  }

  // Seats & Sun
  String get seatsTitle => isAr ? 'الشمس على المقاعد' : 'Sunlight on Your Seat';
  String get directSun => isAr ? 'شمس مباشرة' : 'Direct sun';
  String get partialSun => isAr ? 'شمس جزئية' : 'Partial sun';
  String get shade => isAr ? 'مظلّل' : 'Shaded';
  String get unavailable => isAr ? 'السائق' : 'Driver';
  String get noDirectSun => isAr
      ? 'لا توجد شمس مباشرة مؤثرة (الشمس تحت الأفق)'
      : 'No meaningful direct sunlight (sun below horizon)';
  String get sunAhead =>
      isAr ? 'الشمس في الأمام غالباً' : 'Sun is mostly ahead';
  String get sunBehind =>
      isAr ? 'الشمس في الخلف غالباً' : 'Sun is mostly behind';
  String get mostlyShaded => isAr ? 'مظلّل غالباً' : 'Mostly shaded';
  String get approxTitle =>
      isAr ? 'تقدير تقريبي لأشعة الشمس' : 'Approximate sunlight estimate';
  String get approxBody => isAr
      ? 'بيانات المنعطفات الدقيقة غير متاحة (يُستخدم الاتجاه العام). يعتمد الظل الفعلي أيضاً على تظليل الزجاج والستائر والمباني.'
      : 'Road turns were unavailable (straight-line heading used). Actual shade also depends on glass tint, curtains, and buildings.';
  String get shiftBanner => isAr
      ? 'يتغير جانب تعرّض الشمس بعد أحد المنعطفات في هذا المسار.'
      : 'Sun exposure changes after a turn on this route.';
  String get seatDetailsTitle => isAr ? 'تفاصيل المقعد' : 'Seat Details';
  String get driverSeatNote => isAr
      ? 'مقعد السائق (غير متاح للركاب)'
      : 'Driver position (not selectable)';
  String get jumpSeatTag => isAr ? 'كرسي قلّاب' : 'Folding jump seat';
  String get rearBenchTag => isAr ? 'الكنبة الخلفية' : 'Rear bench';
  String get windowTag => isAr ? 'مقعد نافذة' : 'Window seat';
  String get aisleTag => isAr ? 'مقعد داخلي / ممر' : 'Inner / aisle seat';
  String get exposureAcrossTrip =>
      isAr ? 'التعرّض عبر مراحل الرحلة' : 'Exposure across segments';
  String get close => isAr ? 'إغلاق' : 'Close';
  String get chooseThisSeat => isAr ? 'اختار الكرسي ده' : 'Choose this seat';
  String get emptySeatsTitle =>
      isAr ? 'مفيش تحليل للمقاعد لسه' : 'No seat analysis yet';
  String get emptySeatsBody => isAr
      ? 'افحص أشعة الشمس لرحلتك عشان نعرض المقاعد المتاحة.'
      : 'Check sunlight for your trip to see available seats.';
  String get analysisNotReady => isAr
      ? 'نتيجة المقاعد هتظهر بعد فحص أشعة الشمس.'
      : 'Seat results will appear after checking sunlight.';
  String get tripAnalysisPending => isAr
      ? 'لا توجد نتيجة محفوظة لهذه الرحلة بعد.'
      : 'No saved result for this trip yet.';
  String tripSunlightSummary(TripSunlightSummary x) => isAr
      ? 'نتيجة هذه الرحلة: ${x.directPercent}% شمس · ${x.partialPercent}% جزئي · ${x.shadePercent}% ظل${x.isApproximate ? ' · تقديري' : ''}'
      : 'This trip: ${x.directPercent}% direct · ${x.partialPercent}% partial · ${x.shadePercent}% shade${x.isApproximate ? ' · approximate' : ''}';

  // Plan Trip
  String get planTitle => isAr ? 'خطط رحلتك' : 'Plan Your Trip';
  String get gpsDenied => isAr
      ? 'تم رفض إذن الموقع. اختر مدينة الانطلاق يدوياً من القائمة.'
      : 'Location permission denied. Choose a starting city below or enter manually.';
  String get gpsWeak => isAr
      ? 'إشارة GPS ضعيفة. يتم استخدام التحديد اليدوي.'
      : 'Weak GPS signal. Using manual city selection.';
  String get checkSunlight => isAr ? 'افحص أشعة الشمس' : 'Check Sunlight';
  String get saveTrip => isAr ? 'حفظ الرحلة' : 'Save Trip';
  String get tripSaved =>
      isAr ? 'تم حفظ الرحلة على الجهاز' : 'Trip saved locally';

  // Timeline
  String get timelineTitle =>
      isAr ? 'الجدول الزمني للشمس' : 'Trip Sunlight Timeline';
  String get segmentLabel => isAr ? 'مرحلة' : 'Segment';
  String get shiftWarning => isAr
      ? 'تتحول الشمس للجانب الآخر عند هذا المنعطف'
      : 'Sun shifts sides at this turn';
  String get routeFallbackNote => isAr
      ? 'يتم استخدام خط مستقيم تقريبي لتعذّر جلب تفاصيل الطريق من الشبكة.'
      : 'Using straight-line path because detailed road routing could not be reached.';
  String get sunAzimuth => isAr ? 'سمت الشمس' : 'Sun azimuth';
  String get vehicleHeading => isAr ? 'اتجاه المركبة' : 'Vehicle heading';

  // Saved
  String get savedTitle =>
      isAr ? 'البحث والرحلات المحفوظة' : 'Search & Saved Trips';
  String get assignTo => isAr ? 'تعيين كـ:' : 'Set as:';
  String get setStart => isAr ? 'نقطة الانطلاق' : 'Start';
  String get setDest => isAr ? 'الوجهة' : 'Destination';
  String get searchPlaceholder => isAr
      ? 'ابحث عن مدينة أو محطة (مثل: طنطا، القاهرة)...'
      : 'Search city or station (e.g. Tanta, Cairo)...';
  String get searchResults => isAr ? 'الأماكن' : 'Places';
  String get searching =>
      isAr ? 'جاري البحث عن الأماكن...' : 'Searching places...';
  String get noResults =>
      isAr ? 'لم يتم العثور على نتائج مطابقة' : 'No matching places found';
  String get noResultsHint => isAr
      ? 'جرّب كتابة اسم آخر أو اختر من المدن المحفوظة بالأسفل.'
      : 'Try a different spelling or choose one of the regional hubs below.';
  String get savedTrips => isAr ? 'الرحلات المحفوظة' : 'Saved Trips';
  String get noSavedTrips => isAr
      ? 'لا توجد رحلات محفوظة بعد. خطط رحلة واضغط حفظ.'
      : 'No saved trips yet. Plan a trip and tap Save.';
  String get cloudSynced => isAr ? 'متزامنة سحابياً' : 'Synced to cloud';
  String get localOnly => isAr ? 'محفوظة على الجهاز' : 'Saved on device';

  // Settings & Auth
  String get settingsTitle => isAr ? 'الإعدادات والحساب' : 'Settings & Account';
  String get languageLabel => isAr ? 'اللغة' : 'Language';
  String get unitsLabel => isAr ? 'وحدات المسافة' : 'Distance Units';
  String get timeFormatLabel => isAr ? 'تنسيق الوقت' : 'Time Format';
  String get signOutBtn => isAr ? 'تسجيل الخروج' : 'Sign Out';
  String get syncNow => isAr ? 'مزامنة الرحلات المحفوظة' : 'Sync Saved Trips';
  String get howItWorksTitle =>
      isAr ? 'كيف يقدّر التطبيق أشعة الشمس' : 'How Sunlight Is Estimated';
  String get howItWorksBody => isAr
      ? 'يحسب ضِل زاوية وارتفاع الشمس وفق التاريخ والوقت والإحداثيات، ويقارنهما باتجاه المركبة في كل مرحلة من الطريق لتحديد النوافذ المعرّضة للشمس دون نسب دقة وهمية.'
      : 'The app computes solar azimuth and elevation for your trip date, time, and coordinates, then compares that against each road segment heading to highlight exposed windows.';
  String get replayOnboarding =>
      isAr ? 'إعادة عرض شاشات الترحيب' : 'Replay Onboarding';
  String get email => isAr ? 'البريد الإلكتروني' : 'Email';
  String get password => isAr ? 'كلمة المرور' : 'Password';
}
