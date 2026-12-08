import 'dart:io';

import 'package:campusconnect/screens/auth_gate.dart';
import 'package:campusconnect/screens/event_feed_screen.dart';
import 'package:campusconnect/screens/login_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_auth_service.dart';
import 'support/quiet_http.dart';

void main() {
  setUpAll(() {
    HttpOverrides.global = QuietHttpOverrides();
  });

  testWidgets('shows a loading indicator until the session is known', (
    tester,
  ) async {
    await tester.pumpWidget(authTestApp(home: const AuthGate()));

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(LoginScreen), findsNothing);
    expect(find.byType(EventFeedScreen), findsNothing);

    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('a signed-out user sees Login', (tester) async {
    await tester.pumpWidget(authTestApp(home: const AuthGate()));
    await tester.pump();

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(EventFeedScreen), findsNothing);
  });

  testWidgets('a restored session goes straight to the feed', (tester) async {
    final service = FakeAuthService(signedInUser: testUser);
    await tester.pumpWidget(
      authTestApp(home: const AuthGate(), service: service),
    );
    await tester.pump();

    expect(find.byType(EventFeedScreen), findsOneWidget);
    expect(find.byType(LoginScreen), findsNothing);
  });

  testWidgets('signing out brings Login back with no way back to the feed', (
    tester,
  ) async {
    final service = FakeAuthService(signedInUser: testUser);
    await tester.pumpWidget(
      authTestApp(home: const AuthGate(), service: service),
    );
    await tester.pump();
    expect(find.byType(EventFeedScreen), findsOneWidget);

    await service.signOut();
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(EventFeedScreen), findsNothing);
  });
}
