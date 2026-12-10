import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/app_user.dart';
import '../services/auth_service.dart';

// Who is signed in, shared by every screen. It follows the auth service, so
// the app reacts the moment someone signs in, signs out, or the saved session
// is restored after a restart.
class AuthProvider extends ChangeNotifier {
  AuthProvider(this._service) {
    _subscription = _service.authStateChanges().listen(
      _onUserChanged,
      onError: (Object _) => _onUserChanged(null),
    );
  }

  final AuthService _service;
  late final StreamSubscription<AppUser?> _subscription;

  AppUser? _user;
  // True until the first answer arrives. Without it the login screen would
  // flash for a moment on every start, even for a signed-in user.
  bool _initializing = true;

  AppUser? get user => _user;
  bool get isSignedIn => _user != null;
  bool get isInitializing => _initializing;

  // The three actions below throw an AuthFailure when they fail, so the
  // screen that started them can show the message.
  Future<void> signIn({required String email, required String password}) {
    return _service.signIn(email: email, password: password);
  }

  // Returns the new account, so the caller can create the user's profile
  // document under the same uid.
  Future<AppUser> signUp({
    required String name,
    required String email,
    required String password,
  }) {
    return _service.signUp(name: name, email: email, password: password);
  }

  Future<void> signOut() => _service.signOut();

  Future<void> sendPasswordReset({required String email}) {
    return _service.sendPasswordReset(email: email);
  }

  void _onUserChanged(AppUser? user) {
    // Token refreshes arrive as the same user again. Nothing to redraw.
    if (!_initializing && user == _user) return;
    _user = user;
    _initializing = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
