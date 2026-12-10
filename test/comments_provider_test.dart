import 'package:campusconnect/models/event_comment.dart';
import 'package:campusconnect/providers/comments_provider.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_comment_service.dart';

void main() {
  test('starts loading, then follows adds and deletes', () async {
    final service = FakeCommentService();
    final provider = CommentsProvider(service, 'event-1');
    addTearDown(provider.dispose);

    expect(provider.isLoading, isTrue);
    await pumpEventQueue();
    expect(provider.isLoading, isFalse);
    expect(provider.comments, isEmpty);

    await provider.add(text: 'Hi', authorId: 'u1', authorName: 'Alp');
    await pumpEventQueue();
    expect(provider.comments.single.text, 'Hi');

    await provider.delete(provider.comments.single);
    await pumpEventQueue();
    expect(provider.comments, isEmpty);
  });

  test('a load error becomes a message instead of a crash', () async {
    final service = FakeCommentService()..loadError = Exception('offline');
    final provider = CommentsProvider(service, 'event-1');
    addTearDown(provider.dispose);

    await pumpEventQueue();
    expect(provider.isLoading, isFalse);
    expect(provider.error, isNotNull);
    expect(provider.comments, isEmpty);
  });

  test('comments of other events are not mixed in', () async {
    final service = FakeCommentService(
      comments: {
        'event-2': [
          const EventComment(
            id: 'x',
            text: 'Other event',
            authorId: 'u2',
            authorName: 'Emre',
          ),
        ],
      },
    );
    final provider = CommentsProvider(service, 'event-1');
    addTearDown(provider.dispose);

    await pumpEventQueue();
    expect(provider.comments, isEmpty);
  });
}
