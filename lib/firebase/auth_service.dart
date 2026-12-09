import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:google_sign_in/google_sign_in.dart';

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

  static Future<User> signUpEmail(String email, String password,
      [String? displayName]) async {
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

  static const String _googleWebClientId =
      '856413057602-oc3nsj5ru9587dr1kqepj6kodegd0cth.apps.googleusercontent.com';

  static Future<User?> signInGoogle() async {
    if (!_ready) throw Exception('FIREBASE_NOT_INITIALIZED');
    final gsi = GoogleSignIn(serverClientId: _googleWebClientId);
    final googleUser = await gsi.signIn();
    if (googleUser == null) return null; // User cancelled
    final googleAuth = await googleUser.authentication;
    final cred = GoogleAuthProvider.credential(
      accessToken: googleAuth.accessToken,
      idToken: googleAuth.idToken,
    );
    final userCred = await FirebaseAuth.instance.signInWithCredential(cred);
    final user = userCred.user!;
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('profile')
          .doc('account')
          .set({
        'email': user.email,
        'displayName': user.displayName ?? '',
        'provider': 'google',
        'lastSignInAt': DateTime.now().toIso8601String(),
      }, SetOptions(merge: true));
    } catch (_) {}
    return user;
  }

  static Future<void> signOutAccount() async {
    if (!_ready) return;
    try {
      await GoogleSignIn().signOut();
    } catch (_) {}
    await FirebaseAuth.instance.signOut();
  }

  static Future<void> deleteAccount({String? password}) async {
    if (!_ready) throw Exception('FIREBASE_NOT_INITIALIZED');
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw Exception('NO_USER');

    if (password != null && password.isNotEmpty && user.email != null) {
      final cred = EmailAuthProvider.credential(
        email: user.email!,
        password: password,
      );
      await user.reauthenticateWithCredential(cred);
    }

    final uid = user.uid;
    await user.delete();

    // Clean up user documents in Firestore best-effort
    try {
      final userDoc = FirebaseFirestore.instance.collection('users').doc(uid);
      for (final sub in ['trips', 'devices', 'profile']) {
        final snap = await userDoc.collection(sub).get();
        for (final d in snap.docs) {
          await d.reference.delete();
        }
      }
      await userDoc.delete();
    } catch (_) {}
  }

  static String mapError(Object err, bool isAr) {
    final msg = err.toString();
    if (msg.contains('FIREBASE_NOT_INITIALIZED')) {
      return isAr
          ? 'خدمة الحساب غير متصلة. راجع إعداد Firebase للتطبيق.'
          : 'Firebase Authentication is not configured for this app.';
    }
    if (msg.contains('operation-not-allowed')) {
      return isAr
          ? 'تسجيل البريد وكلمة المرور غير مفعّل في Firebase Authentication.'
          : 'Email and password sign-in is not enabled in Firebase Authentication.';
    }
    if (msg.contains('configuration-not-found') ||
        msg.contains('CONFIGURATION_NOT_FOUND')) {
      return isAr
          ? 'خدمة تسجيل الدخول غير مفعّلة بعد في Firebase Console — افتح Authentication واضغط Get started ثم فعّل Email/Password.'
          : 'Email/Password sign-in is not enabled yet in Firebase Console (Authentication -> Get started -> Email/Password).';
    }
    if (msg.contains('invalid-credential') ||
        msg.contains('wrong-password') ||
        msg.contains('user-not-found')) {
      return isAr
          ? 'البريد الإلكتروني أو كلمة المرور غير صحيحة.'
          : 'Incorrect email or password.';
    }
    if (msg.contains('email-already-in-use')) {
      return isAr
          ? 'هذا البريد الإلكتروني مسجّل بالفعل. يمكنك تسجيل الدخول بدلاً من ذلك.'
          : 'This email is already registered. Try signing in instead.';
    }
    if (msg.contains('weak-password')) {
      return isAr
          ? 'كلمة المرور ضعيفة — استخدم 6 أحرف أو أرقام على الأقل.'
          : 'Password is too weak — use at least 6 characters.';
    }
    if (msg.contains('invalid-email')) {
      return isAr
          ? 'صيغة البريد الإلكتروني غير صحيحة.'
          : 'Please enter a valid email address.';
    }
    if (msg.contains('too-many-requests')) {
      return isAr
          ? 'محاولات كثيرة متتالية. انتظر قليلاً ثم أعد المحاولة.'
          : 'Too many attempts. Please wait a moment and try again.';
    }
    if (msg.contains('requires-recent-login')) {
      return isAr
          ? 'يرجى تأكيد كلمة المرور لإتمام حذف الحساب.'
          : 'Please confirm your password to delete your account.';
    }
    if (msg.contains('network-request-failed')) {
      return isAr
          ? 'تعذر الاتصال بالإنترنت. تحقق من الشبكة وحاول مجدداً.'
          : 'Network error. Check your connection and try again.';
    }
    return msg;
  }
}
