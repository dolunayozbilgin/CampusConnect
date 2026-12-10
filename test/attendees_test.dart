import 'dart:async';

import 'package:campusconnect/models/campus_event.dart';
import 'package:campusconnect/models/user_profile.dart';
import 'package:campusconnect/providers/auth_provider.dart';
import 'package:campusconnect/screens/attendees_screen.dart';
import 'package:campusconnect/services/attendee_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/fake_auth_service.dart';

// Sends whatever the test pushes, like the Firestore stream would.
class FakeAttendeeService implements AttendeeService {
  StreamController<List<UserProfile>> controller =
      StreamController<List<UserProfile>>();
  final requestedIds = <String>[];

  @override
  Stream<List<UserProfile>> watchAttendees(String eventId) {
    requestedIds.add(eventId);
    controller = StreamController<List<UserProfile>>();
    return controller.stream;
  }
}

final _event = CampusEvent(
  id: 'ev-1',
  title: 'Board Game Night',
  category: 'Social',
  day: DateTime(2026, 12, 20),
  timeRange: '18:00–21:00',
  location: 'UC, Room 1',
  going: 2,
  capacity: 20,
  imageUrl: '',
  initials: const [],
  description: '',
  host: 'Ece Tan',
  createdBy: 'organizer-uid',
);

const _organizer = UserProfile(
  uid: 'organizer-uid',
  name: 'Ece Tan',
  email: 'ece@university.edu',
  faculty: 'Arts',
  year: 2,
);

final _me = UserProfile(
  uid: testUser.uid,
  name: 'Deniz Yilmaz',
  email: testUser.email,
);

Widget _app(FakeAttendeeService service) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider(
        lazy: false,
        create: (_) => AuthProvider(FakeAuthService(signedInUser: testUser)),
      ),
      Provider<AttendeeService>.value(value: service),
    ],
    child: MaterialApp(home: AttendeesScreen(event: _event)),
  );
}

void main() {
  testWidgets('shows a spinner until the attendees arrive', (tester) async {
    final service = FakeAttendeeService();
    await tester.pumpWidget(_app(service));
    await tester.pump();

    expect(service.requestedIds, ['ev-1']);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('lists the organizer first and marks the signed-in user', (
    tester,
  ) async {
    final service = FakeAttendeeService();
    await tester.pumpWidget(_app(service));
    service.controller.add([_me, _organizer]);
    await tester.pumpAndSettle();

    expect(find.text('2 going · Capacity 20'), findsOneWidget);
    expect(find.text('Ece Tan'), findsOneWidget);
    expect(find.text('Organizer'), findsOneWidget);
    expect(find.text('You'), findsNWidgets(2));
    final organizerY = tester.getTopLeft(find.text('Ece Tan')).dy;
    final meY = tester.getTopLeft(find.text('You').first).dy;
    expect(organizerY, lessThan(meY));
  });

  testWidgets('says so when nobody has joined', (tester) async {
    final service = FakeAttendeeService();
    await tester.pumpWidget(_app(service));
    service.controller.add([]);
    await tester.pumpAndSettle();

    expect(find.text('No one has joined yet.'), findsOneWidget);
    expect(find.text('0 going · Capacity 20'), findsOneWidget);
  });

  testWidgets('shows an error and loads again on Try again', (tester) async {
    final service = FakeAttendeeService();
    await tester.pumpWidget(_app(service));
    service.controller.addError(Exception('offline'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Could not load the attendees'), findsOneWidget);

    await tester.tap(find.text('Try again'));
    await tester.pump();
    service.controller.add([_organizer]);
    await tester.pumpAndSettle();

    expect(service.requestedIds, ['ev-1', 'ev-1']);
    expect(find.text('Ece Tan'), findsOneWidget);
  });
}
