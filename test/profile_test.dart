import 'package:campusconnect/data/sample_profile.dart';
import 'package:campusconnect/screens/login_screen.dart';
import 'package:campusconnect/screens/profile_screen.dart';
import 'package:campusconnect/services/auth_failure.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_auth_service.dart';

Widget _app({FakeAuthService? service}) {
  return authTestApp(
    home: const Scaffold(body: ProfileScreen()),
    service: service ?? FakeAuthService(signedInUser: testUser),
  );
}

Future<void> _openEdit(WidgetTester tester) async {
  await tester.pumpWidget(_app());
  await tester.tap(find.text('Edit profile'));
  await tester.pumpAndSettle();
}

void _useSmallPhone(WidgetTester tester) {
  tester.view.physicalSize = const Size(320, 568);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  // Saving an edit changes the shared profile, so start each test fresh.
  tearDown(() => currentProfile = sampleProfile);

  testWidgets('profile shows the placeholder user', (tester) async {
    await tester.pumpWidget(_app());

    expect(find.text('Alp Gül'), findsOneWidget);
    expect(find.text('Engineering · Year 2'), findsOneWidget);
    expect(find.text('About me'), findsOneWidget);
    expect(find.text('Technology'), findsOneWidget);
  });

  testWidgets('profile fits a small phone without overflow', (tester) async {
    _useSmallPhone(tester);
    await tester.pumpWidget(_app());

    expect(tester.takeException(), isNull);
  });

  testWidgets('edit profile fits a small phone without overflow', (
    tester,
  ) async {
    _useSmallPhone(tester);
    await _openEdit(tester);

    expect(find.text('Edit Profile'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('edit profile shows an error for an empty name', (tester) async {
    await _openEdit(tester);

    await tester.enterText(find.byType(TextFormField).first, '');
    await tester.tap(find.text('Save profile'));
    await tester.pump();

    expect(find.text('Enter your full name'), findsOneWidget);
    expect(find.text('Profile updated'), findsNothing);
  });

  testWidgets('edit profile needs at least one interest', (tester) async {
    await _openEdit(tester);

    for (final interest in ['Technology', 'Sports', 'Board games']) {
      await tester.ensureVisible(find.text(interest));
      await tester.tap(find.text(interest));
      await tester.pump();
    }
    expect(find.text('0 selected'), findsOneWidget);

    await tester.tap(find.text('Save profile'));
    await tester.pump();

    expect(find.text('Select at least one interest'), findsOneWidget);
    expect(find.text('Profile updated'), findsNothing);
  });

  testWidgets('saving a valid edit updates the profile', (tester) async {
    await _openEdit(tester);

    await tester.enterText(find.byType(TextFormField).first, 'Deniz Yılmaz');
    await tester.tap(find.text('Save profile'));
    await tester.pumpAndSettle();
    expect(find.text('Profile updated'), findsOneWidget);

    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text('Deniz Yılmaz'), findsOneWidget);
  });

  testWidgets('cancel with changes asks before discarding', (tester) async {
    await _openEdit(tester);

    await tester.enterText(find.byType(TextFormField).first, 'Someone Else');
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);

    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(find.text('Alp Gül'), findsOneWidget);
    expect(find.text('Someone Else'), findsNothing);
  });

  testWidgets('log out asks first and then opens Login', (tester) async {
    final service = FakeAuthService(signedInUser: testUser);
    await tester.pumpWidget(_app(service: service));

    final logOut = find.text('Log out');
    await tester.ensureVisible(logOut);
    await tester.tap(logOut);
    await tester.pumpAndSettle();
    expect(find.text('Log out?'), findsOneWidget);
    expect(service.signOutCalls, 0);

    await tester.tap(find.widgetWithText(TextButton, 'Log out'));
    await tester.pumpAndSettle();
    expect(service.signOutCalls, 1);
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('after log out Back cannot return to the app', (tester) async {
    await tester.pumpWidget(_app());

    final logOut = find.text('Log out');
    await tester.ensureVisible(logOut);
    await tester.tap(logOut);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Log out'));
    await tester.pumpAndSettle();

    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    expect(navigator.canPop(), isFalse);
    expect(find.byType(ProfileScreen), findsNothing);
  });

  testWidgets('cancelling the log out dialog keeps the user signed in', (
    tester,
  ) async {
    final service = FakeAuthService(signedInUser: testUser);
    await tester.pumpWidget(_app(service: service));

    final logOut = find.text('Log out');
    await tester.ensureVisible(logOut);
    await tester.tap(logOut);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(service.signOutCalls, 0);
    expect(find.byType(LoginScreen), findsNothing);
  });

  testWidgets('a failed log out shows a message and stays on the profile', (
    tester,
  ) async {
    final service = FakeAuthService(
      signedInUser: testUser,
      signOutFailure: AuthFailure.fromCode('network-request-failed'),
    );
    await tester.pumpWidget(_app(service: service));

    final logOut = find.text('Log out');
    await tester.ensureVisible(logOut);
    await tester.tap(logOut);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Log out'));
    await tester.pumpAndSettle();

    expect(find.textContaining('No internet connection'), findsOneWidget);
    expect(find.byType(ProfileScreen), findsOneWidget);
    expect(find.byType(LoginScreen), findsNothing);
  });
}
