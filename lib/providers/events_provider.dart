import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/campus_event.dart';
import '../services/event_service.dart';

class EventsProvider extends ChangeNotifier {
  EventsProvider({EventService? service})
    : _service = service ?? SampleEventService() {
    _listen();
    _seedIfEmpty();
  }

  final EventService _service;
  StreamSubscription<List<CampusEvent>>? _subscription;

  List<CampusEvent> events = [];
  bool isLoading = true;
  String? error;

  void _listen() {
    _subscription?.cancel();
    _subscription = _service.streamEvents().listen(
      (list) {
        events = list;
        isLoading = false;
        error = null;
        notifyListeners();
      },
      onError: (e) {
        isLoading = false;
        error = 'Could not load events. Please try again.';
        notifyListeners();
      },
    );
  }

  // The feed only opens after sign in, so Firestore rules allow this write.
  Future<void> _seedIfEmpty() async {
    if (!kDebugMode) return;
    try {
      await _service.seedSampleEvents();
    } catch (e) {
      // Seeding is only for development. The feed still works without it.
    }
  }

  void retry() {
    isLoading = true;
    error = null;
    notifyListeners();
    _listen();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
