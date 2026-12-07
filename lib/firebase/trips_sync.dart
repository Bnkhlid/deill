import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import '../models/app_models.dart';

class TripsSyncService {
  static bool get _ready => Firebase.apps.isNotEmpty;

  static Future<List<SavedTrip>> fetchCloudTrips(String userId) async {
    if (!_ready) return [];
    final snap = await FirebaseFirestore.instance
        .collection('users')
        .doc(userId)
        .collection('savedTrips')
        .get();
    return snap.docs
        .map((d) => SavedTrip.fromJson({...d.data(), 'id': d.id, 'syncedToCloud': true}))
        .toList();
  }

  static Future<SavedTrip> pushTripToCloud(String userId, SavedTrip trip) async {
    if (!_ready) return trip;
    final payload = trip.copyWith(syncedToCloud: true);
    await FirebaseFirestore.instance
        .collection('users')
        .doc(userId)
        .collection('savedTrips')
        .doc(trip.id)
        .set(payload.toJson());
    return payload;
  }

  static Future<void> removeTripFromCloud(String userId, String tripId) async {
    if (!_ready) return;
    await FirebaseFirestore.instance
        .collection('users')
        .doc(userId)
        .collection('savedTrips')
        .doc(tripId)
        .delete();
  }

  static Future<void> syncUserPreferencesToCloud(String userId, AppPreferences prefs) async {
    if (!_ready) return;
    await FirebaseFirestore.instance
        .collection('users')
        .doc(userId)
        .collection('profile')
        .doc('preferences')
        .set({
      ...prefs.toJson(),
      'updatedAt': DateTime.now().toIso8601String(),
    }, SetOptions(merge: true));
  }
}
