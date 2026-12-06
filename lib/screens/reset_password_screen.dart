import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../services/auth_failure.dart';
import '../utils/app_colors.dart';
import '../widgets/auth_error_banner.dart';

// Opened from "Forgot password?" on Login. Firebase Authentication emails the
// reset link; the new password is chosen on the page that link opens.
class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key});

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  // True while the request is on its way, so the button cannot be tapped twice.
  bool _sending = false;
  // Why the last request failed, shown above the button.
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  // Same rules as the email field on Login.
  String? _validateEmail(String? value) {
    final email = value?.trim() ?? '';
    if (email.isEmpty) {
      return 'Please enter your university email';
    }
    if (!email.contains('@') || !email.endsWith('.edu')) {
      return 'Use a valid university email address';
    }
    return null;
  }

  Future<void> _sendLink() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await context.read<AuthProvider>().sendPasswordReset(
        email: _emailController.text,
      );
      if (mounted) _showSentDialog();
    } on AuthFailure catch (failure) {
      if (!mounted) return;
      // These codes would tell a stranger whether an account exists, so the
      // screen answers them like a sent link. The rest can be fixed by the
      // user (connection, typo, waiting) and are shown as an error.
      const revealsAccount = {'user-not-found', 'user-disabled'};
      if (revealsAccount.contains(failure.code)) {
        _showSentDialog();
      } else {
        setState(() => _error = failure.message);
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  // The message is the same whether or not the account exists, so the
  // screen never reveals which emails are registered.
  void _showSentDialog() {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Check your inbox'),
        content: const Text(
          "If an account exists for this email, we'll send a reset link.",
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              Navigator.pop(context);
            },
            child: const Text('Back to login'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        titleSpacing: 0,
        title: const Text(
          'Reset password',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
        ),
        backgroundColor: AppColors.background,
        scrolledUnderElevation: 0,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Forgot password?',
                  style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Enter your university email to request a link to reset '
                  'your password.',
                  style: TextStyle(
                    fontSize: 15,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 28),
                const Text(
                  'University email',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _emailController,
                  validator: _validateEmail,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    hintText: 'you@university.edu',
                    suffixIcon: Icon(Icons.mail_outline, size: 20),
                  ),
                ),
                const SizedBox(height: 24),
                if (_error != null) ...[
                  AuthErrorBanner(message: _error!),
                  const SizedBox(height: 16),
                ],
                FilledButton.icon(
                  onPressed: _sending ? null : _sendLink,
                  icon: _sending
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.arrow_forward, size: 18),
                  label: Text(_sending ? 'Sending...' : 'Send reset link'),
                ),
                const SizedBox(height: 12),
                Center(
                  child: TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text(
                      'Back to login',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
