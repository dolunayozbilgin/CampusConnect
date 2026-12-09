import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../data/sample_events.dart';
import '../models/campus_event.dart';

// All event reads go through here, widgets never touch Firestore directly.
abstract class EventService {
  // Every event, sorted by start time. Emits again whenever Firestore changes.
  Stream<List<CampusEvent>> streamEvents();
}

class FirestoreEventService implements EventService {
  FirestoreEventService({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _db = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  @override
  Stream<List<CampusEvent>> streamEvents() {
    return _db.collection('events').orderBy('start').snapshots().map((query) {
      final uid = _auth.currentUser?.uid;
      return query.docs
          .map((doc) => CampusEvent.fromMap(doc.id, doc.data(), uid: uid))
          .toList();
    });
  }
}

// Used by tests and when no EventService is provided above the feed.
class SampleEventService implements EventService {
  @override
  Stream<List<CampusEvent>> streamEvents() async* {
    yield sampleEvents;
  }
}
