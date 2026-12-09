import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/campus_event.dart';

// A join or leave problem, already worded for the person using the app.
class AttendanceFailure implements Exception {
  const AttendanceFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

// Joining and leaving events. Screens and providers depend on this class,
// not on Firestore, so tests can swap in a fake.
abstract class AttendanceService {
  // The events this user has joined, sorted by date. Emits again whenever
  // one of them changes in Firestore.
  Stream<List<CampusEvent>> joinedEvents(String uid);

  // One event, live, so Event Details can show the current going count.
  // Emits null while the event is not in Firestore.
  Stream<CampusEvent?> eventUpdates(String eventId, String uid);

  // These throw an AttendanceFailure with a message that is ready to show.
  Future<void> join({required String eventId, required String uid});

  Future<void> leave({required String eventId, required String uid});
}

class FirestoreAttendanceService implements AttendanceService {
  FirestoreAttendanceService({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _event(String eventId) {
    return _db.collection('events').doc(eventId);
  }

  @override
  Stream<List<CampusEvent>> joinedEvents(String uid) {
    return _db
        .collection('events')
        .where('attendeeIds', arrayContains: uid)
        .snapshots()
        .map((query) {
          final events = query.docs
              .map((doc) => CampusEvent.fromMap(doc.id, doc.data(), uid: uid))
              .toList();
          // Sorted here instead of with orderBy, because orderBy together
          // with arrayContains would need an extra Firestore index.
          events.sort((a, b) => a.start.compareTo(b.start));
          return events;
        });
  }

  @override
  Stream<CampusEvent?> eventUpdates(String eventId, String uid) {
    return _event(eventId).snapshots().map((doc) {
      final data = doc.data();
      if (data == null) return null;
      return CampusEvent.fromMap(doc.id, data, uid: uid);
    });
  }

  @override
  Future<void> join({required String eventId, required String uid}) async {
    try {
      // A transaction reads the latest attendee list and writes in one step,
      // so two students cannot both take the last spot at the same time.
      await _db.runTransaction((transaction) async {
        final snapshot = await transaction.get(_event(eventId));
        final data = snapshot.data();
        if (data == null) {
          throw const AttendanceFailure('This event no longer exists.');
        }
        if (data['isCancelled'] == true) {
          throw const AttendanceFailure('This event was cancelled.');
        }

        final attendees = List<String>.from(data['attendeeIds'] ?? []);
        if (attendees.contains(uid)) return; // Already joined.

        final capacity = (data['capacity'] as num?)?.toInt() ?? 0;
        if (attendees.length >= capacity) {
          throw const AttendanceFailure('Sorry, this event is already full.');
        }

        // arrayUnion adds the uid only if it is not in the list yet.
        transaction.update(_event(eventId), {
          'attendeeIds': FieldValue.arrayUnion([uid]),
        });
      });
    } on AttendanceFailure {
      rethrow;
    } on FirebaseException {
      throw const AttendanceFailure(
        'Could not join the event. Check your connection and try again.',
      );
    }
  }

  @override
  Future<void> leave({required String eventId, required String uid}) async {
    try {
      // arrayRemove takes out every copy of the uid. Leaving never needs a
      // capacity check, so a plain update is enough.
      await _event(eventId).update({
        'attendeeIds': FieldValue.arrayRemove([uid]),
      });
    } on FirebaseException {
      throw const AttendanceFailure(
        'Could not leave the event. Check your connection and try again.',
      );
    }
  }
}
