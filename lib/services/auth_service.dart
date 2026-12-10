import 'package:firebase_auth/firebase_auth.dart';

import '../models/app_user.dart';
import 'auth_failure.dart';

// Everything the app needs from authentication. Widgets and providers depend
// on this class, not on Firebase, so tests can swap in a fake.
abstract class AuthService {
  // The user who is signed in right now, or null.
  AppUser? get currentUser;

  // Emits the user when someone signs in and null when they sign out. The
  // first event is the restored session when the app is reopened.
  Stream<AppUser?> authStateChanges();

  // These throw an AuthFailure with a message that is ready to show.
  Future<AppUser> signIn({required String email, required String password});

  Future<AppUser> signUp({
    required String name,
    required String email,
    required String password,
  });

  Future<void> signOut();

  // Asks Firebase to email a password reset link to this address.
  Future<void> sendPasswordReset({required String email});
}

class FirebaseAuthService implements AuthService {
  FirebaseAuthService({FirebaseAuth? auth})
    : _auth = auth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;

  @override
  AppUser? get currentUser => _toAppUser(_auth.currentUser);

  // userChanges() is authStateChanges() plus profile updates. Sign up sets the
  // display name right after creating the account, and this way the new name
  // reaches listeners too.
  @override
  Stream<AppUser?> authStateChanges() {
    return _auth.userChanges().map(_toAppUser);
  }

  @override
  Future<AppUser> signIn({required String email, required String password}) {
    return _guard(() async {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      return _requireUser(credential.user);
    });
  }

  @override
  Future<AppUser> signUp({
    required String name,
    required String email,
    required String password,
  }) {
    return _guard(() async {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user;
      if (user == null) throw AuthFailure.fromCode('unknown');

      // The account already exists at this point. A failed name update must
      // not turn a successful sign up into an error.
      try {
        await user.updateDisplayName(name.trim());
      } on FirebaseAuthException {
        // The name can be set again from Edit profile.
      }
      return AppUser(
        uid: user.uid,
        email: user.email ?? email.trim(),
        displayName: name.trim(),
      );
    });
  }

  @override
  Future<void> signOut() => _guard(_auth.signOut);

  @override
  Future<void> sendPasswordReset({required String email}) {
    return _guard(() => _auth.sendPasswordResetEmail(email: email.trim()));
  }

  // Turns anything that goes wrong into an AuthFailure, so a screen only
  // ever has to catch one type and the app does not crash on a bad request.
  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on AuthFailure {
      rethrow;
    } on FirebaseAuthException catch (e) {
      throw AuthFailure.fromCode(e.code);
    } on Exception {
      throw AuthFailure.fromCode('unknown');
    }
  }

  AppUser _requireUser(User? user) {
    final appUser = _toAppUser(user);
    if (appUser == null) throw AuthFailure.fromCode('unknown');
    return appUser;
  }

  // Missing fields become empty strings instead of null, so a half filled
  // Firebase account cannot crash a screen.
  AppUser? _toAppUser(User? user) {
    if (user == null) return null;
    return AppUser(
      uid: user.uid,
      email: user.email ?? '',
      displayName: user.displayName ?? '',
    );
  }
}
