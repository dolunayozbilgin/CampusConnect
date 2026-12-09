import 'package:cloud_firestore/cloud_firestore.dart';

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
