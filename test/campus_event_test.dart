import 'package:campusconnect/models/campus_event.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final fullMap = {
    'title': 'Campus 5K',
    'description': 'A friendly run around campus.',
    'category': 'Sports',
    'location': 'Main Gate',
    'start': DateTime(2026, 12, 20, 9, 0),
    'end': DateTime(2026, 12, 20, 10, 30),
    'capacity': 40,
    'hostName': 'Running Club',
    'createdBy': 'user1',
    'isCancelled': false,
    'attendeeIds': ['user1', 'user2', 'user3'],
  };

  test('fromMap fills the fields from a Firestore map', () {
    final event = CampusEvent.fromMap('run', fullMap, uid: 'user1');

    expect(event.id, 'run');
    expect(event.title, 'Campus 5K');
    expect(event.day, DateTime(2026, 12, 20));
    expect(event.timeRange, '09:00–10:30');
    expect(event.going, 3);
    expect(event.capacity, 40);
    expect(event.host, 'Running Club');
    expect(event.isOrganizer, isTrue);
  });

  test('isOrganizer is false for another user', () {
    final event = CampusEvent.fromMap('run', fullMap, uid: 'user2');

    expect(event.isOrganizer, isFalse);
  });

  test('fromMap does not crash on an empty map', () {
    final event = CampusEvent.fromMap('empty', {});

    expect(event.title, '');
    expect(event.capacity, 0);
    expect(event.going, 0);
    expect(event.attendeeIds, isEmpty);
    expect(event.isCancelled, isFalse);
  });

  test('fromMap falls back safely on unexpected field types', () {
    final event = CampusEvent.fromMap('weird', {
      'title': 123,
      'category': '',
      'capacity': 'twenty',
      'isCancelled': 'yes',
      'hostName': null,
      'createdBy': '',
      'attendeeIds': ['u1', 42, null],
    }, uid: '');

    expect(event.title, '');
    expect(event.category, 'Social');
    expect(event.capacity, 0);
    expect(event.isCancelled, isFalse);
    expect(event.host, '');
    expect(event.isOrganizer, isFalse);
    expect(event.attendeeIds, ['u1']);
    expect(event.going, 1);
  });

  test('toMap and fromMap give back the same event', () {
    final event = CampusEvent.fromMap('run', fullMap);
    final again = CampusEvent.fromMap('run', event.toMap());

    expect(again.title, event.title);
    expect(again.capacity, event.capacity);
    expect(again.start, event.start);
    expect(again.end, event.end);
    expect(again.attendeeIds, event.attendeeIds);
  });
}
