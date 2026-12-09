import 'dart:async';

import 'package:campusconnect/data/sample_events.dart';
import 'package:campusconnect/models/event_comment.dart';
import 'package:campusconnect/screens/discussion_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_auth_service.dart';
import 'support/fake_comment_service.dart';
import 'support/fake_profile_service.dart';

final _event = sampleEvents.first;

const _theirs = EventComment(
  id: 'c1',
  text: 'Is this suitable for beginners?',
  authorId: 'someone-else',
  authorName: 'Emre Aksoy',
);

const _mine = EventComment(
  id: 'c2',
  text: 'See you there!',
  authorId: 'test-uid',
  authorName: 'Deniz Yılmaz',
);

Widget _app(FakeCommentService comments) {
  return authTestApp(
    home: DiscussionScreen(event: _event),
    service: FakeAuthService(signedInUser: testUser),
    profileService: FakeProfileService.withTestProfile(),
    commentService: comments,
  );
}

FakeCommentService _withComments(List<EventComment> list) {
  return FakeCommentService(comments: {_event.id: list});
}

void main() {
  testWidgets('shows a loading indicator, then the comments', (tester) async {
    final comments = _withComments([_theirs])..holdLoad = Completer<void>();
    await tester.pumpWidget(_app(comments));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    comments.holdLoad!.complete();
    await tester.pumpAndSettle();
    expect(find.text('Is this suitable for beginners?'), findsOneWidget);
    expect(find.textContaining('1 comment'), findsOneWidget);
  });

  testWidgets('an event without comments shows the empty message', (
    tester,
  ) async {
    await tester.pumpWidget(_app(FakeCommentService()));
    await tester.pumpAndSettle();

    expect(
      find.text('No comments yet. Start the conversation.'),
      findsOneWidget,
    );
  });

  testWidgets('a failed load shows an error and can try again', (tester) async {
    final comments = _withComments([_theirs])..loadError = Exception('x');
    await tester.pumpWidget(_app(comments));
    await tester.pumpAndSettle();

    expect(find.textContaining('Could not load comments'), findsOneWidget);

    comments.loadError = null;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Is this suitable for beginners?'), findsOneWidget);
  });

  testWidgets('posting saves the comment under the signed-in user', (
    tester,
  ) async {
    final comments = FakeCommentService();
    await tester.pumpWidget(_app(comments));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '  Bring a camera!  ');
    await tester.pump();
    await tester.tap(find.text('Post comment'));
    await tester.pumpAndSettle();

    expect(comments.lastAuthorId, 'test-uid');
    // The name comes from the users document, not the account.
    expect(comments.lastAuthorName, 'Deniz Yılmaz');
    expect(find.text('Bring a camera!'), findsOneWidget);
    expect(find.text('Comment posted'), findsOneWidget);
    expect(find.textContaining('1 comment'), findsOneWidget);
  });

  testWidgets('the post button stays off for an empty comment', (tester) async {
    final comments = FakeCommentService();
    await tester.pumpWidget(_app(comments));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '   ');
    await tester.pump();
    await tester.tap(find.text('Post comment'));
    await tester.pumpAndSettle();

    expect(comments.lastAuthorId, isNull);
  });

  testWidgets('a failed post shows a message and keeps the text', (
    tester,
  ) async {
    final comments = FakeCommentService()..writeError = Exception('offline');
    await tester.pumpWidget(_app(comments));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Hello');
    await tester.pump();
    await tester.tap(find.text('Post comment'));
    await tester.pumpAndSettle();

    expect(
      find.text('Could not post your comment. Try again.'),
      findsOneWidget,
    );
    expect(find.text('Hello'), findsOneWidget);
  });

  testWidgets('only your own comments can be deleted', (tester) async {
    final comments = _withComments([_theirs, _mine]);
    await tester.pumpWidget(_app(comments));
    await tester.pumpAndSettle();

    expect(find.text('Delete'), findsOneWidget);

    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Delete your comment?'), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Delete'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('See you there!'), findsNothing);
    expect(find.text('Is this suitable for beginners?'), findsOneWidget);
    expect(find.text('Comment deleted'), findsOneWidget);
    expect(comments.comments[_event.id]!.map((c) => c.id), ['c1']);
  });
}
