import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/event_comment.dart';
import '../services/comment_service.dart';

// The live comment list of one event. The Discussion screen creates one while
// it is open. Every add or delete, by anyone, arrives through the stream, so
// the list and its count update without a manual refresh.
class CommentsProvider extends ChangeNotifier {
  CommentsProvider(this._service, this.eventId) {
    _listen();
  }

  final CommentService _service;
  final String eventId;
  StreamSubscription<List<EventComment>>? _subscription;

  List<EventComment> _comments = const [];
  bool _loading = true;
  String? _error;

  List<EventComment> get comments => _comments;
  bool get isLoading => _loading;
  // A message ready to show when the comments could not be loaded.
  String? get error => _error;

  void retry() {
    _listen();
    notifyListeners();
  }

  void _listen() {
    _subscription?.cancel();
    _loading = true;
    _error = null;
    _subscription = _service
        .watchComments(eventId)
        .listen(
          (comments) {
            _comments = comments;
            _loading = false;
            _error = null;
            notifyListeners();
          },
          onError: (Object _) {
            _loading = false;
            _error = 'Could not load comments. Check your connection.';
            notifyListeners();
          },
        );
  }

  // Both throw if Firestore fails or is too slow, so the screen can show a
  // message. On success the stream above delivers the new list.
  Future<void> add({
    required String text,
    required String authorId,
    required String authorName,
  }) {
    return _service.addComment(
      eventId,
      text: text,
      authorId: authorId,
      authorName: authorName,
    );
  }

  Future<void> delete(EventComment comment) {
    return _service.deleteComment(eventId, comment.id);
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
