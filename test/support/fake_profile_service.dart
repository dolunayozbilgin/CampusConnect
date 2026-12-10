import 'dart:async';

import 'package:campusconnect/models/user_profile.dart';
import 'package:campusconnect/services/profile_service.dart';

import 'fake_auth_service.dart';

// The users/{uid} document of testUser in these tests.
const testProfile = UserProfile(
  uid: 'test-uid',
  name: 'Deniz Yılmaz',
  email: 'deniz@university.edu',
  faculty: 'Engineering',
  year: 2,
  bio: 'Amateur photographer and board game fan.',
  interests: ['Technology', 'Sports', 'Board games'],
);

// A ProfileService that keeps profiles in memory instead of Firestore.
class FakeProfileService implements ProfileService {
  FakeProfileService({Map<String, UserProfile>? profiles, this.loadError})
    : profiles = {...?profiles};

  // A store that already has testUser's profile.
  factory FakeProfileService.withTestProfile() {
    return FakeProfileService(profiles: {testUser.uid: testProfile});
  }

  final Map<String, UserProfile> profiles;
  final _changes = StreamController<String>.broadcast();

  // When set, loading fails with this error.
  Object? loadError;

  // When set, createProfile and saveProfile throw this.
  Exception? writeError;

  // When set, loading waits for it, so a test can see the loading state.
  Completer<void>? holdLoad;

  final List<UserProfile> created = [];
  final List<UserProfile> saved = [];

  @override
  Stream<UserProfile?> watchProfile(String uid) async* {
    await holdLoad?.future;
    final error = loadError;
    if (error != null) throw error;
    yield profiles[uid];
    yield* _changes.stream.where((id) => id == uid).map((id) => profiles[id]);
  }

  @override
  Future<void> createProfile(UserProfile profile) async {
    final error = writeError;
    if (error != null) throw error;
    created.add(profile);
    _store(profile);
  }

  @override
  Future<void> saveProfile(UserProfile profile) async {
    final error = writeError;
    if (error != null) throw error;
    saved.add(profile);
    _store(profile);
  }

  void _store(UserProfile profile) {
    profiles[profile.uid] = profile;
    _changes.add(profile.uid);
  }
}
