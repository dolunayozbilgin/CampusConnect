import 'package:campusconnect/data/sample_events.dart';
import 'package:campusconnect/providers/auth_provider.dart';
import 'package:campusconnect/providers/joined_events_provider.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_attendance_service.dart';
import 'support/fake_auth_service.dart';

void main() {
  late FakeAuthService auth;
  late FakeAttendanceService attendance;
  late JoinedEventsProvider provider;

  setUp(() async {
    auth = FakeAuthService(signedInUser: testUser);
    attendance = FakeAttendanceService();
    provider = JoinedEventsProvider(AuthProvider(auth), attendance);
    // Let the signed-in user and the first list arrive.
    await pumpEventQueue();
  });

  test('loads the events the signed-in user joined', () {
    expect(attendance.requestedUids, [testUser.uid]);
    expect(provider.isLoading, isFalse);
    expect(provider.events.length, 3);
    expect(provider.isJoined(sampleEvents[0]), isTrue);
    expect(provider.isJoined(sampleEvents[2]), isFalse);
  });

  test('join adds the event once the service sends the new list', () async {
    await provider.join(sampleEvents[2]);
    await pumpEventQueue();

    expect(provider.events.length, 4);
    expect(provider.isJoined(sampleEvents[2]), isTrue);
  });

  test('leave removes the event', () async {
    await provider.leave(sampleEvents[0]);
    await pumpEventQueue();

    expect(provider.events.length, 2);
    expect(provider.isJoined(sampleEvents[0]), isFalse);
  });

  test('the list is cleared when the user logs out', () async {
    await auth.signOut();
    await pumpEventQueue();

    expect(provider.events, isEmpty);
    expect(provider.isJoined(sampleEvents[0]), isFalse);
  });
}
