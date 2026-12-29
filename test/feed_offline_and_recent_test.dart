import 'dart:io';

import 'package:campusconnect/screens/event_feed_screen.dart';
import 'package:campusconnect/services/event_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_event_service.dart';
import 'support/quiet_http.dart';

// Before every sample event, so none of them is hidden as ended.
DateTime _december15() => DateTime(2026, 12, 15);

Widget _feed({EventService? service}) {
  return Provider<EventService?>.value(
    value: service,
    child: const MaterialApp(home: EventFeedScreen(now: _december15)),
  );
}

Future<void> _bigScreen(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1200, 2400);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
}

void main() {
  setUpAll(() {
    HttpOverrides.global = QuietHttpOverrides();
  });

  testWidgets('shows the offline banner when events come from the cache',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await _bigScreen(tester);

    await tester.pumpWidget(_feed(service: FakeEventService(offline: true)));
    await tester.pump();
    await tester.pump();

    expect(find.text("You're offline. Events may be out of date."),
        findsOneWidget);
  });

  testWidgets('no offline banner when events come from the server',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await _bigScreen(tester);

    await tester.pumpWidget(_feed());
    await tester.pump();
    await tester.pump();

    expect(find.text("You're offline. Events may be out of date."),
        findsNothing);
    expect(find.text('Campus Film Night'), findsOneWidget);
  });

  testWidgets('tapping a recent search runs it again', (tester) async {
    SharedPreferences.setMockInitialValues({
      'recent_searches': ['film', 'yoga'],
    });
    await _bigScreen(tester);

    await tester.pumpWidget(_feed());
    await tester.pump();
    await tester.pump();

    expect(find.widgetWithText(ActionChip, 'film'), findsOneWidget);
    expect(find.widgetWithText(ActionChip, 'yoga'), findsOneWidget);

    await tester.tap(find.widgetWithText(ActionChip, 'film'));
    await tester.pump();
    await tester.pump();

    expect(find.text('Campus Film Night'), findsOneWidget);
    expect(find.text('Campus 5K'), findsNothing);
  });

  testWidgets('a submitted search is saved on the phone', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await _bigScreen(tester);

    await tester.pumpWidget(_feed());
    await tester.pump();

    await tester.enterText(find.byType(TextField), 'walk');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();
    await tester.pump();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('recent_searches'), ['walk']);
  });
}
