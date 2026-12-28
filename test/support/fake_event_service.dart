import 'dart:async';

import 'package:campusconnect/models/campus_event.dart';
import 'package:campusconnect/services/event_service.dart';

// An EventService that keeps everything in memory and records each write,
// so widget tests can check what Create and Edit Event saved.
class FakeEventService implements EventService {
  FakeEventService({this.failure, this.hold, this.offline = false});

  // What watchOffline reports, so a test can show the offline banner.
  final bool offline;

  // When set, every write throws this instead of succeeding.
  EventWriteFailure? failure;

  // When set, every write waits for it. Lets a test look at the screen while
  // a request is still running.
  Completer<void>? hold;

  final List<CampusEvent> created = [];
  final List<CampusEvent> updated = [];
  final List<String> cancelledIds = [];
  final List<String> deletedIds = [];
  int _nextId = 0;
  int idRequests = 0;

  @override
  Stream<List<CampusEvent>> streamEvents() async* {
    yield created;
  }

  @override
  Stream<bool> watchOffline() => Stream.value(offline);

  @override
  Future<void> seedSampleEvents() async {}

  @override
  String newEventId() {
    idRequests++;
    return 'event-${_nextId++}';
  }

  @override
  Future<CampusEvent> createEvent(CampusEvent draft) async {
    await _gate();
    final saved = CampusEvent(
      id: draft.id,
      title: draft.title,
      category: draft.category,
      day: draft.day,
      timeRange: draft.timeRange,
      location: draft.location,
      going: 1,
      capacity: draft.capacity,
      imageUrl: draft.imageUrl,
      initials: const [],
      description: draft.description,
      host: 'Deniz Yilmaz',
      isOrganizer: true,
      createdBy: 'test-uid',
      attendeeIds: const ['test-uid'],
    );
    created.add(saved);
    return saved;
  }

  @override
  Future<void> updateEvent(CampusEvent event) async {
    await _gate();
    updated.add(event);
  }

  @override
  Future<void> cancelEvent(String eventId) async {
    await _gate();
    cancelledIds.add(eventId);
  }

  @override
  Future<void> deleteEvent(String eventId) async {
    await _gate();
    deletedIds.add(eventId);
  }

  Future<void> _gate() async {
    await hold?.future;
    final failure = this.failure;
    if (failure != null) throw failure;
  }
}
