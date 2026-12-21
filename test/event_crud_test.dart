import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:campusconnect/data/sample_events.dart';
import 'package:campusconnect/models/campus_event.dart';
import 'package:campusconnect/providers/auth_provider.dart';
import 'package:campusconnect/providers/joined_events_provider.dart';
import 'package:campusconnect/screens/create_event_screen.dart';
import 'package:campusconnect/screens/event_details_screen.dart';
import 'package:campusconnect/services/comment_service.dart';
import 'package:campusconnect/services/event_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/fake_attendance_service.dart';
import 'support/fake_auth_service.dart';
import 'support/fake_comment_service.dart';
import 'support/fake_event_service.dart';
import 'support/quiet_http.dart';

// A real 1x1 PNG, so the cover preview can decode it.
final _tinyPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
);

final _myEvent = CampusEvent(
  id: 'ev-1',
  title: 'Board Game Night',
  category: 'Social',
  day: DateTime(2026, 12, 20),
  timeRange: '18:00–21:00',
  location: 'UC, Room 1',
  going: 3,
  capacity: 20,
  imageUrl: '',
  initials: const [],
  description: 'Bring your favourite game.',
  host: 'Deniz Yilmaz',
  isOrganizer: true,
  createdBy: 'test-uid',
  attendeeIds: const ['test-uid', 'a', 'b'],
);

// A page with one button that opens [screen] and keeps what it pops with.
class _Host extends StatefulWidget {
  const _Host({required this.screen});

  final Widget screen;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  Object? result = 'nothing yet';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: TextButton(
          onPressed: () async {
            final popped = await Navigator.push<Object?>(
              context,
              MaterialPageRoute(builder: (_) => widget.screen),
            );
            setState(() => result = popped);
          },
          child: const Text('Open'),
        ),
      ),
    );
  }
}

Widget _app(FakeEventService service, Widget home) {
  return MultiProvider(
    providers: [
      Provider<EventService?>.value(value: service),
      ChangeNotifierProvider(
        create: (_) => AuthProvider(FakeAuthService(signedInUser: testUser)),
      ),
      // Event Details opens after Publish and reads the comment count.
      Provider<CommentService>(create: (_) => FakeCommentService()),
      // Event Details opens after Publish and reads the joined events.
      ChangeNotifierProvider(
        create: (context) => JoinedEventsProvider(
          context.read<AuthProvider>(),
          FakeAttendanceService(),
        ),
      ),
    ],
    child: MaterialApp(home: home),
  );
}

Future<void> _openEdit(WidgetTester tester, FakeEventService service) async {
  tester.view.physicalSize = const Size(1200, 2400);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    _app(service, _Host(screen: CreateEventScreen(event: _myEvent))),
  );
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
}

_HostState _host(WidgetTester tester) {
  return tester.state<_HostState>(find.byType(_Host));
}

// Opens the start (index 0) or end (index 1) time picker and types the hour.
Future<void> _pickTime(WidgetTester tester, int index, int hour) async {
  await tester.tap(find.widgetWithText(TextFormField, 'HH : MM').at(index));
  await tester.pumpAndSettle();
  await tester.tap(find.byIcon(Icons.keyboard_outlined));
  await tester.pumpAndSettle();
  final inputs = find.descendant(
    of: find.byType(Dialog),
    matching: find.byType(TextField),
  );
  await tester.enterText(inputs.at(0), '$hour');
  await tester.enterText(inputs.at(1), '00');
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
}

void main() {
  // Default cover photos are network images; keep tests off the network.
  setUpAll(() {
    HttpOverrides.global = QuietHttpOverrides();
  });

  group('Edit Event', () {
    testWidgets('Save changes writes the edited fields and returns them', (
      tester,
    ) async {
      final service = FakeEventService();
      await _openEdit(tester, service);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Board Game Night'),
        'Board Game Marathon',
      );
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();

      expect(service.updated, hasLength(1));
      final saved = service.updated.single;
      expect(saved.id, 'ev-1');
      expect(saved.title, 'Board Game Marathon');
      expect(saved.attendeeIds, ['test-uid', 'a', 'b']);
      expect(find.byType(CreateEventScreen), findsNothing);
      expect(
        (_host(tester).result as CampusEvent).title,
        'Board Game Marathon',
      );
    });

    testWidgets('a failed save shows the reason and keeps the form open', (
      tester,
    ) async {
      final service = FakeEventService(
        failure: const EventWriteFailure('Could not save the event.'),
      );
      await _openEdit(tester, service);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Board Game Night'),
        'Board Game Marathon',
      );
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();

      expect(find.text('Could not save the event.'), findsOneWidget);
      expect(find.byType(CreateEventScreen), findsOneWidget);
      expect(find.text('Board Game Marathon'), findsOneWidget);
    });

    testWidgets('the button is disabled while saving', (tester) async {
      final service = FakeEventService(hold: Completer<void>());
      await _openEdit(tester, service);

      await tester.tap(find.text('Save changes'));
      await tester.pump();
      expect(find.text('Saving...'), findsOneWidget);
      await tester.tap(find.text('Saving...'));
      await tester.pump();

      service.hold!.complete();
      await tester.pumpAndSettle();
      expect(service.updated, hasLength(1));
    });

    testWidgets('Cancel event marks it cancelled after confirming', (
      tester,
    ) async {
      final service = FakeEventService();
      await _openEdit(tester, service);

      final cancel = find.widgetWithText(TextButton, 'Cancel event');
      await tester.ensureVisible(cancel);
      await tester.tap(cancel);
      await tester.pumpAndSettle();
      expect(
        find.text('3 attendees will see this event as cancelled.'),
        findsOneWidget,
      );

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Cancel event'),
        ),
      );
      await tester.pumpAndSettle();

      expect(service.cancelledIds, ['ev-1']);
      expect((_host(tester).result as CampusEvent).isCancelled, isTrue);
    });

    testWidgets('Keep event writes nothing', (tester) async {
      final service = FakeEventService();
      await _openEdit(tester, service);

      final cancel = find.widgetWithText(TextButton, 'Cancel event');
      await tester.ensureVisible(cancel);
      await tester.tap(cancel);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Keep event'));
      await tester.pumpAndSettle();

      expect(service.cancelledIds, isEmpty);
      expect(find.byType(CreateEventScreen), findsOneWidget);
    });

    Future<void> tapDelete(WidgetTester tester) async {
      final delete = find.widgetWithText(TextButton, 'Delete event');
      await tester.ensureVisible(delete);
      await tester.tap(delete);
      await tester.pumpAndSettle();
    }

    testWidgets('Delete event removes it after confirming', (tester) async {
      final service = FakeEventService();
      await _openEdit(tester, service);

      await tapDelete(tester);
      expect(find.text('Delete Board Game Night?'), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Delete'),
        ),
      );
      await tester.pumpAndSettle();

      expect(service.deletedIds, ['ev-1']);
      expect(_host(tester).result, isA<EventDeleted>());
      expect(find.byType(CreateEventScreen), findsNothing);
    });

    testWidgets('Keep event on the delete prompt deletes nothing', (
      tester,
    ) async {
      final service = FakeEventService();
      await _openEdit(tester, service);

      await tapDelete(tester);
      await tester.tap(find.text('Keep event'));
      await tester.pumpAndSettle();

      expect(service.deletedIds, isEmpty);
      expect(find.byType(CreateEventScreen), findsOneWidget);
    });

    testWidgets('a failed delete shows why and keeps the form open', (
      tester,
    ) async {
      final service = FakeEventService(
        failure: const EventWriteFailure(
          'You are not allowed to change this event.',
        ),
      );
      await _openEdit(tester, service);

      await tapDelete(tester);
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Delete'),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('You are not allowed to change this event.'),
        findsOneWidget,
      );
      expect(find.byType(CreateEventScreen), findsOneWidget);
    });

    testWidgets('Event Details closes with a message after a delete', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final service = FakeEventService();
      await tester.pumpWidget(
        _app(service, _Host(screen: EventDetailsScreen(event: _myEvent))),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      final manage = find.text('Manage event');
      await tester.ensureVisible(manage);
      await tester.tap(manage);
      await tester.pumpAndSettle();
      await tapDelete(tester);
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Delete'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(EventDetailsScreen), findsNothing);
      expect(find.text('Board Game Night was deleted'), findsOneWidget);
    });
  });

  group('Create Event', () {
    Future<void> fillForm(WidgetTester tester) async {
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Give your event a name'),
        'Robotics Demo',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'What should students know?'),
        'See the new robot arm.',
      );

      await tester.tap(find.byType(DropdownButtonFormField<String>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Academic').last);
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(TextFormField, 'DD / MM / YYYY'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      await _pickTime(tester, 0, 10);
      await _pickTime(tester, 1, 12);

      await tester.tap(find.byType(DropdownButtonFormField<String>).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('FENS').last);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'e.g. 20'),
        '15',
      );
    }

    testWidgets('Publish saves the event and opens its details', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final service = FakeEventService();
      await tester.pumpWidget(_app(service, const CreateEventScreen()));

      await fillForm(tester);
      await tester.tap(find.text('Publish event'));
      await tester.pumpAndSettle();

      expect(service.created, hasLength(1));
      final saved = service.created.single;
      expect(saved.id, 'event-0');
      expect(saved.title, 'Robotics Demo');
      expect(saved.category, 'Academic');
      expect(saved.timeRange, '10:00–12:00');
      expect(saved.location, 'FENS');
      expect(saved.capacity, 15);
      expect(find.byType(EventDetailsScreen), findsOneWidget);
      expect(find.text('Event published'), findsOneWidget);
    });

    testWidgets('a retry after a failure reuses the same event id', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final service = FakeEventService(
        failure: const EventWriteFailure('Could not reach the server.'),
      );
      await tester.pumpWidget(_app(service, const CreateEventScreen()));

      await fillForm(tester);
      await tester.tap(find.text('Publish event'));
      await tester.pumpAndSettle();
      expect(find.text('Could not reach the server.'), findsOneWidget);
      expect(find.byType(CreateEventScreen), findsOneWidget);

      service.failure = null;
      await tester.tap(find.text('Publish event'));
      await tester.pumpAndSettle();

      expect(service.idRequests, 1);
      expect(service.created.single.id, 'event-0');
    });

    testWidgets('Publish without a cover uses a photo for the category', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final service = FakeEventService();
      await tester.pumpWidget(_app(service, const CreateEventScreen()));

      await fillForm(tester);
      await tester.tap(find.text('Publish event'));
      await tester.pumpAndSettle();

      expect(service.created.single.imageUrl, defaultCoverFor('Academic'));
    });

    testWidgets('an uploaded cover photo is saved with the event', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final service = FakeEventService();
      await tester.pumpWidget(
        _app(service, CreateEventScreen(pickCover: () async => _tinyPng)),
      );

      await fillForm(tester);
      final upload = find.text('Upload cover image');
      await tester.ensureVisible(upload);
      await tester.tap(upload);
      await tester.pumpAndSettle();
      expect(find.text('Current cover'), findsOneWidget);

      await tester.tap(find.text('Publish event'));
      await tester.pumpAndSettle();

      expect(
        service.created.single.imageUrl,
        'data:image/jpeg;base64,${base64Encode(_tinyPng)}',
      );
    });

    testWidgets('a photo that is too large is not used', (tester) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final service = FakeEventService();
      final tooLarge = Uint8List(maxCoverBytes + 1);
      await tester.pumpWidget(
        _app(service, CreateEventScreen(pickCover: () async => tooLarge)),
      );

      final upload = find.text('Upload cover image');
      await tester.ensureVisible(upload);
      await tester.tap(upload);
      await tester.pump();

      expect(
        find.text('That photo is too large. Please choose another one.'),
        findsOneWidget,
      );
      expect(find.text('Current cover'), findsNothing);
    });

    testWidgets('closing the picker keeps the form without a cover', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final service = FakeEventService();
      await tester.pumpWidget(
        _app(service, CreateEventScreen(pickCover: () async => null)),
      );

      final upload = find.text('Upload cover image');
      await tester.ensureVisible(upload);
      await tester.tap(upload);
      await tester.pump();

      expect(find.text('Upload cover image'), findsOneWidget);
      expect(find.text('Current cover'), findsNothing);
    });
  });

  group('SampleEventService', () {
    test('a created event belongs to the organizer', () async {
      final service = SampleEventService(uid: 'me', host: 'Deniz');
      final saved = await service.createEvent(
        _myEvent.copyWith(title: 'Fresh event'),
      );
      addTearDown(() => sampleEvents.remove(saved));

      expect(saved.createdBy, 'me');
      expect(saved.host, 'Deniz');
      expect(saved.attendeeIds, ['me']);
      expect(saved.going, 1);
      expect(saved.isOrganizer, isTrue);
    });

    test('a deleted event leaves the list', () async {
      final service = SampleEventService(uid: 'me', host: 'Deniz');
      final saved = await service.createEvent(
        _myEvent.copyWith(title: 'Short lived'),
      );
      addTearDown(() => sampleEvents.remove(saved));

      await service.deleteEvent(saved.id);

      expect(sampleEvents.any((e) => e.id == saved.id), isFalse);
    });
  });
}
