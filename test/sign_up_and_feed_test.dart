import 'dart:io';

import 'package:campusconnect/screens/event_feed_screen.dart';
import 'package:campusconnect/screens/sign_up_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_auth_service.dart';
import 'support/quiet_http.dart';

Future<void> _tapCreateAccount(WidgetTester tester) async {
  final button = find.text('Create account');
  await tester.ensureVisible(button);
  await tester.pump();
  await tester.tap(button);
  await tester.pump();
}

void main() {
  setUpAll(() {
    HttpOverrides.global = QuietHttpOverrides();
  });

  testWidgets('empty sign up shows an error under each field', (tester) async {
    await tester.pumpWidget(authTestApp(home: const SignUpScreen()));

    await _tapCreateAccount(tester);

    expect(find.text('Please enter your university email'), findsOneWidget);
    expect(find.text('Please enter your password'), findsOneWidget);
    expect(find.text('Please re-enter your password'), findsOneWidget);
  });

  testWidgets('sign up rejects a short password and a mismatched confirm', (
    tester,
  ) async {
    await tester.pumpWidget(authTestApp(home: const SignUpScreen()));

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Deniz Yilmaz');
    await tester.enterText(fields.at(1), 'deniz@university.edu');
    await tester.enterText(fields.at(2), 'short');
    await tester.enterText(fields.at(3), 'different');
    await _tapCreateAccount(tester);

    expect(find.text('Use at least 8 characters'), findsOneWidget);
    expect(find.text('Passwords do not match'), findsOneWidget);
    expect(find.text('Account created'), findsNothing);
  });

  testWidgets('a valid sign up opens the confirmation dialog', (tester) async {
    await tester.pumpWidget(authTestApp(home: const SignUpScreen()));

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Deniz Yilmaz');
    await tester.enterText(fields.at(1), 'deniz@university.edu');
    await tester.enterText(fields.at(2), 'campus123');
    await tester.enterText(fields.at(3), 'campus123');
    await _tapCreateAccount(tester);

    expect(find.text('Account created'), findsOneWidget);
    expect(find.textContaining('Welcome, Deniz Yilmaz'), findsOneWidget);
  });

  testWidgets('event feed lists cards and can filter them away', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: EventFeedScreen(now: _beforeSampleEvents)),
    );
    await tester.pump();

    expect(find.text('Campus Film Night'), findsOneWidget);
    expect(find.byType(Card), findsWidgets);

    final card = find.ancestor(
      of: find.text('Campus Film Night'),
      matching: find.byType(Card),
    );
    final title = tester.getRect(
      find.descendant(of: card, matching: find.text('Campus Film Night')),
    );
    final arts = tester.getRect(
      find.descendant(of: card, matching: find.text('Arts')),
    );
    final full = tester.getRect(
      find.descendant(of: card, matching: find.text('Full')),
    );
    expect(arts.left, greaterThan(title.right - 4));
    expect(arts.left - title.right, lessThan(24));
    expect(full.left, greaterThan(arts.right));
    expect((full.center.dy - title.center.dy).abs(), lessThan(8));

    await tester.enterText(find.byType(TextField), 'no such event');
    await tester.pump();

    expect(find.text('No events found'), findsOneWidget);
    expect(find.text('Campus Film Night'), findsNothing);
  });
}

// A day before every sample event, so none of them counts as ended.
DateTime _beforeSampleEvents() => DateTime(2026, 12, 1);
