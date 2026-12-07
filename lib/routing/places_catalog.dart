import '../models/app_models.dart';

const List<Place> offlinePlaces = [
  Place(id: 'cairo-aboud', nameEn: 'Aboud Microbus Stand, Cairo', nameAr: 'موقف عبود، القاهرة', lat: 30.1045, lng: 31.2665, region: 'Egypt'),
  Place(id: 'alex-new-stand', nameEn: 'New Stand (Moharram Bek), Alexandria', nameAr: 'الموقف الجديد (محرم بك)، الإسكندرية', lat: 31.1910, lng: 29.9210, region: 'Egypt'),
  Place(id: 'tanta-sebrbay', nameEn: 'Sebrbay Microbus Stand, Tanta', nameAr: 'موقف سبرباي، طنطا', lat: 30.8065, lng: 30.9850, region: 'Egypt'),
  Place(id: 'damanhour-stand', nameEn: 'Damanhour Main Stand', nameAr: 'موقف دمنهور العمومي', lat: 31.0340, lng: 30.4680, region: 'Egypt'),
  Place(id: 'cairo-salam', nameEn: 'El Salam Microbus Stand, Cairo', nameAr: 'موقف السلام النموذجي، القاهرة', lat: 30.1690, lng: 31.4255, region: 'Egypt'),
  Place(id: 'cairo-riadh', nameEn: 'Abdel Moneim Riad Stand, Cairo', nameAr: 'موقف عبد المنعم رياض، القاهرة', lat: 30.0496, lng: 31.2335, region: 'Egypt'),
  Place(id: 'giza-monib', nameEn: 'El Mounib Microbus Stand, Giza', nameAr: 'موقف المنيب، الجيزة', lat: 29.9814, lng: 31.2121, region: 'Egypt'),
  Place(id: 'cairo-marg', nameEn: 'New El Marg Stand, Cairo', nameAr: 'موقف المرج الجديد، القاهرة', lat: 30.1636, lng: 31.3383, region: 'Egypt'),
  Place(id: 'mansoura-stand', nameEn: 'Mansoura New Stand', nameAr: 'الموقف الجديد، المنصورة', lat: 31.0365, lng: 31.3802, region: 'Egypt'),
  Place(id: 'ismailia-stand', nameEn: 'Ismailia Bus & Microbus Stand', nameAr: 'موقف الإسماعيلية العمومي', lat: 30.5965, lng: 32.2715, region: 'Egypt'),
  Place(id: 'suez-stand', nameEn: 'Suez Regional Stand', nameAr: 'موقف السويس الإقليمي', lat: 29.9668, lng: 32.5498, region: 'Egypt'),
  Place(id: 'ain-sokhna', nameEn: 'Ain Sokhna Gate', nameAr: 'بوابة العين السخنة', lat: 29.6002, lng: 32.3167, region: 'Egypt'),
  Place(id: 'hurghada', nameEn: 'Hurghada Bus Stand', nameAr: 'موقف الغردقة', lat: 27.2579, lng: 33.8116, region: 'Egypt'),
  Place(id: 'luxor', nameEn: 'Luxor Regional Stand', nameAr: 'موقف الأقصر', lat: 25.6872, lng: 32.6396, region: 'Egypt'),
  Place(id: 'aswan', nameEn: 'Aswan Regional Stand', nameAr: 'موقف أسوان', lat: 24.0889, lng: 32.8998, region: 'Egypt'),
  Place(id: 'riyadh', nameEn: 'Riyadh', nameAr: 'الرياض', lat: 24.7136, lng: 46.6753, region: 'KSA'),
  Place(id: 'jeddah', nameEn: 'Jeddah', nameAr: 'جدة', lat: 21.4858, lng: 39.1925, region: 'KSA'),
  Place(id: 'dubai', nameEn: 'Dubai', nameAr: 'دبي', lat: 25.2048, lng: 55.2708, region: 'UAE'),
];

List<Place> filterOfflinePlaces(String query) {
  final trimmed = query.trim();
  if (trimmed.isEmpty) return offlinePlaces;
  final q = trimmed.toLowerCase();
  return offlinePlaces.where((p) {
    return p.nameEn.toLowerCase().contains(q) ||
        p.nameAr.contains(trimmed) ||
        (p.region != null && p.region!.toLowerCase().contains(q));
  }).toList();
}
