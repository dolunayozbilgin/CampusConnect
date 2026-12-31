import 'dart:async';

import 'package:campusconnect/models/app_user.dart';
import 'package:campusconnect/providers/auth_provider.dart';
import 'package:campusconnect/providers/profile_provider.dart';
import 'package:campusconnect/services/auth_failure.dart';
import 'package:campusconnect/services/auth_service.dart';
import 'package:campusconnect/services/comment_service.dart';
import 'package:campusconnect/services/profile_service.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'fake_comment_service.dart';
import 'fake_profile_service.dart';

const testUser = AppUser(
  uid: 'test-uid',
  email: 'deniz@university.edu',
  displayName: 'Deniz Yilmaz',
);

// An AuthService that never touches Firebase, so widget tests can sign in,
// fail, and sign out in memory.
class FakeAuthService implements AuthService {
  FakeAuthService({
    AppUser? signedInUser,
    this.failure,
    this.signOutFailure,
    this.signOutHold,
    this.hold,
    this.resetFailure,
  }) : _current = signedInUser;

  AppUser? _current;
  final _changes = StreamController<AppUser?>.broadcast();

  // When set, signIn and signUp throw this instead of succeeding.
  AuthFailure? failure;

  // When set, signOut throws this and the user stays signed in.
  AuthFailure? signOutFailure;

  // When set, signOut waits for it. Lets a test inspect the screen and try
  // tapping again while logout is still running.
  Completer<void>? signOutHold;

  // When set, signIn and signUp wait for it. Lets a test look at the screen
  // while a request is still running.
  Completer<void>? hold;

  // What the screens asked for, so tests can check the right values were sent.
  String? lastEmail;
  String? lastPassword;
  String? lastName;
  int signOutCalls = 0;

  // When set, sendPasswordReset throws this instead of succeeding.
  AuthFailure? resetFailure;

  // Every address a reset link was requested for.
  final List<String> resetEmails = [];

  @override
  AppUser? get currentUser => _current;

  @override
  Stream<AppUser?> authStateChanges() async* {
    yield _current;
    yield* _changes.stream;
  }

  @override
  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    lastEmail = email;
    lastPassword = password;
    return _finish(email, '');
  }

  @override
  Future<AppUser> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    lastName = name;
    lastEmail = email;
    lastPassword = password;
    return _finish(email, name);
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
    await signOutHold?.future;
    final failure = signOutFailure;
    if (failure != null) throw failure;
    _set(null);
  }

  @override
  Future<void> sendPasswordReset({required String email}) async {
    resetEmails.add(email);
    await hold?.future;
    final failure = resetFailure;
    if (failure != null) throw failure;
  }

  Future<AppUser> _finish(String email, String name) async {
    await hold?.future;
    final failure = this.failure;
    if (failure != null) throw failure;
    final user = AppUser(uid: 'test-uid', email: email, displayName: name);
    _set(user);
    return user;
  }

  void _set(AppUser? user) {
    _current = user;
    _changes.add(user);
  }
}

// Wraps a screen the way main() does: the providers above MaterialApp, with
// in-memory services instead of Firebase.
Widget authTestApp({
  required Widget home,
  FakeAuthService? service,
  ProfileService? profileService,
  CommentService? commentService,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider(
        // Not lazy, so the provider is already listening when a test starts.
        lazy: false,
        create: (_) => AuthProvider(service ?? FakeAuthService()),
      ),
      Provider<CommentService>(
        create: (_) => commentService ?? FakeCommentService(),
      ),
      ChangeNotifierProxyProvider<AuthProvider, ProfileProvider>(
        lazy: false,
        create: (_) => ProfileProvider(profileService ?? FakeProfileService()),
        update: (_, auth, profile) => profile!..updateUser(auth.user),
      ),
    ],
    child: MaterialApp(home: home),
  );
}
