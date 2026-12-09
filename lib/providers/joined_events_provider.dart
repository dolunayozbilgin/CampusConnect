import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/campus_event.dart';
import '../services/attendance_service.dart';
import 'auth_provider.dart';

// The events the signed-in student has joined, shared by Event Details and
// My Events. The list comes from Firestore, so it is the same on every device
// and changes as soon as the user joins or leaves.
class JoinedEventsProvider extends ChangeNotifier {
  JoinedEventsProvider(this._auth, this._service) {
    // Follow the signed-in user: load their events after login and clear
    // the list after logout, so the next account never sees the old one.
    _auth.addListener(_onUserChanged);
    _onUserChanged();
  }

  final AuthProvider _auth;
  final AttendanceService _service;
  StreamSubscription<List<CampusEvent>>? _subscription;

  String? _uid;
  List<CampusEvent> _events = [];
  bool _loading = false;
  String? _error;

  List<CampusEvent> get events => List.unmodifiable(_events);
  bool get isLoading => _loading;
  String? get error => _error;

  bool isJoined(CampusEvent event) {
    return _events.any((e) => e.id == event.id);
  }

  // The live version of one event, for the going count on Event Details.
  Stream<CampusEvent?> eventUpdates(CampusEvent event) {
    final uid = _uid;
    if (uid == null) return const Stream.empty();
    return _service.eventUpdates(event.id, uid);
  }

  // Both throw an AttendanceFailure, so the screen can show the message.
  // There is no need to change the list here: Firestore sends the new list
  // through the stream right after the write.
  Future<void> join(CampusEvent event) async {
    final uid = _uid;
    if (uid == null) return;
    await _service.join(eventId: event.id, uid: uid);
  }

  Future<void> leave(CampusEvent event) async {
    final uid = _uid;
    if (uid == null) return;
    await _service.leave(eventId: event.id, uid: uid);
  }

  // Starts listening again after a loading error, e.g. once the connection
  // is back. Forgetting the uid makes _onUserChanged subscribe from scratch.
  void retry() {
    _uid = null;
    _onUserChanged();
  }

  void _onUserChanged() {
    final uid = _auth.user?.uid;
    if (uid == _uid) return;
    _uid = uid;

    _subscription?.cancel();
    _events = [];
    _error = null;
    _loading = uid != null;

    if (uid != null) {
      _subscription = _service
          .joinedEvents(uid)
          .listen(
            (events) {
              _events = events;
              _loading = false;
              _error = null;
              notifyListeners();
            },
            onError: (Object _) {
              _loading = false;
              _error = 'Could not load your events. Please try again.';
              notifyListeners();
            },
          );
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _auth.removeListener(_onUserChanged);
    _subscription?.cancel();
    super.dispose();
  }
}
