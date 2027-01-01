import 'package:campusconnect/models/app_user.dart';
import 'package:campusconnect/services/auth_failure.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AuthFailure.fromCode', () {
    test('a wrong password and an unknown email give the same message', () {
      final wrongPassword = AuthFailure.fromCode('wrong-password');
      final unknownUser = AuthFailure.fromCode('user-not-found');
      final modern = AuthFailure.fromCode('invalid-credential');

      expect(
        wrongPassword.message,
        'Wrong email or password. Please try again.',
      );
      expect(unknownUser.message, wrongPassword.message);
      expect(modern.message, wrongPassword.message);
    });

    test('an email that is already registered points to logging in', () {
      final failure = AuthFailure.fromCode('email-already-in-use');

      expect(failure.code, 'email-already-in-use');
      expect(failure.message, contains('already exists'));
    });

    test('a weak password has its own message', () {
      final failure = AuthFailure.fromCode('weak-password');

      expect(failure.message, contains('too weak'));
    });

    test('network, rate limit and invalid email are worded for people', () {
      expect(
        AuthFailure.fromCode('network-request-failed').message,
        contains('internet'),
      );
      expect(
        AuthFailure.fromCode('too-many-requests').message,
        contains('Too many attempts'),
      );
      expect(
        AuthFailure.fromCode('invalid-email').message,
        'That email address is not valid.',
      );
    });

    test('a timeout gives a clear connection message', () {
      final failure = AuthFailure.fromCode('timeout');

      expect(failure.code, 'timeout');
      expect(failure.message, contains('took too long'));
      expect(failure.message, contains('connection'));
    });

    test('an unknown code still gives a readable message', () {
      final failure = AuthFailure.fromCode('something-new');

      expect(failure.code, 'something-new');
      expect(failure.message, 'Something went wrong. Please try again.');
      expect(failure.toString(), failure.message);
    });
  });

  group('AppUser', () {
    test('two users with the same fields are equal', () {
      const a = AppUser(uid: '1', email: 'a@x.edu', displayName: 'A');
      const b = AppUser(uid: '1', email: 'a@x.edu', displayName: 'A');
      const other = AppUser(uid: '2', email: 'a@x.edu', displayName: 'A');

      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(other));
    });

    test('the display name defaults to empty instead of null', () {
      const user = AppUser(uid: '1', email: 'a@x.edu');

      expect(user.displayName, '');
    });
  });
}
