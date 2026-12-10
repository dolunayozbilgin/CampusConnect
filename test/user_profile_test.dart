import 'package:campusconnect/models/user_profile.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('fromMap reads every field of a users document', () {
    final profile = UserProfile.fromMap('uid-1', {
      'name': 'Deniz Yılmaz',
      'email': 'deniz@university.edu',
      'major': 'Engineering',
      'year': 2,
      'bio': 'Photographer',
      'interests': ['Photography', 'Music'],
      'createdAt': Timestamp.fromDate(DateTime(2026, 12, 1)),
    });

    expect(profile.uid, 'uid-1');
    expect(profile.name, 'Deniz Yılmaz');
    expect(profile.faculty, 'Engineering');
    expect(profile.year, 2);
    expect(profile.interests, ['Photography', 'Music']);
    expect(profile.createdAt, DateTime(2026, 12, 1));
  });

  test('missing or wrong fields fall back instead of crashing', () {
    final profile = UserProfile.fromMap('uid-2', {
      'name': 42,
      'year': 'second',
      'interests': ['Sports', 7, null],
    });

    expect(profile.name, '');
    expect(profile.email, '');
    expect(profile.faculty, '');
    expect(profile.year, 1);
    expect(profile.interests, ['Sports']);
    expect(profile.createdAt, isNull);
    expect(UserProfile.fromMap('uid-3', null).name, '');
  });

  test('toMap writes faculty as major and round-trips', () {
    const profile = UserProfile(
      uid: 'uid-4',
      name: 'Alp Gül',
      email: 'alp@university.edu',
      faculty: 'Science',
      year: 3,
      bio: 'Hi',
      interests: ['Arts'],
    );

    final map = profile.toMap();
    expect(map['major'], 'Science');
    expect(map.containsKey('faculty'), isFalse);

    final back = UserProfile.fromMap('uid-4', map);
    expect(back.faculty, 'Science');
    expect(back.year, 3);
    expect(back.interests, ['Arts']);
  });
}
