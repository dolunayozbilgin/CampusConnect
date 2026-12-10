import 'package:cloud_firestore/cloud_firestore.dart';

// One comment on an event, stored in Firestore at
// events/{eventId}/comments/{commentId}.
class EventComment {
  const EventComment({
    required this.id,
    required this.text,
    required this.authorId,
    required this.authorName,
    this.createdAt,
  });

  // Reads a comment document. Missing fields become empty values, so a broken
  // comment shows up blank instead of crashing the discussion.
  factory EventComment.fromMap(String id, Map<String, dynamic>? map) {
    final data = map ?? const <String, dynamic>{};
    final created = data['createdAt'];
    return EventComment(
      id: id,
      text: data['text'] is String ? data['text'] as String : '',
      authorId: data['authorId'] is String ? data['authorId'] as String : '',
      authorName: data['authorName'] is String
          ? data['authorName'] as String
          : '',
      createdAt: created is Timestamp
          ? created.toDate()
          : (created is DateTime ? created : null),
    );
  }

  final String id;
  final String text;
  // The uid of the student who wrote it. Only they can delete it.
  final String authorId;
  // Copied from the profile when posting, so the list needs no extra reads.
  final String authorName;
  // Null for a moment while a new comment waits for the server time.
  final DateTime? createdAt;

  // createdAt is filled in by the service with the server time.
  Map<String, dynamic> toMap() {
    return {'text': text, 'authorId': authorId, 'authorName': authorName};
  }

  bool isBy(String? uid) => uid != null && uid.isNotEmpty && authorId == uid;
}
