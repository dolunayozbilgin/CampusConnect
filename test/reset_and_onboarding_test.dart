import 'dart:async';

import 'package:campusconnect/services/auth_failure.dart';
import 'package:campusconnect/widgets/auth_error_banner.dart';
import 'package:campusconnect/screens/login_screen.dart';
import 'package:campusconnect/screens/sign_up_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_auth_service.dart';
import 'support/fake_profile_service.dart';

Future<void> _signUp(
  WidgetTester tester, {
  FakeProfileService? profiles,
}) async {
  await tester.pumpWidget(
    authTestApp(home: const SignUpScreen(), profileService: profiles),
  );

  final fields = find.byType(TextFormField);
  await tester.enterText(fields.at(0), 'Deniz Yilmaz');
  await tester.enterText(fields.at(1), 'deniz@university.edu');
  await tester.enterText(fields.at(2), 'campus123');
  await tester.enterText(fields.at(3), 'campus123');

  final create = find.text('Create account');
  await tester.ensureVisible(create);
  await tester.tap(create);
  await tester.pumpAndSettle();
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
}

// Opens Reset password from Login, types the email and taps the button,
// without waiting for the request to finish.
Future<void> _requestReset(
  WidgetTester tester,
  FakeAuthService service,
  String email,
) async {
  await tester.pumpWidget(
    authTestApp(home: const LoginScreen(), service: service),
  );
  final forgot = find.text('Forgot password?');
  await tester.ensureVisible(forgot);
  await tester.tap(forgot);
  await tester.pumpAndSettle();

  await tester.enterText(find.byType(TextFormField), email);
  await tester.tap(find.text('Send reset link'));
}

void main() {
  testWidgets('forgot password opens Reset password and validates', (
    tester,
  ) async {
    await tester.pumpWidget(authTestApp(home: const LoginScreen()));

    final forgot = find.text('Forgot password?');
    await tester.ensureVisible(forgot);
    await tester.tap(forgot);
    await tester.pumpAndSettle();
    expect(find.text('Send reset link'), findsOneWidget);

    await tester.tap(find.text('Send reset link'));
    await tester.pump();
    expect(find.text('Please enter your university email'), findsOneWidget);
  });

  testWidgets('a valid reset shows a neutral message and returns to Login', (
    tester,
  ) async {
    await tester.pumpWidget(authTestApp(home: const LoginScreen()));
    final forgot = find.text('Forgot password?');
    await tester.ensureVisible(forgot);
    await tester.tap(forgot);
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField), 'deniz@university.edu');
    await tester.tap(find.text('Send reset link'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        "If an account exists for this email, we'll send a reset link.",
      ),
      findsOneWidget,
    );

    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Back to login'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('Send reset link'), findsNothing);
  });

  group('reset link through the auth service', () {
    Future<void> requestReset(WidgetTester tester, FakeAuthService service) {
      return _requestReset(tester, service, '  deniz@university.edu ');
    }

    testWidgets('sends the typed email to the service', (tester) async {
      final service = FakeAuthService();
      await requestReset(tester, service);
      await tester.pumpAndSettle();

      expect(service.resetEmails, ['  deniz@university.edu ']);
      expect(find.text('Check your inbox'), findsOneWidget);
    });

    testWidgets('shows a spinner and blocks a second tap while sending', (
      tester,
    ) async {
      final service = FakeAuthService(hold: Completer<void>());
      await requestReset(tester, service);
      await tester.pump();

      expect(find.text('Sending...'), findsOneWidget);
      await tester.tap(find.text('Sending...'));
      await tester.pump();
      expect(service.resetEmails, hasLength(1));

      service.hold!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Check your inbox'), findsOneWidget);
    });

    testWidgets('an unknown email still gets the neutral message', (
      tester,
    ) async {
      final service = FakeAuthService(
        resetFailure: AuthFailure.fromCode('user-not-found'),
      );
      await requestReset(tester, service);
      await tester.pumpAndSettle();

      expect(find.text('Check your inbox'), findsOneWidget);
      expect(find.byType(AuthErrorBanner), findsNothing);
    });

    testWidgets('a network problem is shown and the user stays on the form', (
      tester,
    ) async {
      final service = FakeAuthService(
        resetFailure: AuthFailure.fromCode('network-request-failed'),
      );
      await requestReset(tester, service);
      await tester.pumpAndSettle();

      expect(find.text('Check your inbox'), findsNothing);
      expect(
        find.text('No internet connection. Check your network and try again.'),
        findsOneWidget,
      );
      expect(find.text('Send reset link'), findsOneWidget);
    });
  });

  testWidgets('sign up opens Complete your profile with the new account', (
    tester,
  ) async {
    await _signUp(tester);

    expect(find.text('Complete your profile'), findsOneWidget);
    expect(find.text('deniz@university.edu'), findsOneWidget);
    expect(find.text('Skip'), findsOneWidget);

    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(find.text('Event Feed'), findsOneWidget);
  });

  testWidgets('sign up creates the users document for the new account', (
    tester,
  ) async {
    final profiles = FakeProfileService();
    await _signUp(tester, profiles: profiles);

    final created = profiles.created.single;
    expect(created.uid, 'test-uid');
    expect(created.name, 'Deniz Yilmaz');
    expect(created.email, 'deniz@university.edu');
  });

  testWidgets('saving Complete your profile needs an interest', (tester) async {
    final profiles = FakeProfileService();
    await _signUp(tester, profiles: profiles);

    await tester.tap(find.text('Save profile'));
    await tester.pump();
    expect(find.text('Select at least one interest'), findsOneWidget);
    expect(find.text('Choose your faculty'), findsOneWidget);

    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Science').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Sports'));
    await tester.tap(find.text('Sports'));
    await tester.tap(find.text('Save profile'));
    await tester.pumpAndSettle();

    expect(find.text('Event Feed'), findsOneWidget);
    final saved = profiles.saved.single;
    expect(saved.uid, 'test-uid');
    expect(saved.name, 'Deniz Yilmaz');
    expect(saved.faculty, 'Science');
    expect(saved.interests, ['Sports']);
  });
}
