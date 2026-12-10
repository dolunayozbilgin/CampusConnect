import 'package:campusconnect/data/sample_events.dart';
import 'package:campusconnect/providers/auth_provider.dart';
import 'package:campusconnect/providers/joined_events_provider.dart';
import 'package:campusconnect/screens/my_events_screen.dart';
import 'package:campusconnect/services/attendance_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/fake_attendance_service.dart';
import 'support/fake_auth_service.dart';

Widget _app([FakeAttendanceService? attendance]) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider(
        create: (_) => AuthProvider(FakeAuthService(signedInUser: testUser)),
      ),
      ChangeNotifierProvider(
        create: (context) => JoinedEventsProvider(
          context.read<AuthProvider>(),
          attendance ?? FakeAttendanceService(),
        ),
      ),
    ],
    child: const MaterialApp(home: Scaffold(body: MyEventsScreen())),
  );
}

void main() {
  testWidgets('leaving an event removes its card and undo brings it back', (
    tester,
  ) async {
    await tester.pumpWidget(_app());
    // The signed-in user and the joined list arrive through streams.
    await tester.pumpAndSettle();

    expect(find.text('3 events you joined'), findsOneWidget);
    expect(find.text('Photography Walk'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close).first);
    await tester.pumpAndSettle();
    expect(find.text('Leave this event?'), findsOneWidget);

    await tester.tap(find.text('Leave'));
    await tester.pumpAndSettle();
    expect(find.text('Photography Walk'), findsNothing);
    expect(find.text('2 events you joined'), findsOneWidget);
    expect(find.text('Left Photography Walk'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('Photography Walk'), findsOneWidget);
    expect(find.text('3 events you joined'), findsOneWidget);
  });

  testWidgets('cancel keeps the event in the list', (tester) async {
    await tester.pumpWidget(_app());
    // The signed-in user and the joined list arrive through streams.
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.close).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.text('Campus Film Night'), findsOneWidget);
    expect(find.text('3 events you joined'), findsOneWidget);
  });

  testWidgets('a failed leave keeps the card and shows the message', (
    tester,
  ) async {
    final attendance = FakeAttendanceService(
      failure: const AttendanceFailure('Could not leave the event.'),
    );
    await tester.pumpWidget(_app(attendance));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.close).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Leave'));
    await tester.pumpAndSettle();

    expect(find.text('Could not leave the event.'), findsOneWidget);
    expect(find.text('Photography Walk'), findsOneWidget);
    expect(find.text('3 events you joined'), findsOneWidget);
  });

  testWidgets('a loading error offers Try again, which loads the list', (
    tester,
  ) async {
    final attendance = FakeAttendanceService()..loadError = Exception('x');
    await tester.pumpWidget(_app(attendance));
    await tester.pumpAndSettle();

    expect(find.text('Try again'), findsOneWidget);
    expect(find.text('Photography Walk'), findsNothing);

    attendance.loadError = null;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(find.text('Photography Walk'), findsOneWidget);
    expect(find.text('3 events you joined'), findsOneWidget);
  });

  testWidgets('a cancelled event is marked in the list', (tester) async {
    final cancelled = sampleEvents[2].copyWith(isCancelled: true);
    final attendance = FakeAttendanceService(
      events: [cancelled],
      joinedIds: {cancelled.id},
    );
    await tester.pumpWidget(_app(attendance));
    await tester.pumpAndSettle();

    expect(find.text(cancelled.title), findsOneWidget);
    expect(find.text('Cancelled'), findsOneWidget);
  });
}
