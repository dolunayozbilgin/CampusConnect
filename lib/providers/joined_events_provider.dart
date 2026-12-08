import 'package:flutter/foundation.dart';

import '../data/sample_events.dart';
import '../models/campus_event.dart';

class JoinedEventsProvider extends ChangeNotifier {
  // Placeholder until joined events come from Firestore.
  final List<CampusEvent> _events = sampleEvents
      .where((event) => event.initials.contains('EA'))
      .toList();

  List<CampusEvent> get events => List.unmodifiable(_events);

  bool isJoined(CampusEvent event) {
    return _events.any((e) => e.id == event.id);
  }

  void join(CampusEvent event, {int? index}) {
    if (isJoined(event)) return;
    if (index != null && index <= _events.length) {
      _events.insert(index, event);
    } else {
      _events.add(event);
    }
    notifyListeners();
  }

  void leave(CampusEvent event) {
    _events.removeWhere((e) => e.id == event.id);
    notifyListeners();
  }
}
