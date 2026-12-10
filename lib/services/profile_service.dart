import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/user_profile.dart';

// Everything the app needs to read and write profiles. Screens and providers
// depend on this class, not on Firestore, so tests can swap in a fake.
abstract class ProfileService {
  // The profile of one user, again every time it changes. Emits null while
  // the users/{uid} document does not exist yet.
  Stream<UserProfile?> watchProfile(String uid);

  // Creates users/{uid} right after sign up.
  Future<void> createProfile(UserProfile profile);

  // Saves the fields edited on Edit profile or Complete your profile.
  Future<void> saveProfile(UserProfile profile);
}

class FirestoreProfileService implements ProfileService {
  FirestoreProfileService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  // A write waits for the server. Without a limit a bad connection would
  // keep the Save button spinning forever.
  static const _timeout = Duration(seconds: 10);

  CollectionReference<Map<String, dynamic>> get _users =>
      _firestore.collection('users');

  @override
  Stream<UserProfile?> watchProfile(String uid) {
    return _users.doc(uid).snapshots().map((doc) {
      if (!doc.exists) return null;
      return UserProfile.fromMap(doc.id, doc.data());
    });
  }

  @override
  Future<void> createProfile(UserProfile profile) {
    // merge keeps anything already there if the same account signs up twice.
    return _users
        .doc(profile.uid)
        .set({
          ...profile.toMap(),
          'createdAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true))
        .timeout(_timeout);
  }

  @override
  Future<void> saveProfile(UserProfile profile) {
    // merge so fields written by others (createdAt) are left alone.
    return _users
        .doc(profile.uid)
        .set(profile.toMap(), SetOptions(merge: true))
        .timeout(_timeout);
  }
}
