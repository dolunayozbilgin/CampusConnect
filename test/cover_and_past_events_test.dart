import 'dart:io';

import 'package:campusconnect/screens/create_event_screen.dart';
import 'package:campusconnect/screens/event_feed_screen.dart';
import 'package:campusconnect/widgets/event_cover.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/quiet_http.dart';

// A real 1x1 PNG as a data URL, like a cover photo picked on the phone.
const _pickedPhoto =
    'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=';

// After the two Dec 16 events and the Dec 17 one have ended, before the rest.
DateTime _december18() => DateTime(2026, 12, 18);

void main() {
  setUpAll(() {
    HttpOverrides.global = QuietHttpOverrides();
  });

  group('Event feed', () {
    testWidgets('hides events that already ended', (tester) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        const MaterialApp(home: EventFeedScreen(now: _december18)),
      );
      await tester.pump();

      expect(find.text('Campus 5K'), findsOneWidget);
      expect(find.text('Campus Film Night'), findsNothing);
      expect(find.text('Photography Walk'), findsNothing);
      expect(find.text('Midterm Study Group'), findsNothing);
    });
  });

  group('EventCover', () {
    testWidgets('shows a picked photo from its data URL', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: EventCover(url: _pickedPhoto)),
      );

      final image = tester.widget<Image>(find.byType(Image));
      expect(image.image, isA<MemoryImage>());
    });

    testWidgets('shows the placeholder for a broken data URL', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: EventCover(url: 'data:image/jpeg;base64,@@')),
      );

      expect(find.byType(Image), findsNothing);
      expect(find.byIcon(Icons.photo_camera_outlined), findsOneWidget);
    });
  });

  group('defaultCoverFor', () {
    test('gives each category its own photo', () {
      final covers = {
        for (final category in [
          'Arts',
          'Social',
          'Sports',
          'Academic',
          'Volunteering',
        ])
          defaultCoverFor(category),
      };

      expect(covers, hasLength(5));
      expect(covers.every((url) => url.startsWith('https://')), isTrue);
    });

    test('falls back to the Social photo for an unknown category', () {
      expect(defaultCoverFor(null), defaultCoverFor('Social'));
      expect(defaultCoverFor('Gaming'), defaultCoverFor('Social'));
    });
  });
}
