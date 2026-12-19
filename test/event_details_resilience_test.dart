import 'package:campusconnect/models/campus_event.dart';
import 'package:campusconnect/providers/auth_provider.dart';
import 'package:campusconnect/providers/joined_events_provider.dart';
import 'package:campusconnect/screens/event_details_screen.dart';
import 'package:campusconnect/services/attendance_service.dart';
import 'package:campusconnect/services/comment_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/fake_attendance_service.dart';
import 'support/fake_auth_service.dart';
import 'support/fake_comment_service.dart';

class _ErrorEventUpdatesAttendanceService extends FakeAttendanceService {
  @override
  Stream<CampusEvent?> eventUpdates(String eventId, String uid) {
    return Stream<CampusEvent?>.error(Exception('offline'));
  }
}

CampusEvent _eventWithHost(String host) {
  return CampusEvent(
    id: 'ev-host',
    title: 'Campus Meetup',
    category: 'Social',
    day: DateTime(2026, 12, 20),
    timeRange: '14:00–16:00',
    location: 'UC',
    going: 1,
    capacity: 20,
    imageUrl: '',
    initials: const [],
    description: 'Testing organizer fallback.',
    host: host,
    createdBy: 'other-user',
    attendeeIds: const ['other-user'],
  );
}

Widget _app(CampusEvent event, AttendanceService attendance) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider(
        create: (_) => AuthProvider(FakeAuthService(signedInUser: testUser)),
      ),
      ChangeNotifierProvider(
        create: (context) =>
            JoinedEventsProvider(context.read<AuthProvider>(), attendance),
      ),
      Provider<CommentService>(create: (_) => FakeCommentService()),
    ],
    child: MaterialApp(home: EventDetailsScreen(event: event)),
  );
}

void main() {
  testWidgets('empty host name falls back without crashing', (tester) async {
    await tester.pumpWidget(_app(_eventWithHost(''), FakeAttendanceService()));
    await tester.pumpAndSettle();

    expect(find.text('Campus organizer'), findsOneWidget);
    expect(find.text('CO'), findsOneWidget);
  });

  testWidgets('host name with extra spaces computes initials safely', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(_eventWithHost('  Film   Club  '), FakeAttendanceService()),
    );
    await tester.pumpAndSettle();

    expect(find.text('Film   Club'), findsOneWidget);
    expect(find.text('FC'), findsOneWidget);
  });

  testWidgets('live event stream errors do not crash Event Details', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(_eventWithHost('Film Club'), _ErrorEventUpdatesAttendanceService()),
    );
    await tester.pumpAndSettle();

    expect(find.text('Campus Meetup'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
