import 'dart:async';
import 'dart:io';

import 'package:campusconnect/screens/auth_gate.dart';
import 'package:campusconnect/screens/event_feed_screen.dart';
import 'package:campusconnect/screens/login_screen.dart';
import 'package:campusconnect/screens/sign_up_screen.dart';
import 'package:campusconnect/services/auth_failure.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_auth_service.dart';
import 'support/quiet_http.dart';

Future<void> _tap(WidgetTester tester, String text) async {
  final target = find.text(text);
  await tester.ensureVisible(target);
  await tester.pump();
  await tester.tap(target);
}

Future<void> _fillLogin(WidgetTester tester) async {
  final fields = find.byType(TextFormField);
  await tester.enterText(fields.at(0), 'deniz@university.edu');
  await tester.enterText(fields.at(1), 'campus123');
}

Future<void> _fillSignUp(WidgetTester tester) async {
  final fields = find.byType(TextFormField);
  await tester.enterText(fields.at(0), 'Deniz Yilmaz');
  await tester.enterText(fields.at(1), 'deniz@university.edu');
  await tester.enterText(fields.at(2), 'campus123');
  await tester.enterText(fields.at(3), 'campus123');
}

bool _buttonEnabled(WidgetTester tester, String label) {
  final button = tester.widget<ButtonStyleButton>(
    find.ancestor(
      of: find.text(label),
      matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
    ),
  );
  return button.onPressed != null;
}

void main() {
  setUpAll(() {
    HttpOverrides.global = QuietHttpOverrides();
  });

  group('Login', () {
    testWidgets('sends the typed email and password to the service', (
      tester,
    ) async {
      final service = FakeAuthService();
      await tester.pumpWidget(
        authTestApp(home: const LoginScreen(), service: service),
      );
      await _fillLogin(tester);

      await _tap(tester, 'Log in');
      await tester.pumpAndSettle();

      expect(service.lastEmail, 'deniz@university.edu');
      expect(service.lastPassword, 'campus123');
    });

    testWidgets('a wrong password shows a clear message and stays on Login', (
      tester,
    ) async {
      final service = FakeAuthService(
        failure: AuthFailure.fromCode('wrong-password'),
      );
      await tester.pumpWidget(
        authTestApp(home: const LoginScreen(), service: service),
      );
      await _fillLogin(tester);

      await _tap(tester, 'Log in');
      await tester.pumpAndSettle();

      expect(
        find.text('Wrong email or password. Please try again.'),
        findsOneWidget,
      );
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(_buttonEnabled(tester, 'Log in'), isTrue);
    });

    testWidgets('the button waits and shows progress while logging in', (
      tester,
    ) async {
      final hold = Completer<void>();
      final service = FakeAuthService(hold: hold);
      await tester.pumpWidget(
        authTestApp(home: const LoginScreen(), service: service),
      );
      await _fillLogin(tester);

      await _tap(tester, 'Log in');
      await tester.pump();

      expect(find.text('Logging in...'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(_buttonEnabled(tester, 'Logging in...'), isFalse);

      hold.complete();
      await tester.pumpAndSettle();

      expect(find.text('Log in'), findsOneWidget);
    });

    testWidgets('a failed attempt clears when the next one succeeds', (
      tester,
    ) async {
      final service = FakeAuthService(
        failure: AuthFailure.fromCode('too-many-requests'),
      );
      await tester.pumpWidget(
        authTestApp(home: const LoginScreen(), service: service),
      );
      await _fillLogin(tester);
      await _tap(tester, 'Log in');
      await tester.pumpAndSettle();
      expect(find.textContaining('Too many attempts'), findsOneWidget);

      service.failure = null;
      await _tap(tester, 'Log in');
      await tester.pumpAndSettle();

      expect(find.textContaining('Too many attempts'), findsNothing);
    });

    testWidgets('a timeout shows a clear message and re-enables Log in', (
      tester,
    ) async {
      final service = FakeAuthService(
        failure: AuthFailure.fromCode('timeout'),
      );
      await tester.pumpWidget(
        authTestApp(home: const LoginScreen(), service: service),
      );
      await _fillLogin(tester);

      await _tap(tester, 'Log in');
      await tester.pumpAndSettle();

      expect(
        find.text(
          'The request took too long. Check your connection and try again.',
        ),
        findsOneWidget,
      );
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(_buttonEnabled(tester, 'Log in'), isTrue);
    });

    testWidgets('a successful login opens the feed through AuthGate', (
      tester,
    ) async {
      await tester.pumpWidget(authTestApp(home: const AuthGate()));
      await tester.pump();
      expect(find.byType(LoginScreen), findsOneWidget);

      await _fillLogin(tester);
      await _tap(tester, 'Log in');
      await tester.pumpAndSettle();

      expect(find.byType(EventFeedScreen), findsOneWidget);
      expect(find.byType(LoginScreen), findsNothing);
    });
  });

  group('Sign up', () {
    testWidgets('sends the name, email and password to the service', (
      tester,
    ) async {
      final service = FakeAuthService();
      await tester.pumpWidget(
        authTestApp(home: const SignUpScreen(), service: service),
      );
      await _fillSignUp(tester);

      await _tap(tester, 'Create account');
      await tester.pumpAndSettle();

      expect(service.lastName, 'Deniz Yilmaz');
      expect(service.lastEmail, 'deniz@university.edu');
      expect(service.lastPassword, 'campus123');
      expect(find.text('Account created'), findsOneWidget);
    });

    testWidgets('an email that is already in use shows its own message', (
      tester,
    ) async {
      final service = FakeAuthService(
        failure: AuthFailure.fromCode('email-already-in-use'),
      );
      await tester.pumpWidget(
        authTestApp(home: const SignUpScreen(), service: service),
      );
      await _fillSignUp(tester);

      await _tap(tester, 'Create account');
      await tester.pumpAndSettle();

      expect(find.textContaining('already exists'), findsOneWidget);
      expect(find.text('Account created'), findsNothing);
      expect(_buttonEnabled(tester, 'Create account'), isTrue);
    });

    testWidgets('a weak password from the server is explained', (tester) async {
      final service = FakeAuthService(
        failure: AuthFailure.fromCode('weak-password'),
      );
      await tester.pumpWidget(
        authTestApp(home: const SignUpScreen(), service: service),
      );
      await _fillSignUp(tester);

      await _tap(tester, 'Create account');
      await tester.pumpAndSettle();

      expect(find.textContaining('too weak'), findsOneWidget);
      expect(find.text('Account created'), findsNothing);
    });

    testWidgets('a network failure does not crash the form', (tester) async {
      final service = FakeAuthService(
        failure: AuthFailure.fromCode('network-request-failed'),
      );
      await tester.pumpWidget(
        authTestApp(home: const SignUpScreen(), service: service),
      );
      await _fillSignUp(tester);

      await _tap(tester, 'Create account');
      await tester.pumpAndSettle();

      expect(find.textContaining('No internet connection'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the button shows progress while the account is created', (
      tester,
    ) async {
      final hold = Completer<void>();
      final service = FakeAuthService(hold: hold);
      await tester.pumpWidget(
        authTestApp(home: const SignUpScreen(), service: service),
      );
      await _fillSignUp(tester);

      await _tap(tester, 'Create account');
      await tester.pump();

      expect(find.text('Creating account...'), findsOneWidget);
      expect(_buttonEnabled(tester, 'Creating account...'), isFalse);

      hold.complete();
      await tester.pumpAndSettle();
      expect(find.text('Account created'), findsOneWidget);
    });
  });
}
