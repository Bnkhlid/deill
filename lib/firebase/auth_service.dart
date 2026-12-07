import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

class AuthService {
  static bool get _ready => Firebase.apps.isNotEmpty;

  static Stream<User?> authStateChanges() {
    if (!_ready) return Stream<User?>.value(null);
    return FirebaseAuth.instance.authStateChanges();
  }

  static Future<User> signInEmail(String email, String password) async {
    if (!_ready) throw Exception('FIREBASE_NOT_INITIALIZED');
    final cred = await FirebaseAuth.instance.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final user = cred.user!;
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('profile')
          .doc('account')
          .set({
        'email': user.email,
        'displayName': user.displayName ?? '',
        'lastSignInAt': DateTime.now().toIso8601String(),
      }, SetOptions(merge: true));
    } catch (_) {}
    return user;
  }

  static Future<User> signUpEmail(String email, String password, [String? displayName]) async {
    if (!_ready) throw Exception('FIREBASE_NOT_INITIALIZED');
    final cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final user = cred.user!;
    final cleanName = displayName?.trim() ?? '';
    if (cleanName.isNotEmpty) {
      await user.updateDisplayName(cleanName);
    }
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('profile')
          .doc('account')
          .set({
        'email': user.email,
        'displayName': cleanName,
        'createdAt': DateTime.now().toIso8601String(),
        'lastSignInAt': DateTime.now().toIso8601String(),
      }, SetOptions(merge: true));
    } catch (_) {}
    return user;
  }

  static Future<void> updateAccountDisplayName(String displayName) async {
    if (!_ready) throw Exception('FIREBASE_NOT_INITIALIZED');
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw Exception('NO_USER');
    final cleanName = displayName.trim();
    await user.updateDisplayName(cleanName);
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('profile')
          .doc('account')
          .set({
        'displayName': cleanName,
        'updatedAt': DateTime.now().toIso8601String(),
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  static Future<void> resetPasswordEmail(String email) async {
    if (!_ready) throw Exception('FIREBASE_NOT_INITIALIZED');
    await FirebaseAuth.instance.sendPasswordResetEmail(email: email.trim());
  }

  static Future<void> signOutAccount() async {
    if (!_ready) return;
    await FirebaseAuth.instance.signOut();
  }

  static String mapError(Object err, bool isAr) {
    final msg = err.toString();
    if (msg.contains('configuration-not-found') || msg.contains('CONFIGURATION_NOT_FOUND')) {
      return isAr
          ? 'خدمة تسجيل الدخول غير مفعّلة بعد في Firebase Console — افتح Authentication واضغط Get started ثم فعّل Email/Password.'
          : 'Email/Password sign-in is not enabled yet in Firebase Console (Authentication -> Get started -> Email/Password).';
    }
    if (msg.contains('invalid-credential') || msg.contains('wrong-password') || msg.contains('user-not-found')) {
      return isAr ? 'البريد الإلكتروني أو كلمة المرور غير صحيحة.' : 'Incorrect email or password.';
    }
    if (msg.contains('email-already-in-use')) {
      return isAr
          ? 'هذا البريد الإلكتروني مسجّل بالفعل. يمكنك تسجيل الدخول بدلاً من ذلك.'
          : 'This email is already registered. Try signing in instead.';
    }
    if (msg.contains('weak-password')) {
      return isAr ? 'كلمة المرور ضعيفة — استخدم 6 أحرف أو أرقام على الأقل.' : 'Password is too weak — use at least 6 characters.';
    }
    if (msg.contains('invalid-email')) {
      return isAr ? 'صيغة البريد الإلكتروني غير صحيحة.' : 'Please enter a valid email address.';
    }
    if (msg.contains('too-many-requests')) {
      return isAr ? 'محاولات كثيرة متتالية. انتظر قليلاً ثم أعد المحاولة.' : 'Too many attempts. Please wait a moment and try again.';
    }
    if (msg.contains('network-request-failed')) {
      return isAr ? 'تعذر الاتصال بالإنترنت. تحقق من الشبكة وحاول مجدداً.' : 'Network error. Check your connection and try again.';
    }
    return msg;
  }
}
