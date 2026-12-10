import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/profile_options.dart';
import '../models/user_profile.dart';
import '../providers/profile_provider.dart';
import '../utils/app_colors.dart';
import '../widgets/interest_chip.dart';
import '../widgets/outline_action_button.dart';
import '../widgets/profile_avatar.dart';
import 'event_feed_screen.dart';

// Form for changing photo, name, faculty, year, bio and interests. The
// university email is read-only. Save writes users/{uid} through
// ProfileProvider; the Profile screen listens to the same provider, so it
// shows the new values without being told.
//
// With onboarding: true the same form is the "Complete your profile" step
// shown right after Sign up: Save profile or Skip both open the Event Feed.
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({
    super.key,
    required this.profile,
    this.onboarding = false,
  });

  final UserProfile profile;
  final bool onboarding;

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  static const _bioLimit = 150;

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _bioController;
  // Null until chosen: a new account has no faculty yet.
  String? _faculty;
  late int _year;
  late Set<String> _interests;
  bool _showInterestError = false;
  bool _saved = false;
  // True while the save request is running.
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    // Start every field with the current values.
    final profile = widget.profile;
    _nameController = TextEditingController(text: profile.name);
    _bioController = TextEditingController(text: profile.bio);
    // Only values from the option lists can go into the dropdowns.
    _faculty = profileFaculties.contains(profile.faculty)
        ? profile.faculty
        : null;
    _year = profileYears.contains(profile.year) ? profile.year : 1;
    _interests = {...profile.interests};
  }

  @override
  void dispose() {
    _nameController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  String? _validateName(String? value) {
    final name = value?.trim() ?? '';
    if (name.isEmpty) {
      return 'Enter your full name';
    }
    if (name.length < 2) {
      return 'Name is too short';
    }
    return null;
  }

  String? _validateBio(String? value) {
    if ((value ?? '').trim().length > _bioLimit) {
      return 'Keep your bio under $_bioLimit characters';
    }
    return null;
  }

  void _toggleInterest(String interest) {
    setState(() {
      if (!_interests.remove(interest)) {
        _interests.add(interest);
      }
      if (_interests.isNotEmpty) _showInterestError = false;
    });
  }

  bool get _hasChanges {
    final profile = widget.profile;
    return _nameController.text.trim() != profile.name ||
        _bioController.text.trim() != profile.bio ||
        (_faculty ?? '') != profile.faculty ||
        _year != profile.year ||
        _interests.length != profile.interests.length ||
        !_interests.containsAll(profile.interests);
  }

  // Called when Back or Cancel is pressed while there are unsaved changes.
  Future<void> _confirmDiscard() async {
    final discard = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Discard changes?'),
        content: const Text('Your edits to the profile will be lost.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Keep editing'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (discard == true && mounted) {
      setState(() => _saved = true);
      Navigator.pop(context);
    }
  }

  void _openFeed() {
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const EventFeedScreen()),
      (route) => false,
    );
  }

  void _cancel() {
    if (widget.onboarding) {
      _openFeed();
      return;
    }
    if (_hasChanges) {
      _confirmDiscard();
    } else {
      Navigator.pop(context);
    }
  }

  void _showPhotoMessage() {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('Profile photos are not available yet')),
      );
  }

  Future<void> _save() async {
    // validate() shows the error text under every invalid field.
    final fieldsOk = _formKey.currentState!.validate();
    setState(() => _showInterestError = _interests.isEmpty);
    if (!fieldsOk || _interests.isEmpty) return;

    final updated = widget.profile.copyWith(
      name: _nameController.text.trim(),
      faculty: _faculty ?? '',
      year: _year,
      bio: _bioController.text.trim(),
      // Keep the order of the option list, not the order of taps.
      interests: profileInterests.where(_interests.contains).toList(),
    );

    // Read these before the await, because this screen may be gone after.
    final messenger = ScaffoldMessenger.of(context);
    final profiles = context.read<ProfileProvider>();

    setState(() => _saving = true);
    try {
      await profiles.saveProfile(updated);
    } on Exception {
      if (!mounted) return;
      setState(() => _saving = false);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Could not save your profile. Check your connection and try again.',
            ),
          ),
        );
      return;
    }
    if (!mounted) return;

    setState(() {
      _saving = false;
      _saved = true;
    });
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Profile saved')));
    if (widget.onboarding) {
      _openFeed();
    } else {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = widget.profile;

    // PopScope stops Back from silently throwing away edits.
    return PopScope(
      canPop: widget.onboarding || _saved || !_hasChanges,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _confirmDiscard();
      },
      child: Scaffold(
        appBar: AppBar(
          centerTitle: false,
          titleSpacing: 0,
          title: Text(
            widget.onboarding ? 'Complete your profile' : 'Edit Profile',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          backgroundColor: AppColors.background,
          scrolledUnderElevation: 0,
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Photo row. Wrap lets the two buttons drop to a second
                  // line on very narrow phones instead of overflowing.
                  Row(
                    children: [
                      ProfileAvatar(name: profile.name, radius: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            TextButton(
                              onPressed: _showPhotoMessage,
                              child: const Text('Change photo'),
                            ),
                            TextButton(
                              onPressed: _showPhotoMessage,
                              style: TextButton.styleFrom(
                                foregroundColor: AppColors.textSecondary,
                              ),
                              child: const Text('Remove photo'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  const _FieldLabel('Full name *'),
                  TextFormField(
                    controller: _nameController,
                    textCapitalization: TextCapitalization.words,
                    validator: _validateName,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      hintText: 'Name and surname',
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Email comes from the university account, so it is locked.
                  const _FieldLabel('University email *'),
                  TextFormField(
                    initialValue: profile.email,
                    readOnly: true,
                    enabled: false,
                    style: const TextStyle(color: AppColors.textSecondary),
                    decoration: const InputDecoration(
                      fillColor: AppColors.background,
                      suffixIcon: Icon(Icons.lock_outline, size: 18),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Faculty and year side by side; Expanded shares the width
                  // so the dropdowns never overflow on small phones.
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const _FieldLabel('Faculty *'),
                            DropdownButtonFormField<String>(
                              initialValue: _faculty,
                              isExpanded: true,
                              hint: const Text('Choose'),
                              validator: (value) =>
                                  value == null ? 'Choose your faculty' : null,
                              items: [
                                for (final faculty in profileFaculties)
                                  DropdownMenuItem(
                                    value: faculty,
                                    child: Text(faculty),
                                  ),
                              ],
                              onChanged: (value) {
                                if (value != null) {
                                  setState(() => _faculty = value);
                                }
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const _FieldLabel('Year of study *'),
                            DropdownButtonFormField<int>(
                              initialValue: _year,
                              isExpanded: true,
                              items: [
                                for (final year in profileYears)
                                  DropdownMenuItem(
                                    value: year,
                                    child: Text('Year $year'),
                                  ),
                              ],
                              onChanged: (value) {
                                if (value != null) {
                                  setState(() => _year = value);
                                }
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  const _FieldLabel('Bio'),
                  TextFormField(
                    controller: _bioController,
                    validator: _validateBio,
                    onChanged: (_) => setState(() {}),
                    minLines: 3,
                    maxLines: 5,
                    decoration: const InputDecoration(
                      hintText: 'Tell others what you are into',
                    ),
                  ),
                  const SizedBox(height: 20),

                  const _FieldLabel('Interests · Select all that apply'),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final interest in profileInterests)
                        InterestChip(
                          label: interest,
                          selected: _interests.contains(interest),
                          onTap: () => _toggleInterest(interest),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _showInterestError
                        ? 'Select at least one interest'
                        : '${_interests.length} selected',
                    style: TextStyle(
                      fontSize: 12,
                      color: _showInterestError
                          ? AppColors.error
                          : AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        bottomNavigationBar: SafeArea(
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            decoration: const BoxDecoration(
              color: AppColors.surface,
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: OutlineActionButton(
                    label: widget.onboarding ? 'Skip' : 'Cancel',
                    onPressed: _cancel,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    // Disabled while saving so one tap saves once.
                    onPressed: _saving ? null : _save,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(46),
                    ),
                    child: _saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Save profile'),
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

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      ),
    );
  }
}
