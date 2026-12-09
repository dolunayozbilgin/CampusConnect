import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/campus_event.dart';
import '../models/event_comment.dart';
import '../providers/auth_provider.dart';
import '../providers/comments_provider.dart';
import '../providers/profile_provider.dart';
import '../services/comment_service.dart';
import '../utils/app_colors.dart';
import '../widgets/initials_avatar.dart';

// Comments live in Firestore under events/{eventId}/comments. This screen
// creates a CommentsProvider for the event while it is open.
class DiscussionScreen extends StatelessWidget {
  const DiscussionScreen({super.key, required this.event});

  final CampusEvent event;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) =>
          CommentsProvider(context.read<CommentService>(), event.id),
      child: _DiscussionView(event: event),
    );
  }
}

class _DiscussionView extends StatefulWidget {
  const _DiscussionView({required this.event});

  final CampusEvent event;

  @override
  State<_DiscussionView> createState() => _DiscussionViewState();
}

class _DiscussionViewState extends State<_DiscussionView> {
  final _commentController = TextEditingController();
  // True while a new comment is being sent.
  bool _posting = false;

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  bool get _canPost => !_posting && _commentController.text.trim().isNotEmpty;

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  // The name shown on the comment: the profile name, then the account name.
  String _authorName() {
    final profileName = context.read<ProfileProvider>().profile?.name ?? '';
    if (profileName.isNotEmpty) return profileName;
    final accountName = context.read<AuthProvider>().user?.displayName ?? '';
    return accountName.isNotEmpty ? accountName : 'Student';
  }

  Future<void> _post() async {
    if (!_canPost) return;
    final user = context.read<AuthProvider>().user;
    if (user == null) return;
    final comments = context.read<CommentsProvider>();

    setState(() => _posting = true);
    try {
      await comments.add(
        text: _commentController.text,
        authorId: user.uid,
        authorName: _authorName(),
      );
    } on Exception {
      if (!mounted) return;
      setState(() => _posting = false);
      _showMessage('Could not post your comment. Try again.');
      return;
    }
    if (!mounted) return;
    _commentController.clear();
    FocusScope.of(context).unfocus();
    setState(() => _posting = false);
    _showMessage('Comment posted');
  }

  Future<void> _delete(EventComment comment) async {
    final comments = context.read<CommentsProvider>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete your comment?'),
        content: Text(
          'This comment will be removed from ${widget.event.title}. '
          'This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Keep comment'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await comments.delete(comment);
    } on Exception {
      if (mounted) _showMessage('Could not delete the comment. Try again.');
      return;
    }
    if (mounted) _showMessage('Comment deleted');
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CommentsProvider>();
    final myUid = context.watch<AuthProvider>().user?.uid;
    final comments = provider.comments;
    final ready = !provider.isLoading && provider.error == null;
    final count = comments.length;
    final countLabel = count == 1 ? '1 comment' : '$count comments';

    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        titleSpacing: 0,
        title: const Text(
          'Discussion',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
        ),
        backgroundColor: AppColors.background,
        scrolledUnderElevation: 0,
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                children: [
                  Text(
                    widget.event.title,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    ready
                        ? '$countLabel · Be respectful and stay on topic.'
                        : 'Be respectful and stay on topic.',
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (provider.isLoading)
                    const Padding(
                      padding: EdgeInsets.only(top: 32),
                      child: Center(
                        child: CircularProgressIndicator(
                          color: AppColors.primary,
                        ),
                      ),
                    )
                  else if (provider.error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 32),
                      child: Column(
                        children: [
                          Text(
                            provider.error!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: provider.retry,
                            child: const Text('Try again'),
                          ),
                        ],
                      ),
                    )
                  else if (comments.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: 32),
                      child: Text(
                        'No comments yet. Start the conversation.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    )
                  else
                    for (final comment in comments) ...[
                      _CommentCard(
                        comment: comment,
                        // Only your own comments get a Delete button.
                        onDelete: comment.isBy(myUid)
                            ? () => _delete(comment)
                            : null,
                      ),
                      const SizedBox(height: 10),
                    ],
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              decoration: const BoxDecoration(
                color: AppColors.background,
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Your comment',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _commentController,
                    minLines: 1,
                    maxLines: 4,
                    maxLength: 500,
                    textCapitalization: TextCapitalization.sentences,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      hintText: 'Write a comment...',
                      counterText: '',
                    ),
                  ),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    // Disabled while the field is empty or a post is running.
                    onPressed: _canPost ? _post : null,
                    icon: _posting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.send_outlined, size: 18),
                    label: const Text('Post comment'),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Comments are visible to everyone on this event.',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CommentCard extends StatelessWidget {
  const _CommentCard({required this.comment, this.onDelete});

  final EventComment comment;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              InitialsAvatar(name: comment.authorName, radius: 16),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      comment.authorName,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      comment.createdAt == null
                          ? 'Just now'
                          : formatShortDayTime(comment.createdAt!),
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (onDelete != null)
                TextButton(
                  onPressed: onDelete,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.error,
                    visualDensity: VisualDensity.compact,
                  ),
                  child: const Text('Delete'),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Text(
              comment.text,
              style: const TextStyle(fontSize: 14, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}
