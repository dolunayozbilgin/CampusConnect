import 'package:campusconnect/data/sample_events.dart';
import 'package:campusconnect/providers/joined_events_provider.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('starts with the events the user already joined', () {
    final provider = JoinedEventsProvider();

    expect(provider.events.length, 3);
    expect(provider.isJoined(sampleEvents[0]), isTrue);
    expect(provider.isJoined(sampleEvents[2]), isFalse);
  });

  test('join adds an event and notifies listeners', () {
    final provider = JoinedEventsProvider();
    var calls = 0;
    provider.addListener(() => calls++);

    provider.join(sampleEvents[2]);

    expect(provider.events.length, 4);
    expect(provider.isJoined(sampleEvents[2]), isTrue);
    expect(calls, 1);
  });

  test('joining the same event twice does not add it again', () {
    final provider = JoinedEventsProvider();

    provider.join(sampleEvents[2]);
    provider.join(sampleEvents[2]);

    expect(provider.events.length, 4);
  });

  test('leave removes the event', () {
    final provider = JoinedEventsProvider();

    provider.leave(sampleEvents[0]);

    expect(provider.events.length, 2);
    expect(provider.isJoined(sampleEvents[0]), isFalse);
  });

  test('join with an index puts the event back in the same place', () {
    final provider = JoinedEventsProvider();
    final first = provider.events[0];

    provider.leave(first);
    provider.join(first, index: 0);

    expect(provider.events[0].id, first.id);
    expect(provider.events.length, 3);
  });
}
