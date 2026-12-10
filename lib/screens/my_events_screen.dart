import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/campus_event.dart';
import '../providers/joined_events_provider.dart';
import '../services/attendance_service.dart';
import '../utils/app_colors.dart';
import '../utils/app_spacing.dart';
import '../utils/app_text_styles.dart';
import '../widgets/event_cover.dart';
import '../widgets/event_tag.dart';
import 'event_details_screen.dart';

class MyEventsScreen extends StatefulWidget {
  const MyEventsScreen({super.key});

  @override
  State<MyEventsScreen> createState() => _MyEventsScreenState();
}

class _MyEventsScreenState extends State<MyEventsScreen> {
  @override
  Widget build(BuildContext context) {
    final provider = context.watch<JoinedEventsProvider>();
    final events = provider.events;
    final countLabel = provider.isLoading
        ? 'Loading your events...'
        : events.length == 1
        ? '1 event you joined'
        : '${events.length} events you joined';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: AppSpacing.screenHeader,
          child: Text('My Events', style: AppTextStyles.screenTitle),
        ),
        const SizedBox(height: AppSpacing.xs),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
          child: Text(countLabel, style: AppTextStyles.caption),
        ),
        const SizedBox(height: AppSpacing.md),
        Expanded(
          child: provider.isLoading
              ? const Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                )
              : provider.error != null
              ? _MyEventsError(
                  message: provider.error!,
                  onRetry: provider.retry,
                )
              : events.isEmpty
              ? const _EmptyMyEvents()
              : ListView.separated(
                  padding: AppSpacing.listPadding,
                  itemCount: events.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.md),
                  itemBuilder: (context, index) {
                    return _MyEventCard(
                      event: events[index],
                      onRemove: () => _confirmRemove(events[index]),
                    );
                  },
                ),
        ),
      ],
    );
  }

  void _confirmRemove(CampusEvent event) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Leave this event?'),
          content: Text(
            event.isCancelled
                ? '${event.title} was cancelled by the organizer. '
                      'It will be removed from My Events.'
                : 'You will be removed from ${event.title}.',
            style: AppTextStyles.body,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                _removeEvent(event);
              },
              style: TextButton.styleFrom(foregroundColor: AppColors.error),
              child: const Text('Leave'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _removeEvent(CampusEvent event) async {
    // Grab these before the await, the tab may change in the meantime.
    final provider = context.read<JoinedEventsProvider>();
    final messenger = ScaffoldMessenger.of(context);

    try {
      await provider.leave(event);
    } on AttendanceFailure catch (failure) {
      _showMessage(messenger, failure.message);
      return;
    }

    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Left ${event.title}'),
          action: SnackBarAction(
            label: 'Undo',
            // The list is sorted by date, so the event returns to its place.
            onPressed: () => _undoLeave(provider, messenger, event),
          ),
        ),
      );
  }

  // Undo joins again, which can fail if someone took the last spot meanwhile.
  Future<void> _undoLeave(
    JoinedEventsProvider provider,
    ScaffoldMessengerState messenger,
    CampusEvent event,
  ) async {
    try {
      await provider.join(event);
    } on AttendanceFailure catch (failure) {
      _showMessage(messenger, failure.message);
    }
  }

  void _showMessage(ScaffoldMessengerState messenger, String message) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

class _MyEventCard extends StatelessWidget {
  const _MyEventCard({required this.event, required this.onRemove});

  final CampusEvent event;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: AppColors.surface,
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.border),
      ),
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => EventDetailsScreen(event: event)),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  width: 72,
                  height: 72,
                  child: EventCover(url: event.imageUrl, height: 72),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // The organizer can cancel an event after the user
                    // joined. It stays here so the user finds out.
                    if (event.isCancelled) ...[
                      EventTag(
                        label: 'Cancelled',
                        background: AppColors.error.withValues(alpha: 0.1),
                        foreground: AppColors.error,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                    ],
                    Text(
                      event.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: event.isCancelled
                          ? AppTextStyles.cardTitle.copyWith(
                              color: AppColors.textSecondary,
                              decoration: TextDecoration.lineThrough,
                            )
                          : AppTextStyles.cardTitle,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      '${formatEventDay(event.day)} · ${event.timeRange}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.caption,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      event.location,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.caption,
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: onRemove,
                tooltip: event.isCancelled
                    ? 'Remove from My Events'
                    : 'Leave event',
                icon: const Icon(
                  Icons.close,
                  size: 20,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Shown when the joined events could not be loaded, with a way to try again.
class _MyEventsError extends StatelessWidget {
  const _MyEventsError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.cloud_off_outlined,
            size: 28,
            color: AppColors.error,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            message,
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

class _EmptyMyEvents extends StatelessWidget {
  const _EmptyMyEvents();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.event_busy_outlined, size: 28, color: AppColors.textHint),
          SizedBox(height: AppSpacing.md),
          Text('No events yet', style: AppTextStyles.sectionTitle),
          SizedBox(height: AppSpacing.sm),
          Text(
            'Events you join will show up here.',
            textAlign: TextAlign.center,
            style: AppTextStyles.caption,
          ),
        ],
      ),
    );
  }
}
