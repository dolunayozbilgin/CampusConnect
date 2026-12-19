import 'package:campusconnect/data/sample_events.dart';
import 'package:campusconnect/services/event_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every seeded sample event satisfies Firestore create rules', () {
    const uid = 'seed-uid';

    for (final event in sampleEvents) {
      final data = seededEventMap(event, uid);
      final title = data['title'];
      final description = data['description'];
      final category = data['category'];
      final location = data['location'];
      final start = data['start'];
      final end = data['end'];
      final capacity = data['capacity'];
      final attendeeIds = data['attendeeIds'];

      expect(data['createdBy'], uid);
      expect(attendeeIds, [uid]);
      expect(data['isCancelled'], isFalse);

      expect(title, isA<String>());
      expect((title as String).isNotEmpty, isTrue);
      expect(title.length, lessThanOrEqualTo(100));

      expect(description, isA<String>());
      expect((description as String).length, lessThanOrEqualTo(2000));

      expect(category, isA<String>());
      expect(location, isA<String>());

      expect(start, isA<DateTime>());
      expect(end, isA<DateTime>());
      expect((end as DateTime).isAfter(start as DateTime), isTrue);

      expect(capacity, isA<int>());
      expect(capacity as int, greaterThanOrEqualTo(1));
      expect((attendeeIds as List).length, lessThanOrEqualTo(capacity));
    }
  });
}
