import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/event_comment.dart';

// Everything the app needs for event discussions. Screens and providers depend
// on this class, not on Firestore, so tests can swap in a fake.
abstract class CommentService {
  // The comments of one event, oldest first, again every time one is added
  // or deleted by anyone.
  Stream<List<EventComment>> watchComments(String eventId);

  Future<void> addComment(
    String eventId, {
    required String text,
    required String authorId,
    required String authorName,
  });

  Future<void> deleteComment(String eventId, String commentId);
}

class FirestoreCommentService implements CommentService {
  FirestoreCommentService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  // Writes wait for the server; give up after this so a bad connection shows
  // an error instead of a spinner that never ends.
  static const _timeout = Duration(seconds: 10);

  CollectionReference<Map<String, dynamic>> _comments(String eventId) {
    return _firestore
        .collection('events')
        .doc(eventId)
        .collection('comments');
  }

  @override
  Stream<List<EventComment>> watchComments(String eventId) {
    return _comments(eventId).orderBy('createdAt').snapshots().map((snapshot) {
      return snapshot.docs.map((doc) {
        // A new comment has no server time for a moment. "estimate" fills in
        // the local time instead of null, so it shows up right away.
        final data = doc.data(
          serverTimestampBehavior: ServerTimestampBehavior.estimate,
        );
        return EventComment.fromMap(doc.id, data);
      }).toList();
    });
  }

  @override
  Future<void> addComment(
    String eventId, {
    required String text,
    required String authorId,
    required String authorName,
  }) {
    final comment = EventComment(
      id: '',
      text: text.trim(),
      authorId: authorId,
      authorName: authorName,
    );
    return _comments(eventId)
        .add({...comment.toMap(), 'createdAt': FieldValue.serverTimestamp()})
        .timeout(_timeout);
  }

  @override
  Future<void> deleteComment(String eventId, String commentId) {
    return _comments(eventId).doc(commentId).delete().timeout(_timeout);
  }
}
