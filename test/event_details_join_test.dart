import 'package:campusconnect/data/sample_events.dart';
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

// Campus 5K: not joined yet and has free spots.
final _event = sampleEvents[2];

Widget _app(FakeAttendanceService attendance, {CampusEvent? event}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider(
        create: (_) => AuthProvider(FakeAuthService(signedInUser: testUser)),
      ),
      ChangeNotifierProvider(
        create: (context) =>
            JoinedEventsProvider(context.read<AuthProvider>(), attendance),
      ),
      // Event Details shows the live comment count.
      Provider<CommentService>(create: (_) => FakeCommentService()),
    ],
    child: MaterialApp(home: EventDetailsScreen(event: event ?? _event)),
  );
}

void main() {
  testWidgets('joining saves the event and switches the button', (
    tester,
  ) async {
    final attendance = FakeAttendanceService();
    await tester.pumpWidget(_app(attendance));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Join event'));
    await tester.pumpAndSettle();

    expect(attendance.joinedIds, contains(_event.id));
    expect(find.text('You joined ${_event.title}'), findsOneWidget);
    expect(find.text('Joined · Leave'), findsOneWidget);
  });

  testWidgets('a failed join shows the message and keeps the Join button', (
    tester,
  ) async {
    final attendance = FakeAttendanceService(
      failure: const AttendanceFailure('Sorry, this event is already full.'),
    );
    await tester.pumpWidget(_app(attendance));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Join event'));
    await tester.pumpAndSettle();

    expect(attendance.joinedIds, isNot(contains(_event.id)));
    expect(find.text('Sorry, this event is already full.'), findsOneWidget);
    expect(find.text('Join event'), findsOneWidget);
  });

  testWidgets('leaving after confirming removes the event', (tester) async {
    final attendance = FakeAttendanceService(joinedIds: {_event.id});
    await tester.pumpWidget(_app(attendance));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Joined · Leave'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Leave event'));
    await tester.pumpAndSettle();

    expect(attendance.joinedIds, isNot(contains(_event.id)));
    expect(find.text('You left ${_event.title}'), findsOneWidget);
    expect(find.text('Join event'), findsOneWidget);
  });

  testWidgets('a cancelled event shows the notice and cannot be joined', (
    tester,
  ) async {
    final attendance = FakeAttendanceService();
    await tester.pumpWidget(
      _app(attendance, event: _event.copyWith(isCancelled: true)),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('This event was cancelled by the organizer.'),
      findsOneWidget,
    );
    expect(find.text('Join event'), findsNothing);
    final button = tester.widget<ButtonStyleButton>(
      find.ancestor(
        of: find.text('Event cancelled'),
        matching: find.bySubtype<ButtonStyleButton>(),
      ),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('someone who joined can remove a cancelled event', (
    tester,
  ) async {
    final attendance = FakeAttendanceService(joinedIds: {_event.id});
    await tester.pumpWidget(
      _app(attendance, event: _event.copyWith(isCancelled: true)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Remove from My Events'));
    await tester.pumpAndSettle();

    expect(attendance.joinedIds, isNot(contains(_event.id)));
    expect(find.text('Event cancelled'), findsOneWidget);
  });
}
