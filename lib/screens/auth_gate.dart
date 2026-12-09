import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../utils/app_colors.dart';
import 'event_feed_screen.dart';
import 'login_screen.dart';

// Decides the first screen from the sign in state: the event feed for a
// signed-in user, Login for everyone else. Because it listens to the state,
// logging in or out switches screens without any manual navigation, and a
// signed-out user cannot reach the feed with the Back button.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    if (auth.isInitializing) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
      );
    }
    return auth.isSignedIn ? const EventFeedScreen() : const LoginScreen();
  }
}
