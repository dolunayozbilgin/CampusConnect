import 'package:campusconnect/models/event_comment.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('fromMap reads a comment document', () {
    final comment = EventComment.fromMap('c1', {
      'text': 'Is this for beginners?',
      'authorId': 'uid-1',
      'authorName': 'Emre Aksoy',
      'createdAt': Timestamp.fromDate(DateTime(2026, 12, 5, 10, 30)),
    });

    expect(comment.id, 'c1');
    expect(comment.text, 'Is this for beginners?');
    expect(comment.authorName, 'Emre Aksoy');
    expect(comment.createdAt, DateTime(2026, 12, 5, 10, 30));
  });

  test('missing fields and a pending server time do not crash', () {
    final comment = EventComment.fromMap('c2', {'text': 5, 'createdAt': null});

    expect(comment.text, '');
    expect(comment.authorId, '');
    expect(comment.createdAt, isNull);
    expect(EventComment.fromMap('c3', null).authorName, '');
  });

  test('isBy matches only the author', () {
    const comment = EventComment(
      id: 'c4',
      text: 'Hi',
      authorId: 'uid-1',
      authorName: 'Deniz',
    );

    expect(comment.isBy('uid-1'), isTrue);
    expect(comment.isBy('uid-2'), isFalse);
    expect(comment.isBy(null), isFalse);
    expect(comment.toMap(), {
      'text': 'Hi',
      'authorId': 'uid-1',
      'authorName': 'Deniz',
    });
  });
}
