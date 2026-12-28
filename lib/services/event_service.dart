import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../data/sample_events.dart';
import '../models/campus_event.dart';

// All event reads and writes go through here, widgets never touch Firestore
// directly.
abstract class EventService {
  // Every event, sorted by start time. Emits again whenever Firestore changes.
  Stream<List<CampusEvent>> streamEvents();

  // True while the events come from the copy Firestore keeps on the phone,
  // for example when there is no connection. The feed shows a banner then.
  Stream<bool> watchOffline();

  // Puts the sample events into an empty data source (used while developing).
  Future<void> seedSampleEvents();

  // A fresh id for an event that is about to be created. Create Event asks
  // for it once, so tapping Publish again after a failure overwrites the same
  // document instead of making a duplicate.
  String newEventId();

  // Saves a new event under draft.id. The signed-in user becomes the
  // organizer and the first attendee. Returns the event as it was saved.
  Future<CampusEvent> createEvent(CampusEvent draft);

  // Saves the fields the organizer can change on Edit Event. Attendees,
  // organizer and cancelled state are left as they are in the database.
  Future<void> updateEvent(CampusEvent event);

  // Marks the event as cancelled. It stays in the database, so attendees
  // still find it in My Events.
  Future<void> cancelEvent(String eventId);

  // Removes the event document for good. It leaves the feed and every
  // attendee's My Events.
  Future<void> deleteEvent(String eventId);
}

// Thrown when an event could not be saved. The message is ready to show.
class EventWriteFailure implements Exception {
  const EventWriteFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

class FirestoreEventService implements EventService {
  FirestoreEventService({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _db = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  // A write waits for the server. Without a limit a bad connection would
  // keep the button spinning forever.
  static const _timeout = Duration(seconds: 10);

  CollectionReference<Map<String, dynamic>> get _events =>
      _db.collection('events');

  @override
  Stream<List<CampusEvent>> streamEvents() {
    return _events.orderBy('start').snapshots().map((query) {
      final uid = _auth.currentUser?.uid;
      return query.docs
          .map((doc) => CampusEvent.fromMap(doc.id, doc.data(), uid: uid))
          .toList();
    });
  }

  @override
  Stream<bool> watchOffline() {
    // Metadata changes are needed, otherwise going online again with the
    // same data would not send a new value.
    return _events
        .snapshots(includeMetadataChanges: true)
        .map((query) => query.metadata.isFromCache)
        .distinct();
  }

  // Fills an empty 'events' collection with the sample events, so the feed
  // has something to show on a fresh Firebase project.
  @override
  Future<void> seedSampleEvents() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;

    final existing = await _events.limit(1).get().timeout(_timeout);
    if (existing.docs.isNotEmpty) return;

    final batch = _db.batch();
    for (final event in sampleEvents) {
      batch.set(_events.doc(event.id), {
        ...seededEventMap(event, uid),
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit().timeout(_timeout);
  }

  @override
  String newEventId() => _events.doc().id;

  @override
  Future<CampusEvent> createEvent(CampusEvent draft) {
    return _write(() async {
      final user = _auth.currentUser;
      if (user == null) {
        throw const EventWriteFailure('Please log in again to create events.');
      }
      final host = (user.displayName ?? '').trim();
      final saved = _owned(
        draft,
        uid: user.uid,
        host: host.isEmpty ? (user.email ?? '') : host,
      );
      await _events.doc(saved.id).set({
        ...saved.toMap(),
        'createdAt': FieldValue.serverTimestamp(),
      });
      return saved;
    });
  }

  @override
  Future<void> updateEvent(CampusEvent event) {
    return _write(() {
      return _events.doc(event.id).update({
        'title': event.title,
        'description': event.description,
        'category': event.category,
        'location': event.location,
        'start': event.start,
        'end': event.end,
        'capacity': event.capacity,
        'imageUrl': event.imageUrl,
      });
    });
  }

  @override
  Future<void> cancelEvent(String eventId) {
    return _write(() => _events.doc(eventId).update({'isCancelled': true}));
  }

  @override
  Future<void> deleteEvent(String eventId) {
    return _write(() => _events.doc(eventId).delete());
  }

  // Turns timeouts and Firestore errors into one failure type with a message
  // the screen can show as it is.
  Future<T> _write<T>(Future<T> Function() action) async {
    try {
      return await action().timeout(_timeout);
    } on EventWriteFailure {
      rethrow;
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        throw const EventWriteFailure(
          'You are not allowed to change this event.',
        );
      }
      throw const EventWriteFailure(
        'Could not save the event. Please try again.',
      );
    } on Exception {
      throw const EventWriteFailure(
        'Could not reach the server. Check your connection and try again.',
      );
    }
  }
}

// Used by tests and when no EventService is provided above the feed. Writes
// change the shared sampleEvents list, so the feed shows them after a redraw.
class SampleEventService implements EventService {
  SampleEventService({this.uid = 'sample-user', this.host = 'You'});

  final String uid;
  final String host;

  @override
  Stream<List<CampusEvent>> streamEvents() async* {
    yield sampleEvents;
  }

  @override
  Stream<bool> watchOffline() => Stream.value(false);

  @override
  Future<void> seedSampleEvents() async {}

  @override
  String newEventId() => DateTime.now().microsecondsSinceEpoch.toString();

  @override
  Future<CampusEvent> createEvent(CampusEvent draft) async {
    final saved = _owned(draft, uid: uid, host: host);
    sampleEvents.insert(0, saved);
    return saved;
  }

  @override
  Future<void> updateEvent(CampusEvent event) async {
    final index = sampleEvents.indexWhere((e) => e.id == event.id);
    if (index != -1) sampleEvents[index] = event;
  }

  @override
  Future<void> cancelEvent(String eventId) async {
    final index = sampleEvents.indexWhere((e) => e.id == eventId);
    if (index != -1) {
      sampleEvents[index] = sampleEvents[index].copyWith(isCancelled: true);
    }
  }

  @override
  Future<void> deleteEvent(String eventId) async {
    sampleEvents.removeWhere((e) => e.id == eventId);
  }
}

// Builds a rules-compliant Firestore map for a seeded sample event.
Map<String, dynamic> seededEventMap(CampusEvent event, String uid) {
  return {
    ...event.toMap(),
    'createdBy': uid,
    'attendeeIds': [uid],
    'isCancelled': false,
  };
}

// The draft as the organizer's own event: they are its creator, its host and
// the first person going.
CampusEvent _owned(
  CampusEvent draft, {
  required String uid,
  required String host,
}) {
  return CampusEvent(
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
    host: host,
    isOrganizer: true,
    createdBy: uid,
    attendeeIds: [uid],
  );
}
