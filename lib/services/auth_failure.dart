// A sign in or sign up problem, already worded for the person using the app.
// The auth service turns Firebase error codes into this, so screens only show
// the message and never need to know about Firebase.
class AuthFailure implements Exception {
  const AuthFailure(this.code, this.message);

  // The Firebase error code, kept for debugging and tests.
  final String code;
  final String message;

  factory AuthFailure.fromCode(String code) {
    switch (code) {
      // Wrong password and unknown email share one message on purpose, so
      // the app does not reveal which emails have an account.
      case 'wrong-password':
      case 'user-not-found':
      case 'invalid-credential':
      case 'invalid-login-credentials':
        return AuthFailure(code, 'Wrong email or password. Please try again.');
      case 'invalid-email':
        return AuthFailure(code, 'That email address is not valid.');
      case 'user-disabled':
        return AuthFailure(code, 'This account has been disabled.');
      case 'email-already-in-use':
        return AuthFailure(
          code,
          'An account with this email already exists. Try logging in instead.',
        );
      case 'weak-password':
        return AuthFailure(
          code,
          'That password is too weak. Choose a longer, harder to guess one.',
        );
      case 'operation-not-allowed':
        return AuthFailure(
          code,
          'Email and password sign in is not turned on for this app.',
        );
      case 'too-many-requests':
        return AuthFailure(
          code,
          'Too many attempts. Please wait a moment and try again.',
        );
      case 'network-request-failed':
        return AuthFailure(
          code,
          'No internet connection. Check your network and try again.',
        );
      case 'timeout':
        return AuthFailure(
          code,
          'The request took too long. Check your connection and try again.',
        );
      default:
        return AuthFailure(code, 'Something went wrong. Please try again.');
    }
  }

  @override
  String toString() => message;
}
