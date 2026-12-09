import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../data/sample_events.dart';
import '../models/campus_event.dart';

// All event reads go through here, widgets never touch Firestore directly.
abstract class EventService {
  // Every event, sorted by start time. Emits again whenever Firestore changes.
  Stream<List<CampusEvent>> streamEvents();

  // Puts the sample events into an empty data source (used while developing).
  Future<void> seedSampleEvents();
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

  // Fills an empty 'events' collection with the sample events, so the feed
  // has something to show on a fresh Firebase project.
  @override
  Future<void> seedSampleEvents() async {
    final existing = await _db.collection('events').limit(1).get();
    if (existing.docs.isNotEmpty) return;

    final batch = _db.batch();
    for (final event in sampleEvents) {
      batch.set(_db.collection('events').doc(event.id), {
        ...event.toMap(),
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
  }
}

// Used by tests and when no EventService is provided above the feed.
class SampleEventService implements EventService {
  @override
  Stream<List<CampusEvent>> streamEvents() async* {
    yield sampleEvents;
  }

  @override
  Future<void> seedSampleEvents() async {}
}
