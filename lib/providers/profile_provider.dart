import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/app_user.dart';
import '../models/user_profile.dart';
import '../services/profile_service.dart';

// The signed-in student's profile, shared by Profile, Edit profile, Complete
// your profile and Discussion. It follows AuthProvider: when someone signs in
// it starts listening to their users/{uid} document, and when they sign out
// it forgets the profile.
class ProfileProvider extends ChangeNotifier {
  ProfileProvider(this._service);

  final ProfileService _service;
  StreamSubscription<UserProfile?>? _subscription;

  String? _uid;
  UserProfile? _profile;
  bool _loading = false;
  String? _error;
  bool _disposed = false;

  UserProfile? get profile => _profile;
  // Also true before the signed-in user is known, so the Profile tab shows a
  // spinner instead of flashing "not set up yet" while the session restores.
  bool get isLoading => _loading || _uid == null;
  // A message ready to show when the profile could not be loaded.
  String? get error => _error;

  // Called by the ProxyProvider in main() every time AuthProvider changes.
  // It runs during a build, so listeners are told right after it instead of
  // inside it.
  void updateUser(AppUser? user) {
    final uid = user?.uid;
    if (uid == _uid) return;
    _uid = uid;
    _listen();
    scheduleMicrotask(() {
      if (!_disposed) notifyListeners();
    });
  }

  // Try again after a failed load.
  void retry() {
    _listen();
    notifyListeners();
  }

  void _listen() {
    _subscription?.cancel();
    _subscription = null;
    _profile = null;
    _error = null;

    final uid = _uid;
    if (uid == null) {
      _loading = false;
      return;
    }
    _loading = true;
    _subscription = _service
        .watchProfile(uid)
        .listen(
          (profile) {
            _profile = profile;
            _loading = false;
            _error = null;
            notifyListeners();
          },
          onError: (Object _) {
            _loading = false;
            _error = 'Could not load your profile. Check your connection.';
            notifyListeners();
          },
        );
  }

  // Both writes throw if Firestore fails or is too slow, so the screen that
  // started them can show a message. The listener above then delivers the
  // saved profile to every screen.
  Future<void> createProfile(UserProfile profile) {
    return _service.createProfile(profile);
  }

  Future<void> saveProfile(UserProfile profile) {
    return _service.saveProfile(profile);
  }

  @override
  void dispose() {
    _disposed = true;
    _subscription?.cancel();
    super.dispose();
  }
}
