import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/user_profile.dart';

// Who is going to an event. Attendees reads this instead of Firestore, so
// tests can swap in a fake.
abstract class AttendeeService {
  // The profiles of everyone in events/{eventId}.attendeeIds, in the order
  // they joined. Emits again whenever someone joins or leaves.
  Stream<List<UserProfile>> watchAttendees(String eventId);
}

class FirestoreAttendeeService implements AttendeeService {
  FirestoreAttendeeService({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  // Without a limit a bad connection would keep the screen loading forever.
  static const _timeout = Duration(seconds: 10);

  // Firestore accepts at most 30 values in one whereIn query.
  static const _batchSize = 30;

  @override
  Stream<List<UserProfile>> watchAttendees(String eventId) {
    return _db.collection('events').doc(eventId).snapshots().asyncMap((doc) {
      final ids = (doc.data()?['attendeeIds'] as List? ?? const [])
          .whereType<String>()
          .toList();
      return _profiles(ids).timeout(_timeout);
    });
  }

  Future<List<UserProfile>> _profiles(List<String> ids) async {
    final found = <String, UserProfile>{};
    for (var i = 0; i < ids.length; i += _batchSize) {
      final batch = ids.sublist(i, min(i + _batchSize, ids.length));
      final query = await _db
          .collection('users')
          .where(FieldPath.documentId, whereIn: batch)
          .get();
      for (final doc in query.docs) {
        found[doc.id] = UserProfile.fromMap(doc.id, doc.data());
      }
    }
    // An account made before profiles were saved has no users document.
    // It still counts as going, so it is shown with an empty profile.
    return [for (final id in ids) found[id] ?? UserProfile.fromMap(id, null)];
  }
}
