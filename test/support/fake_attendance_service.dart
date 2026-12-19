import 'dart:async';

import 'package:campusconnect/data/sample_events.dart';
import 'package:campusconnect/models/campus_event.dart';
import 'package:campusconnect/services/attendance_service.dart';

// Stands in for Firestore in tests. It keeps one student's joined event ids
// in memory and sends the new list after every join or leave, the same way
// the Firestore stream does.
class FakeAttendanceService implements AttendanceService {
  FakeAttendanceService({
    Set<String>? joinedIds,
    List<CampusEvent>? events,
    this.failure,
  }) : events = events ?? sampleEvents,
       joinedIds =
           joinedIds ??
           sampleEvents
               .where((event) => event.initials.contains('EA'))
               .map((event) => event.id)
               .toSet();

  // All events the fake knows about, the sample events unless a test
  // passes its own, e.g. a cancelled one.
  final List<CampusEvent> events;
  final Set<String> joinedIds;
  final _changes = StreamController<List<CampusEvent>>.broadcast();

  // When set, join and leave throw it, like a full event or no connection.
  AttendanceFailure? failure;

  // When set, the joined events stream fails, like Firestore being offline.
  Object? loadError;

  List<String> requestedUids = [];

  List<CampusEvent> get _joined {
    final joined = events
        .where((event) => joinedIds.contains(event.id))
        .toList();
    joined.sort((a, b) => a.start.compareTo(b.start));
    return joined;
  }

  @override
  Stream<List<CampusEvent>> joinedEvents(String uid) async* {
    requestedUids.add(uid);
    final loadError = this.loadError;
    if (loadError != null) throw loadError;
    yield _joined;
    yield* _changes.stream;
  }

  // The sample events are not in a database, so there is no live version.
  @override
  Stream<CampusEvent?> eventUpdates(String eventId, String uid) {
    return Stream.value(null);
  }

  @override
  Future<void> join({required String eventId, required String uid}) async {
    final failure = this.failure;
    if (failure != null) throw failure;
    joinedIds.add(eventId);
    _changes.add(_joined);
  }

  @override
  Future<void> leave({required String eventId, required String uid}) async {
    final failure = this.failure;
    if (failure != null) throw failure;
    joinedIds.remove(eventId);
    _changes.add(_joined);
  }
}
