import 'dart:async';

import '../data/sample_events.dart';
import '../models/campus_event.dart';

// All event reads go through here, widgets never touch the data source.
// For now it serves the sample events; once the Firebase setup is merged this
// will read the 'events' collection from Firestore instead.
class EventService {
  Stream<List<CampusEvent>> streamEvents() async* {
    await Future.delayed(const Duration(milliseconds: 300));
    yield List.of(sampleEvents);
  }
}
