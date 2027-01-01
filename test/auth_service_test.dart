import 'dart:async';
import 'dart:io';

import 'package:campusconnect/services/auth_failure.dart';
import 'package:campusconnect/services/auth_service.dart';
import 'package:campusconnect/services/settings_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('FirebaseAuthService.runGuarded', () {
    test('turns a slow request into a timeout AuthFailure', () async {
      final service = FirebaseAuthService(
        timeout: const Duration(milliseconds: 20),
        clearFirestoreCache: () async {},
      );

      await expectLater(
        service.runGuarded(() => Completer<void>().future),
        throwsA(isA<AuthFailure>().having((f) => f.code, 'code', 'timeout')),
      );
    });

    test('turns a SocketException into a network AuthFailure', () async {
      final service = FirebaseAuthService(clearFirestoreCache: () async {});

      await expectLater(
        service.runGuarded<void>(
          () async => throw const SocketException('No route to host'),
        ),
        throwsA(
          isA<AuthFailure>().having(
            (f) => f.code,
            'code',
            'network-request-failed',
          ),
        ),
      );
    });

    test(
      'maps FirebaseAuthException codes, generic errors and AuthFailure',
      () async {
        final service = FirebaseAuthService(clearFirestoreCache: () async {});

        await expectLater(
          service.runGuarded<void>(
            () async => throw FirebaseAuthException(code: 'wrong-password'),
          ),
          throwsA(
            isA<AuthFailure>().having((f) => f.code, 'code', 'wrong-password'),
          ),
        );

        await expectLater(
          service.runGuarded<void>(() async => throw Exception('boom')),
          throwsA(isA<AuthFailure>().having((f) => f.code, 'code', 'unknown')),
        );

        const existing = AuthFailure('too-many-requests', 'Custom message');
        await expectLater(
          service.runGuarded<void>(() async => throw existing),
          throwsA(same(existing)),
        );
      },
    );
  });

  group('FirebaseAuthService.signOut', () {
    test('clears saved settings and Firestore cache after sign out', () async {
      SharedPreferences.setMockInitialValues({
        'feed_category': 'Arts',
        'recent_searches': ['film', 'music'],
      });
      final settings = SettingsService();
      var cacheCleared = 0;

      final service = FirebaseAuthService(
        settings: settings,
        clearFirestoreCache: () async => cacheCleared++,
        signOutAction: () async {},
      );

      await service.signOut();

      expect(cacheCleared, 1);
      expect(await settings.loadCategory(), 'All');
      expect(await settings.loadRecentSearches(), isEmpty);
    });

    test(
      'keeps saved settings and cache when sign out fails or times out',
      () async {
        SharedPreferences.setMockInitialValues({
          'feed_category': 'Sports',
          'recent_searches': ['yoga'],
        });
        final settings = SettingsService();
        var cacheCleared = 0;

        final service = FirebaseAuthService(
          timeout: const Duration(milliseconds: 20),
          settings: settings,
          clearFirestoreCache: () async => cacheCleared++,
          signOutAction: () => Completer<void>().future,
        );

        await expectLater(
          service.signOut(),
          throwsA(isA<AuthFailure>().having((f) => f.code, 'code', 'timeout')),
        );

        expect(cacheCleared, 0);
        expect(await settings.loadCategory(), 'Sports');
        expect(await settings.loadRecentSearches(), ['yoga']);
      },
    );

    test(
      'finishes logout even when clearing Firestore cache fails or hangs',
      () async {
        SharedPreferences.setMockInitialValues({
          'feed_category': 'Music',
          'recent_searches': ['concert'],
        });
        final settings = SettingsService();

        final failing = FirebaseAuthService(
          settings: settings,
          clearFirestoreCache: () async => throw Exception('cache error'),
          signOutAction: () async {},
        );
        await failing.signOut();
        expect(await settings.loadCategory(), 'All');
        expect(await settings.loadRecentSearches(), isEmpty);

        final hanging = FirebaseAuthService(
          timeout: const Duration(milliseconds: 20),
          settings: settings,
          clearFirestoreCache: () => Completer<void>().future,
          signOutAction: () async {},
        );
        await hanging.signOut();
      },
    );
  });
}
