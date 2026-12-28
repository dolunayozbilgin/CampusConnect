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
  StreamSubscription<bool>? _offlineSubscription;

  List<CampusEvent> events = [];
  bool isLoading = true;
  String? error;
  // True when the list may be out of date because it came from the cache.
  bool isOffline = false;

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

    _offlineSubscription?.cancel();
    _offlineSubscription = _service.watchOffline().listen(
      (offline) {
        isOffline = offline;
        notifyListeners();
      },
      onError: (Object e) {
        // The banner is only extra information, the feed keeps working.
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
    _offlineSubscription?.cancel();
    super.dispose();
  }
}
