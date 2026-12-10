import 'dart:async';

import 'package:campusconnect/models/event_comment.dart';
import 'package:campusconnect/services/comment_service.dart';

// A CommentService that keeps comments in memory instead of Firestore.
class FakeCommentService implements CommentService {
  FakeCommentService({
    Map<String, List<EventComment>>? comments,
    this.loadError,
  }) : comments = {
         for (final entry in (comments ?? {}).entries)
           entry.key: [...entry.value],
       };

  final Map<String, List<EventComment>> comments;
  final _changes = StreamController<String>.broadcast();
  int _nextId = 0;

  // When set, loading fails with this error.
  Object? loadError;

  // When set, addComment and deleteComment throw this.
  Exception? writeError;

  // When set, loading waits for it, so a test can see the loading state.
  Completer<void>? holdLoad;

  // What the screen sent, so tests can check the stored fields.
  String? lastAuthorId;
  String? lastAuthorName;

  List<EventComment> _list(String eventId) =>
      comments.putIfAbsent(eventId, () => []);

  @override
  Stream<List<EventComment>> watchComments(String eventId) async* {
    await holdLoad?.future;
    final error = loadError;
    if (error != null) throw error;
    yield List.of(_list(eventId));
    yield* _changes.stream
        .where((id) => id == eventId)
        .map((id) => List.of(_list(id)));
  }

  @override
  Future<void> addComment(
    String eventId, {
    required String text,
    required String authorId,
    required String authorName,
  }) async {
    final error = writeError;
    if (error != null) throw error;
    lastAuthorId = authorId;
    lastAuthorName = authorName;
    _list(eventId).add(
      EventComment(
        id: 'new-${_nextId++}',
        text: text.trim(),
        authorId: authorId,
        authorName: authorName,
        createdAt: DateTime(2026, 12, 9, 12),
      ),
    );
    _changes.add(eventId);
  }

  @override
  Future<void> deleteComment(String eventId, String commentId) async {
    final error = writeError;
    if (error != null) throw error;
    _list(eventId).removeWhere((comment) => comment.id == commentId);
    _changes.add(eventId);
  }
}
