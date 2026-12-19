import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/campus_event.dart';
import '../models/event_comment.dart';
import '../providers/joined_events_provider.dart';
import '../services/attendance_service.dart';
import '../services/comment_service.dart';
import '../utils/app_colors.dart';
import '../widgets/event_cover.dart';
import '../widgets/event_date_tile.dart';
import '../widgets/event_tag.dart';
import '../widgets/initials_avatar.dart';
import 'attendees_screen.dart';
import 'create_event_screen.dart';
import 'discussion_screen.dart';

class EventDetailsScreen extends StatefulWidget {
  const EventDetailsScreen({super.key, required this.event, this.banner});

  final CampusEvent event;
  // Optional success banner to show on open, e.g. right after publishing.
  final SuccessBanner? banner;

  @override
  State<EventDetailsScreen> createState() => _EventDetailsScreenState();
}

class _EventDetailsScreenState extends State<EventDetailsScreen> {
  late int _going;
  // Edit Event can hand back a changed copy, so keep our own reference.
  late CampusEvent _event;
  SuccessBanner? _banner;
  // True while a join or leave request is running.
  bool _busy = false;
  StreamSubscription<CampusEvent?>? _liveEvent;

  @override
  void initState() {
    super.initState();
    _event = widget.event;
    _banner = widget.banner;
    _going = _event.going;

    // Follow the event in Firestore, so the going count changes as soon as
    // anyone joins or leaves, not only this user.
    _liveEvent = context
        .read<JoinedEventsProvider>()
        .eventUpdates(_event)
        .listen((live) {
          if (live == null || !mounted) return;
          setState(() {
            _event = live;
            _going = live.going;
          });
        }, onError: (_) {});
  }

  @override
  void dispose() {
    _liveEvent?.cancel();
    super.dispose();
  }

  bool get _isFull => _going >= _event.capacity;

  // The live comment count from Firestore. It updates by itself when someone
  // posts or deletes a comment on the Discussion screen.
  late final Stream<List<EventComment>> _comments = context
      .read<CommentService>()
      .watchComments(widget.event.id);

  String _commentLabel(AsyncSnapshot<List<EventComment>> snapshot) {
    if (snapshot.hasError) return 'Unavailable';
    if (!snapshot.hasData) return '...';
    final count = snapshot.data!.length;
    return count == 1 ? '1 comment' : '$count comments';
  }

  Future<void> _manageEvent() async {
    final result = await Navigator.push<Object>(
      context,
      MaterialPageRoute(builder: (_) => CreateEventScreen(event: _event)),
    );
    if (!mounted) return;

    if (result is EventDeleted) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('${result.title} was deleted')));
      return;
    }
    if (result is! CampusEvent) return;
    final updated = result;

    if (updated.isCancelled) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text('${updated.title} was cancelled')),
        );
      return;
    }

    setState(() {
      _event = updated;
      _banner = SuccessBanner(
        title: 'Event updated',
        message: '${updated.title} has been saved.',
      );
    });
  }

  Future<void> _confirmLeave() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Leave ${_event.title}?'),
        content: const Text(
          'Your spot will be released. You can join again if places are '
          'still available.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Stay going'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Leave event'),
          ),
        ],
      ),
    );
    if (leave == true && mounted) _toggleJoin();
  }

  Future<void> _toggleJoin() async {
    // Grab these before the await, the screen may be closed by then.
    final provider = context.read<JoinedEventsProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final joining = !provider.isJoined(_event);

    setState(() => _busy = true);
    String message;
    try {
      if (joining) {
        await provider.join(_event);
      } else {
        await provider.leave(_event);
      }
      // No need to change _going here: the live event brings the new count.
      message = joining
          ? 'You joined ${_event.title}'
          : 'You left ${_event.title}';
    } on AttendanceFailure catch (failure) {
      message = failure.message;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final event = _event;
    final joined = context.watch<JoinedEventsProvider>().isJoined(event);
    final hostName = event.host.trim().isEmpty
        ? 'Campus organizer'
        : event.host.trim();
    final hostInitials = initialsOf(hostName);

    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        titleSpacing: 0,
        title: const Text(
          'Event Details',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
        ),
        backgroundColor: AppColors.background,
        scrolledUnderElevation: 0,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_banner != null) ...[
                _SuccessBannerView(
                  banner: _banner!,
                  onClose: () => setState(() => _banner = null),
                ),
                const SizedBox(height: 12),
              ],
              if (event.isCancelled) ...[
                const _CancelledNotice(),
                const SizedBox(height: 12),
              ],
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: SizedBox(
                  height: 200,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      EventCover(url: event.imageUrl, height: 200),
                      Positioned(
                        left: 12,
                        top: 12,
                        child: EventDateTile(day: event.day),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  EventTag(
                    label: event.category.toUpperCase(),
                    background: AppColors.tagGreen,
                    foreground: AppColors.tagGreenText,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                event.title,
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                event.description,
                style: const TextStyle(
                  fontSize: 15,
                  height: 1.5,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  children: [
                    _InfoRow(
                      icon: Icons.calendar_today_outlined,
                      text: formatEventDay(event.day),
                      subtitle: event.timeRange,
                    ),
                    _InfoRow(
                      icon: Icons.location_on_outlined,
                      text: event.location,
                    ),
                    _InfoRow(
                      icon: Icons.people_outline,
                      text: '$_going / ${event.capacity} going',
                      trailing: EventTag(
                        label: _isFull
                            ? 'Full'
                            : '${event.capacity - _going} spots left',
                        background: AppColors.tagAmber,
                        foreground: AppColors.tagAmberText,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: AppColors.tagGreen,
                    child: Text(
                      hostInitials.isEmpty ? '?' : hostInitials,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.tagGreenText,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Organized by',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        Text(
                          hostName,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              _LinkRow(
                icon: Icons.people_outline,
                label: 'Attendees',
                value: '$_going going',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => AttendeesScreen(event: event),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              StreamBuilder<List<EventComment>>(
                stream: _comments,
                builder: (context, snapshot) => _LinkRow(
                  icon: Icons.chat_bubble_outline,
                  label: 'Discussion',
                  value: _commentLabel(snapshot),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => DiscussionScreen(event: event),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: event.isOrganizer
              ? Row(
                  children: [
                    const Icon(
                      Icons.check_circle_outline,
                      size: 20,
                      color: AppColors.tagGreenText,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        event.isCancelled
                            ? 'You cancelled this event'
                            : "You're organizing",
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppColors.tagGreenText,
                        ),
                      ),
                    ),
                    OutlinedButton(
                      onPressed: _manageEvent,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 44),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const Text('Manage event'),
                    ),
                  ],
                )
              // A cancelled event cannot be joined. Someone who had joined
              // can still remove it from My Events, without a confirmation.
              : event.isCancelled
              ? joined
                    ? OutlinedButton.icon(
                        onPressed: _busy ? null : _toggleJoin,
                        icon: _busy
                            ? const _ButtonSpinner(color: AppColors.primary)
                            : const Icon(Icons.close, size: 18),
                        label: const Text('Remove from My Events'),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(50),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      )
                    : FilledButton.icon(
                        onPressed: null,
                        icon: const Icon(Icons.event_busy, size: 18),
                        label: const Text('Event cancelled'),
                      )
              : joined
              ? OutlinedButton.icon(
                  onPressed: _busy ? null : _confirmLeave,
                  icon: _busy
                      ? const _ButtonSpinner(color: AppColors.primary)
                      : const Icon(Icons.check, size: 18),
                  label: const Text('Joined · Leave'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(50),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                )
              : FilledButton.icon(
                  onPressed: _isFull || _busy ? null : _toggleJoin,
                  icon: _busy
                      ? const _ButtonSpinner(color: Colors.white)
                      : Icon(_isFull ? Icons.block : Icons.add, size: 18),
                  label: Text(
                    _busy
                        ? 'Joining...'
                        : _isFull
                        ? 'Event is full'
                        : 'Join event',
                  ),
                ),
        ),
      ),
    );
  }
}

// Red notice at the top of a cancelled event. The event stays visible so
// people who joined find out, but it can no longer be joined.
class _CancelledNotice extends StatelessWidget {
  const _CancelledNotice();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.08),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.4)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Row(
        children: [
          Icon(Icons.event_busy, size: 20, color: AppColors.error),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'This event was cancelled by the organizer.',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.error,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// Small loading circle that fits where the button icon normally is.
class _ButtonSpinner extends StatelessWidget {
  const _ButtonSpinner({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 18,
      height: 18,
      child: CircularProgressIndicator(strokeWidth: 2, color: color),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.text,
    this.subtitle,
    this.trailing,
  });

  final IconData icon;
  final String text;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppColors.textSecondary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  text,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textPrimary,
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class _LinkRow extends StatelessWidget {
  const _LinkRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.value,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final String? value;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
          child: Row(
            children: [
              Icon(icon, size: 20, color: AppColors.textSecondary),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (value != null)
                Text(
                  value!,
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppColors.textSecondary,
                  ),
                ),
              const SizedBox(width: 6),
              const Icon(
                Icons.chevron_right,
                size: 20,
                color: AppColors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SuccessBanner {
  const SuccessBanner({required this.title, required this.message});

  final String title;
  final String message;
}

class _SuccessBannerView extends StatelessWidget {
  const _SuccessBannerView({required this.banner, required this.onClose});

  final SuccessBanner banner;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
      decoration: BoxDecoration(
        color: AppColors.tagGreen,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 1),
            child: Icon(Icons.check, size: 18, color: AppColors.tagGreenText),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  banner.title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.tagGreenText,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  banner.message,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.tagGreenText,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onClose,
            icon: const Icon(Icons.close, size: 18),
            color: AppColors.tagGreenText,
            visualDensity: VisualDensity.compact,
            tooltip: 'Dismiss',
          ),
        ],
      ),
    );
  }
}
