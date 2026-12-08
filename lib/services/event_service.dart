import '../data/sample_events.dart';
import '../models/campus_event.dart';

// All event reads go through here, widgets never touch the data source.
// For now it serves the sample events; once the Firebase setup is merged this
// will read the 'events' collection from Firestore instead.
class EventService {
  Stream<List<CampusEvent>> streamEvents() async* {
    // Same list object, so events added by Create Event show up after a redraw.
    yield sampleEvents;
  }
}
