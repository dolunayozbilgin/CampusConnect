import 'package:cloud_firestore/cloud_firestore.dart';

// One student's profile, stored in Firestore at users/{uid}. The document id
// is the Firebase Authentication uid, so each profile belongs to one account.
class UserProfile {
  const UserProfile({
    required this.uid,
    required this.name,
    required this.email,
    this.faculty = '',
    this.year = 1,
    this.bio = '',
    this.interests = const [],
    this.createdAt,
  });

  // A new account right after sign up: only the name and email are known.
  factory UserProfile.newUser({
    required String uid,
    required String name,
    required String email,
  }) {
    return UserProfile(uid: uid, name: name.trim(), email: email.trim());
  }

  // Reads a users/{uid} document. Every field has a fallback, so an old or
  // half-filled document never crashes a screen.
  factory UserProfile.fromMap(String uid, Map<String, dynamic>? map) {
    final data = map ?? const <String, dynamic>{};
    return UserProfile(
      uid: uid,
      name: _string(data['name']),
      email: _string(data['email']),
      // Stored as "major" in the shared schema; shown as Faculty on screen.
      faculty: _string(data['major']),
      year: (data['year'] is num) ? (data['year'] as num).toInt() : 1,
      bio: _string(data['bio']),
      interests: (data['interests'] is List)
          ? (data['interests'] as List).whereType<String>().toList()
          : const [],
      createdAt: _date(data['createdAt']),
    );
  }

  final String uid;
  final String name;
  final String email;
  final String faculty;
  final int year;
  final String bio;
  final List<String> interests;
  final DateTime? createdAt;

  // The fields the app writes. createdAt is set once by the service with the
  // server time, so it is not part of this map.
  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'email': email,
      'major': faculty,
      'year': year,
      'bio': bio,
      'interests': interests,
    };
  }

  String get subtitle =>
      faculty.isEmpty ? 'Year $year' : '$faculty · Year $year';

  // Returns a new profile with only the given fields changed. The uid and
  // email never change because they come from the university account.
  UserProfile copyWith({
    String? name,
    String? faculty,
    int? year,
    String? bio,
    List<String>? interests,
  }) {
    return UserProfile(
      uid: uid,
      name: name ?? this.name,
      email: email,
      faculty: faculty ?? this.faculty,
      year: year ?? this.year,
      bio: bio ?? this.bio,
      interests: interests ?? this.interests,
      createdAt: createdAt,
    );
  }

  static String _string(Object? value) => value is String ? value : '';

  static DateTime? _date(Object? value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }
}
