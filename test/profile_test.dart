import 'dart:async';

import 'package:campusconnect/screens/login_screen.dart';
import 'package:campusconnect/screens/profile_screen.dart';
import 'package:campusconnect/services/auth_failure.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_auth_service.dart';
import 'support/fake_profile_service.dart';

Widget _app({FakeAuthService? service, FakeProfileService? profiles}) {
  return authTestApp(
    home: const Scaffold(body: ProfileScreen()),
    service: service ?? FakeAuthService(signedInUser: testUser),
    profileService: profiles ?? FakeProfileService.withTestProfile(),
  );
}

Future<void> _openEdit(
  WidgetTester tester, {
  FakeProfileService? profiles,
}) async {
  await tester.pumpWidget(_app(profiles: profiles));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Edit profile'));
  await tester.pumpAndSettle();
}

void _useSmallPhone(WidgetTester tester) {
  tester.view.physicalSize = const Size(320, 568);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('profile shows the signed-in user from the service', (
    tester,
  ) async {
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    expect(find.text('Deniz Yılmaz'), findsOneWidget);
    expect(find.text('Engineering · Year 2'), findsOneWidget);
    expect(find.text('About me'), findsOneWidget);
    expect(find.text('Technology'), findsOneWidget);
  });

  testWidgets('profile shows a loading indicator while loading', (
    tester,
  ) async {
    final profiles = FakeProfileService.withTestProfile()
      ..holdLoad = Completer<void>();
    await tester.pumpWidget(_app(profiles: profiles));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Deniz Yılmaz'), findsNothing);

    profiles.holdLoad!.complete();
    await tester.pumpAndSettle();
    expect(find.text('Deniz Yılmaz'), findsOneWidget);
  });

  testWidgets('a missing users document shows the empty state', (tester) async {
    await tester.pumpWidget(_app(profiles: FakeProfileService()));
    await tester.pumpAndSettle();

    expect(find.text('Your profile is not set up yet.'), findsOneWidget);

    await tester.tap(find.text('Set up profile'));
    await tester.pumpAndSettle();
    expect(find.text('Edit Profile'), findsOneWidget);
    // Name and email start from the signed-in account.
    expect(find.text('Deniz Yilmaz'), findsOneWidget);
    expect(find.text('deniz@university.edu'), findsOneWidget);
  });

  testWidgets('a failed load shows an error and can try again', (tester) async {
    final profiles = FakeProfileService.withTestProfile()
      ..loadError = Exception('offline');
    await tester.pumpWidget(_app(profiles: profiles));
    await tester.pumpAndSettle();

    expect(find.textContaining('Could not load your profile'), findsOneWidget);

    profiles.loadError = null;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Deniz Yılmaz'), findsOneWidget);
  });

  testWidgets('profile fits a small phone without overflow', (tester) async {
    _useSmallPhone(tester);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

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
    final profiles = FakeProfileService.withTestProfile();
    await _openEdit(tester, profiles: profiles);

    await tester.enterText(find.byType(TextFormField).first, '');
    await tester.tap(find.text('Save profile'));
    await tester.pump();

    expect(find.text('Enter your full name'), findsOneWidget);
    expect(profiles.saved, isEmpty);
  });

  testWidgets('edit profile needs at least one interest', (tester) async {
    final profiles = FakeProfileService.withTestProfile();
    await _openEdit(tester, profiles: profiles);

    for (final interest in ['Technology', 'Sports', 'Board games']) {
      await tester.ensureVisible(find.text(interest));
      await tester.tap(find.text(interest));
      await tester.pump();
    }
    expect(find.text('0 selected'), findsOneWidget);

    await tester.tap(find.text('Save profile'));
    await tester.pump();

    expect(find.text('Select at least one interest'), findsOneWidget);
    expect(profiles.saved, isEmpty);
  });

  testWidgets('saving a valid edit writes it and updates Profile', (
    tester,
  ) async {
    final profiles = FakeProfileService.withTestProfile();
    await _openEdit(tester, profiles: profiles);

    await tester.enterText(find.byType(TextFormField).first, 'Alp Gül');
    await tester.tap(find.text('Save profile'));
    await tester.pumpAndSettle();

    expect(profiles.saved.single.name, 'Alp Gül');
    expect(profiles.saved.single.uid, testUser.uid);
    expect(find.text('Profile saved'), findsOneWidget);
    // Back on Profile, which shows the saved name without a refresh.
    expect(find.text('Edit Profile'), findsNothing);
    expect(find.text('Alp Gül'), findsOneWidget);
  });

  testWidgets('a failed save shows a message and keeps the form open', (
    tester,
  ) async {
    final profiles = FakeProfileService.withTestProfile()
      ..writeError = Exception('offline');
    await _openEdit(tester, profiles: profiles);

    await tester.enterText(find.byType(TextFormField).first, 'Alp Gül');
    await tester.tap(find.text('Save profile'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Could not save your profile'), findsOneWidget);
    expect(find.text('Edit Profile'), findsOneWidget);
  });

  testWidgets('cancel with changes asks before discarding', (tester) async {
    await _openEdit(tester);

    await tester.enterText(find.byType(TextFormField).first, 'Someone Else');
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);

    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(find.text('Deniz Yılmaz'), findsOneWidget);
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

  testWidgets('double-tapping log out only signs out once', (tester) async {
    final hold = Completer<void>();
    final service = FakeAuthService(
      signedInUser: testUser,
      signOutHold: hold,
    );
    await tester.pumpWidget(_app(service: service));

    final logOut = find.text('Log out');
    await tester.ensureVisible(logOut);
    await tester.tap(logOut);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Log out'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Logging out...'), findsOneWidget);
    expect(find.text('Log out?'), findsNothing);
    expect(service.signOutCalls, 1);

    final button = tester.widget<OutlinedButton>(
      find.ancestor(
        of: find.text('Logging out...'),
        matching: find.byType(OutlinedButton),
      ),
    );
    expect(button.onPressed, isNull);

    // Tapping the disabled button does not open another dialog or sign out.
    await tester.tap(find.text('Logging out...'), warnIfMissed: false);
    await tester.pump();
    expect(find.text('Log out?'), findsNothing);
    expect(service.signOutCalls, 1);

    hold.complete();
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('a timed out log out shows a message and re-enables the button', (
    tester,
  ) async {
    final service = FakeAuthService(
      signedInUser: testUser,
      signOutFailure: AuthFailure.fromCode('timeout'),
    );
    await tester.pumpWidget(_app(service: service));

    final logOut = find.text('Log out');
    await tester.ensureVisible(logOut);
    await tester.tap(logOut);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Log out'));
    await tester.pumpAndSettle();

    expect(find.textContaining('took too long'), findsOneWidget);
    expect(find.byType(ProfileScreen), findsOneWidget);
    final button = tester.widget<OutlinedButton>(
      find.ancestor(
        of: find.text('Log out'),
        matching: find.byType(OutlinedButton),
      ),
    );
    expect(button.onPressed, isNotNull);
  });
}
