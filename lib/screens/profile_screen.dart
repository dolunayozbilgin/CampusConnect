import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/user_profile.dart';
import '../providers/auth_provider.dart';
import '../providers/profile_provider.dart';
import '../services/auth_failure.dart';
import '../utils/app_colors.dart';
import '../widgets/interest_chip.dart';
import '../widgets/outline_action_button.dart';
import '../widgets/profile_avatar.dart';
import 'auth_gate.dart';
import 'edit_profile_screen.dart';

// Shown inside the "Profile" tab of the bottom navigation, so it has no
// Scaffold of its own.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _loggingOut = false;

  // Edit profile saves through ProfileProvider. This screen listens to the
  // same provider, so it shows the new values as soon as they are saved.
  void _openEditProfile(UserProfile profile) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => EditProfileScreen(profile: profile)),
    );
  }

  // For an account without a users document yet: start the form from the
  // name and email of the signed-in account.
  void _setUpProfile() {
    final user = context.read<AuthProvider>().user;
    if (user == null) return;
    _openEditProfile(
      UserProfile.newUser(
        uid: user.uid,
        name: user.displayName,
        email: user.email,
      ),
    );
  }

  void _confirmLogOut() {
    if (_loggingOut) return;
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text('You will need to log in again to see events.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              if (_loggingOut) return;
              Navigator.pop(dialogContext);
              _logOut();
            },
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Log out'),
          ),
        ],
      ),
    );
  }

  Future<void> _logOut() async {
    if (_loggingOut) return;
    setState(() => _loggingOut = true);

    // Grab these before the await, because this screen is gone afterwards.
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final auth = context.read<AuthProvider>();

    try {
      await auth.signOut();
    } on AuthFailure catch (failure) {
      if (mounted) setState(() => _loggingOut = false);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(failure.message)));
      return;
    }

    // AuthGate may already have replaced this screen while signOut ran.
    if (!navigator.mounted) return;
    // Clear the whole stack so Back can't return to the app. AuthGate sees
    // that nobody is signed in and shows Login.
    navigator.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const AuthGate()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final profiles = context.watch<ProfileProvider>();
    final profile = profiles.profile;

    final Widget body;
    if (profiles.isLoading) {
      body = const Padding(
        padding: EdgeInsets.symmetric(vertical: 48),
        child: Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
      );
    } else if (profiles.error != null) {
      body = _StateMessage(
        icon: Icons.cloud_off_outlined,
        message: profiles.error!,
        actionLabel: 'Try again',
        onAction: profiles.retry,
      );
    } else if (profile == null) {
      body = _StateMessage(
        icon: Icons.person_outline,
        message: 'Your profile is not set up yet.',
        actionLabel: 'Set up profile',
        onAction: _setUpProfile,
      );
    } else {
      body = _ProfileDetails(
        profile: profile,
        onEdit: () => _openEditProfile(profile),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Profile',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 16),
          body,
          const SizedBox(height: 28),
          // Log out works in every state, so nobody gets stuck on an error.
          OutlineActionButton(
            label: _loggingOut ? 'Logging out...' : 'Log out',
            icon: Icons.logout,
            onPressed: _loggingOut ? null : _confirmLogOut,
          ),
          const SizedBox(height: 12),
          const Text(
            'Your profile is visible to other campus students.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}

// Card, About me and Interests for a loaded profile.
class _ProfileDetails extends StatelessWidget {
  const _ProfileDetails({required this.profile, required this.onEdit});

  final UserProfile profile;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ProfileCard(profile: profile, onEdit: onEdit),
        const SizedBox(height: 24),
        const _SectionTitle('About me'),
        const SizedBox(height: 8),
        Text(
          profile.bio.isEmpty ? 'No bio yet.' : profile.bio,
          style: const TextStyle(
            fontSize: 14,
            height: 1.45,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 24),
        const _SectionTitle('Interests'),
        const SizedBox(height: 10),
        if (profile.interests.isEmpty)
          const Text(
            'No interests yet.',
            style: TextStyle(fontSize: 14, color: AppColors.textSecondary),
          )
        else
          // Wrap moves chips to the next line instead of overflowing.
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final interest in profile.interests)
                InterestChip(label: interest),
            ],
          ),
      ],
    );
  }
}

// Shown instead of the profile when it is missing or failed to load.
class _StateMessage extends StatelessWidget {
  const _StateMessage({
    required this.icon,
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final String message;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Icon(icon, size: 32, color: AppColors.textSecondary),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 14,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(onPressed: onAction, child: Text(actionLabel)),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        color: AppColors.textPrimary,
      ),
    );
  }
}

// White card at the top: avatar, name, email, faculty tag, Edit profile.
class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.profile, required this.onEdit});

  final UserProfile profile;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          ProfileAvatar(name: profile.name, radius: 36),
          const SizedBox(height: 12),
          Text(
            profile.name,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            profile.email,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.school_outlined,
                  size: 14,
                  color: AppColors.textSecondary,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    profile.subtitle,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          OutlineActionButton(
            label: 'Edit profile',
            icon: Icons.edit_outlined,
            onPressed: onEdit,
          ),
        ],
      ),
    );
  }
}
