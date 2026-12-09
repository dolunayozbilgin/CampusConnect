import 'package:campusconnect/providers/auth_provider.dart';
import 'package:campusconnect/services/auth_failure.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_auth_service.dart';

void main() {
  test('is initializing until the first answer, then signed out', () async {
    final provider = AuthProvider(FakeAuthService());
    addTearDown(provider.dispose);

    expect(provider.isInitializing, isTrue);
    expect(provider.isSignedIn, isFalse);

    await pumpEventQueue();

    expect(provider.isInitializing, isFalse);
    expect(provider.isSignedIn, isFalse);
    expect(provider.user, isNull);
  });

  test('a saved session is restored on start', () async {
    final provider = AuthProvider(FakeAuthService(signedInUser: testUser));
    addTearDown(provider.dispose);

    await pumpEventQueue();

    expect(provider.isInitializing, isFalse);
    expect(provider.isSignedIn, isTrue);
    expect(provider.user, testUser);
  });

  test('signing in updates the user and notifies listeners', () async {
    final service = FakeAuthService();
    final provider = AuthProvider(service);
    addTearDown(provider.dispose);
    await pumpEventQueue();
    var calls = 0;
    provider.addListener(() => calls++);

    await provider.signIn(email: 'deniz@university.edu', password: 'campus123');
    await pumpEventQueue();

    expect(service.lastEmail, 'deniz@university.edu');
    expect(service.lastPassword, 'campus123');
    expect(provider.isSignedIn, isTrue);
    expect(provider.user?.email, 'deniz@university.edu');
    expect(calls, 1);
  });

  test('signing up sends the name and signs the new user in', () async {
    final service = FakeAuthService();
    final provider = AuthProvider(service);
    addTearDown(provider.dispose);
    await pumpEventQueue();

    await provider.signUp(
      name: 'Deniz Yilmaz',
      email: 'deniz@university.edu',
      password: 'campus123',
    );
    await pumpEventQueue();

    expect(service.lastName, 'Deniz Yilmaz');
    expect(provider.user?.displayName, 'Deniz Yilmaz');
  });

  test('signing out clears the user', () async {
    final service = FakeAuthService(signedInUser: testUser);
    final provider = AuthProvider(service);
    addTearDown(provider.dispose);
    await pumpEventQueue();

    await provider.signOut();
    await pumpEventQueue();

    expect(service.signOutCalls, 1);
    expect(provider.isSignedIn, isFalse);
  });

  test(
    'a failed sign in throws the failure and keeps the user signed out',
    () async {
      final service = FakeAuthService(
        failure: AuthFailure.fromCode('invalid-credential'),
      );
      final provider = AuthProvider(service);
      addTearDown(provider.dispose);
      await pumpEventQueue();

      await expectLater(
        provider.signIn(email: 'deniz@university.edu', password: 'wrongpass1'),
        throwsA(
          isA<AuthFailure>().having(
            (f) => f.code,
            'code',
            'invalid-credential',
          ),
        ),
      );
      expect(provider.isSignedIn, isFalse);
    },
  );
}
