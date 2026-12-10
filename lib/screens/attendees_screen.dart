import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/campus_event.dart';
import '../models/user_profile.dart';
import '../providers/auth_provider.dart';
import '../services/attendee_service.dart';
import '../utils/app_colors.dart';
import '../utils/app_spacing.dart';
import '../utils/app_text_styles.dart';
import '../widgets/initials_avatar.dart';

// Everyone going to one event, read live from Firestore through
// AttendeeService: the event's attendeeIds, then each user's profile.
class AttendeesScreen extends StatefulWidget {
  const AttendeesScreen({super.key, required this.event});

  final CampusEvent event;

  @override
  State<AttendeesScreen> createState() => _AttendeesScreenState();
}

class _AttendeesScreenState extends State<AttendeesScreen> {
  late Stream<List<UserProfile>> _attendees = _watch();

  Stream<List<UserProfile>> _watch() {
    return context.read<AttendeeService>().watchAttendees(widget.event.id);
  }

  // A new stream starts the request again after an error.
  void _retry() => setState(() => _attendees = _watch());

  @override
  Widget build(BuildContext context) {
    final event = widget.event;
    final myUid = context.watch<AuthProvider>().user?.uid;

    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        titleSpacing: 0,
        title: const Text(
          'Attendees',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
        ),
        backgroundColor: AppColors.background,
        scrolledUnderElevation: 0,
      ),
      body: SafeArea(
        child: StreamBuilder<List<UserProfile>>(
          stream: _attendees,
          builder: (context, snapshot) {
            final people = snapshot.data;
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [
                _Header(event: event, going: people?.length ?? event.going),
                const SizedBox(height: 16),
                if (snapshot.hasError)
                  _AttendeesError(onRetry: _retry)
                else if (people == null)
                  const Padding(
                    padding: EdgeInsets.only(top: 40),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (people.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 40),
                    child: Text(
                      'No one has joined yet.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  )
                else
                  _AttendeeList(
                    people: _organizerFirst(people, event.createdBy),
                    organizerUid: event.createdBy,
                    myUid: myUid,
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  List<UserProfile> _organizerFirst(List<UserProfile> people, String uid) {
    return [
      ...people.where((p) => p.uid == uid),
      ...people.where((p) => p.uid != uid),
    ];
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.event, required this.going});

  final CampusEvent event;
  final int going;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cover,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            event.title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(
                Icons.people_outline,
                size: 16,
                color: AppColors.tagGreenText,
              ),
              const SizedBox(width: 6),
              Text(
                '$going going · Capacity ${event.capacity}',
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.tagGreenText,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AttendeeList extends StatelessWidget {
  const _AttendeeList({
    required this.people,
    required this.organizerUid,
    required this.myUid,
  });

  final List<UserProfile> people;
  final String organizerUid;
  final String? myUid;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          for (var i = 0; i < people.length; i++) ...[
            if (i > 0)
              const Divider(
                height: 1,
                indent: 16,
                endIndent: 16,
                color: AppColors.border,
              ),
            _rowFor(people[i]),
          ],
        ],
      ),
    );
  }

  _AttendeeRow _rowFor(UserProfile person) {
    final isMe = person.uid == myUid;
    final isOrganizer = person.uid == organizerUid;
    final name = person.name.isEmpty ? 'Student' : person.name;
    final tags = [if (isOrganizer) 'Organizer', if (isMe) 'You'];
    return _AttendeeRow(
      name: isMe ? 'You' : name,
      subtitle: person.subtitle,
      tag: tags.isEmpty ? null : tags.join(' · '),
    );
  }
}

// Shown when the attendees could not be loaded, with a way to try again.
class _AttendeesError extends StatelessWidget {
  const _AttendeesError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 40),
      child: Column(
        children: [
          const Icon(
            Icons.cloud_off_outlined,
            size: 28,
            color: AppColors.error,
          ),
          const SizedBox(height: AppSpacing.md),
          const Text(
            'Could not load the attendees. Check your connection and try again.',
            textAlign: TextAlign.center,
            style: AppTextStyles.caption,
          ),
          const SizedBox(height: AppSpacing.md),
          OutlinedButton(onPressed: onRetry, child: const Text('Try again')),
        ],
      ),
    );
  }
}

class _AttendeeRow extends StatelessWidget {
  const _AttendeeRow({required this.name, required this.subtitle, this.tag});

  final String name;
  final String subtitle;
  final String? tag;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          InitialsAvatar(name: name),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (tag != null)
            Text(
              tag!,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppColors.tagGreenText,
              ),
            ),
        ],
      ),
    );
  }
}
