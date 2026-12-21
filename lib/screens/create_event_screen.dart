import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../models/campus_event.dart';
import '../services/event_service.dart';
import '../utils/app_colors.dart';
import '../widgets/event_cover.dart';
import 'event_details_screen.dart';

class CreateEventScreen extends StatefulWidget {
  const CreateEventScreen({super.key, this.event, this.pickCover});

  /// When set, the form opens in Edit Event mode for this event and pops
  /// with the updated (or cancelled) event, or with [EventDeleted].
  final CampusEvent? event;

  /// Picks the cover photo and returns its bytes, or null if the organizer
  /// closed the picker. The app opens the phone's gallery; tests pass a fake.
  final Future<Uint8List?> Function()? pickCover;

  @override
  State<CreateEventScreen> createState() => _CreateEventScreenState();
}

// What Edit Event pops with after the organizer deleted the event, so Event
// Details knows to close too.
class EventDeleted {
  const EventDeleted(this.title);

  final String title;
}

class _CreateEventScreenState extends State<CreateEventScreen> {
  static const _categories = [
    'Arts',
    'Social',
    'Sports',
    'Academic',
    'Volunteering',
  ];
  static const _locations = ['FENS', 'FASS', 'FMAN', 'IC', 'UC', 'Other'];

  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _capacityController = TextEditingController();
  final _locationDetailsController = TextEditingController();
  final _dateController = TextEditingController();
  final _startController = TextEditingController();
  final _endController = TextEditingController();

  String? _category;
  String? _location;
  DateTime? _date;
  TimeOfDay? _start;
  TimeOfDay? _end;
  String _coverUrl = '';
  late final String _initialSnapshot;
  // True while a save, publish or cancel request is running.
  bool _saving = false;

  // main.dart provides the Firestore service. Tests build the screen without
  // it, so they fall back to the sample events.
  late final EventService _service =
      Provider.of<EventService?>(context, listen: false) ??
      SampleEventService();

  // Asked for once, so a second Publish after a failure does not create a
  // duplicate event.
  late final String _newEventId = _service.newEventId();

  bool get _isEditing => widget.event != null;
  int get _going => widget.event?.going ?? 0;

  @override
  void initState() {
    super.initState();
    final event = widget.event;
    if (event != null) _fillFrom(event);
    _initialSnapshot = _snapshot;
  }

  void _fillFrom(CampusEvent event) {
    _titleController.text = event.title;
    _descriptionController.text = event.description;
    _capacityController.text = '${event.capacity}';
    _category = _categories.contains(event.category) ? event.category : null;
    _date = event.day;
    _dateController.text = _formatDate(event.day);
    _coverUrl = event.imageUrl;

    // "16:00–18:00" -> two TimeOfDay values
    final times = event.timeRange.split('–');
    if (times.length == 2) {
      _start = _parseTime(times[0]);
      _end = _parseTime(times[1]);
      if (_start != null) _startController.text = _formatTime(_start!);
      if (_end != null) _endController.text = _formatTime(_end!);
    }

    // "FENS, Room 204" -> FENS + "Room 204"; anything else goes under Other.
    final comma = event.location.indexOf(', ');
    final head = comma == -1
        ? event.location
        : event.location.substring(0, comma);
    if (_locations.contains(head)) {
      _location = head;
      _locationDetailsController.text = comma == -1
          ? ''
          : event.location.substring(comma + 2);
    } else {
      _location = 'Other';
      _locationDetailsController.text = event.location;
    }
  }

  TimeOfDay? _parseTime(String text) {
    final parts = text.trim().split(':');
    if (parts.length != 2) return null;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return null;
    return TimeOfDay(hour: hour, minute: minute);
  }

  // Everything the form holds, as one string, so we can tell if it changed.
  String get _snapshot => [
    _titleController.text.trim(),
    _descriptionController.text.trim(),
    _capacityController.text.trim(),
    _locationDetailsController.text.trim(),
    _category,
    _location,
    _dateController.text,
    _startController.text,
    _endController.text,
    _coverUrl,
  ].join('|');

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _capacityController.dispose();
    _locationDetailsController.dispose();
    _dateController.dispose();
    _startController.dispose();
    _endController.dispose();
    super.dispose();
  }

  bool get _hasChanges => _snapshot != _initialSnapshot;

  String _two(int n) => n.toString().padLeft(2, '0');
  String _formatTime(TimeOfDay t) => '${_two(t.hour)}:${_two(t.minute)}';
  String _formatDate(DateTime d) =>
      '${_two(d.day)} / ${_two(d.month)} / ${d.year}';

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    // An event being edited may already be in the past; the picker needs
    // its first selectable day to be on or before the initial one.
    final first = _date != null && _date!.isBefore(today) ? _date! : today;
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? today,
      firstDate: first,
      lastDate: DateTime(now.year + 1, 12, 31),
    );
    if (picked == null) return;
    setState(() {
      _date = picked;
      _dateController.text = _formatDate(picked);
    });
  }

  Future<void> _pickTime({required bool isStart}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: (isStart ? _start : _end) ?? TimeOfDay.now(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked == null) return;
    setState(() {
      if (isStart) {
        _start = picked;
        _startController.text = _formatTime(picked);
      } else {
        _end = picked;
        _endController.text = _formatTime(picked);
      }
    });
  }

  String? _required(String? value, String message) {
    if (value == null || value.trim().isEmpty) return message;
    return null;
  }

  String? _validateCapacity(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Enter a capacity';
    final number = int.tryParse(text);
    if (number == null || number < 1) return 'Use a whole number above 0';
    if (number < _going) return 'At least $_going';
    return null;
  }

  String? _validateEndTime(String? value) {
    if (_end == null) return 'Pick an end time';
    // Start-time errors are shown on their own field.
    if (_start == null) return null;
    final startMinutes = _start!.hour * 60 + _start!.minute;
    final endMinutes = _end!.hour * 60 + _end!.minute;
    if (endMinutes <= startMinutes) return 'End must be after start';
    return null;
  }

  String get _timeRange => '${_formatTime(_start!)}–${_formatTime(_end!)}';

  String get _fullLocation {
    final details = _locationDetailsController.text.trim();
    return details.isEmpty ? _location! : '$_location, $details';
  }

  // Runs one write with the buttons disabled. Returns false and shows the
  // reason when it fails, so the form stays open with the user's input.
  Future<bool> _run(Future<void> Function() write) async {
    setState(() => _saving = true);
    try {
      await write();
      return true;
    } on EventWriteFailure catch (failure) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(failure.message)));
      }
      return false;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _saveChanges() async {
    if (!_formKey.currentState!.validate()) return;

    final updated = widget.event!.copyWith(
      title: _titleController.text.trim(),
      category: _category,
      day: _date,
      timeRange: _timeRange,
      location: _fullLocation,
      capacity: int.parse(_capacityController.text.trim()),
      imageUrl: _coverUrl.isEmpty ? defaultCoverFor(_category) : _coverUrl,
      description: _descriptionController.text.trim(),
    );
    final saved = await _run(() => _service.updateEvent(updated));
    if (!saved || !mounted) return;
    // Navigator.pop skips the PopScope guard, so no discard prompt here.
    Navigator.pop(context, updated);
  }

  Future<void> _confirmCancelEvent() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Cancel ${widget.event!.title}?'),
        content: Text(
          _going == 1
              ? '1 attendee will see this event as cancelled.'
              : '$_going attendees will see this event as cancelled.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Keep event'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Cancel event'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final saved = await _run(() => _service.cancelEvent(widget.event!.id));
    if (!saved || !mounted) return;
    Navigator.pop(context, widget.event!.copyWith(isCancelled: true));
  }

  Future<void> _confirmDeleteEvent() async {
    final event = widget.event!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Delete ${event.title}?'),
        content: const Text(
          'The event is removed for everyone, including its attendees. '
          'This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Keep event'),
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

    final deleted = await _run(() => _service.deleteEvent(event.id));
    if (!deleted || !mounted) return;
    Navigator.pop(context, EventDeleted(event.title));
  }

  Future<void> _publish() async {
    if (!_formKey.currentState!.validate()) return;

    // The service fills in the organizer, host and first attendee.
    final draft = CampusEvent(
      id: _newEventId,
      title: _titleController.text.trim(),
      category: _category!,
      day: _date!,
      timeRange: _timeRange,
      location: _fullLocation,
      going: 0,
      capacity: int.parse(_capacityController.text.trim()),
      imageUrl: _coverUrl.isEmpty ? defaultCoverFor(_category) : _coverUrl,
      initials: const [],
      description: _descriptionController.text.trim(),
      host: '',
    );
    late final CampusEvent event;
    final saved = await _run(() async {
      event = await _service.createEvent(draft);
    });
    if (!saved || !mounted) return;

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => EventDetailsScreen(
          event: event,
          banner: SuccessBanner(
            title: 'Event published',
            message: '${event.title} is now on the Event Feed.',
          ),
        ),
      ),
    );
  }

  Future<void> _confirmDiscard() async {
    final discard = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Discard changes?'),
        content: const Text(
          'You have unsaved event changes. Discarding will restore the last '
          'saved version.',
        ),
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
    if (discard == true && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_hasChanges,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmDiscard();
      },
      child: Scaffold(
        appBar: AppBar(
          centerTitle: false,
          titleSpacing: 0,
          title: Text(
            _isEditing ? 'Edit Event' : 'Create Event',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          backgroundColor: AppColors.background,
          scrolledUnderElevation: 0,
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _isEditing
                        ? 'Update your event · * Required fields'
                        : 'Bring your campus together · * Required fields',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),

                  const _Label('Event title *'),
                  TextFormField(
                    controller: _titleController,
                    textCapitalization: TextCapitalization.sentences,
                    onChanged: (_) => setState(() {}),
                    validator: (v) => _required(v, 'Give your event a name'),
                    decoration: const InputDecoration(
                      hintText: 'Give your event a name',
                    ),
                  ),
                  const SizedBox(height: 16),

                  const _Label('Description *'),
                  TextFormField(
                    controller: _descriptionController,
                    minLines: 3,
                    maxLines: 5,
                    textCapitalization: TextCapitalization.sentences,
                    onChanged: (_) => setState(() {}),
                    validator: (v) => _required(v, 'Add a short description'),
                    decoration: const InputDecoration(
                      hintText: 'What should students know?',
                    ),
                  ),
                  const SizedBox(height: 16),

                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const _Label('Category *'),
                            DropdownButtonFormField<String>(
                              initialValue: _category,
                              isExpanded: true,
                              hint: const Text('Select category'),
                              items: [
                                for (final c in _categories)
                                  DropdownMenuItem(value: c, child: Text(c)),
                              ],
                              onChanged: (v) => setState(() => _category = v),
                              validator: (v) =>
                                  v == null ? 'Pick a category' : null,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const _Label('Date *'),
                            TextFormField(
                              controller: _dateController,
                              readOnly: true,
                              onTap: _pickDate,
                              validator: (_) =>
                                  _date == null ? 'Pick a date' : null,
                              decoration: const InputDecoration(
                                hintText: 'DD / MM / YYYY',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const _Label('Start time *'),
                            TextFormField(
                              controller: _startController,
                              readOnly: true,
                              onTap: () => _pickTime(isStart: true),
                              validator: (_) =>
                                  _start == null ? 'Pick a start time' : null,
                              decoration: const InputDecoration(
                                hintText: 'HH : MM',
                                suffixIcon: Icon(Icons.schedule, size: 20),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const _Label('End time *'),
                            TextFormField(
                              controller: _endController,
                              readOnly: true,
                              onTap: () => _pickTime(isStart: false),
                              validator: _validateEndTime,
                              decoration: const InputDecoration(
                                hintText: 'HH : MM',
                                suffixIcon: Icon(Icons.schedule, size: 20),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 3,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const _Label('Location *'),
                            DropdownButtonFormField<String>(
                              initialValue: _location,
                              isExpanded: true,
                              hint: const Text('Select campus location'),
                              items: [
                                for (final l in _locations)
                                  DropdownMenuItem(value: l, child: Text(l)),
                              ],
                              onChanged: (v) => setState(() => _location = v),
                              validator: (v) =>
                                  v == null ? 'Pick a location' : null,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const _Label('Capacity *'),
                            TextFormField(
                              controller: _capacityController,
                              keyboardType: TextInputType.number,
                              onChanged: (_) => setState(() {}),
                              validator: _validateCapacity,
                              decoration: const InputDecoration(
                                hintText: 'e.g. 20',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  const _Label('Location details'),
                  TextFormField(
                    controller: _locationDetailsController,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      hintText: 'e.g. Room 204 (optional)',
                    ),
                  ),
                  if (_going > 0) ...[
                    const SizedBox(height: 8),
                    Text(
                      '$_going ${_going == 1 ? 'student' : 'students'} '
                      'going. Capacity must be at least $_going.',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.tagGreenText,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),

                  const _Label('Cover image (optional)'),
                  if (_coverUrl.isEmpty)
                    _UploadCoverTile(onTap: _pickCover)
                  else
                    _CurrentCoverTile(
                      url: _coverUrl,
                      onReplace: _pickCover,
                      onRemove: () => setState(() => _coverUrl = ''),
                    ),
                  if (_isEditing) ...[
                    const SizedBox(height: 20),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: _saving ? null : _confirmCancelEvent,
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.error,
                          padding: EdgeInsets.zero,
                        ),
                        child: const Text('Cancel event'),
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: _saving ? null : _confirmDeleteEvent,
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.error,
                          padding: EdgeInsets.zero,
                        ),
                        child: const Text('Delete event'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: _isEditing
                ? Row(
                    children: [
                      // Sized to its label; Save changes takes the rest.
                      OutlinedButton(
                        // maybePop goes through the PopScope guard.
                        onPressed: () => Navigator.maybePop(context),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 50),
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: const Text('Discard'),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          onPressed: _saving ? null : _saveChanges,
                          child: Text(_saving ? 'Saving...' : 'Save changes'),
                        ),
                      ),
                    ],
                  )
                : FilledButton.icon(
                    onPressed: _saving ? null : _publish,
                    icon: _saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.arrow_forward, size: 18),
                    label: Text(_saving ? 'Publishing...' : 'Publish event'),
                  ),
          ),
        ),
      ),
    );
  }

  // Lets the organizer pick a cover photo from the phone. The photo is shrunk
  // and kept as a data URL in the event's imageUrl, so it is saved to
  // Firestore together with the rest of the event.
  Future<void> _pickCover() async {
    try {
      final bytes = await (widget.pickCover ?? _pickFromGallery)();
      if (bytes == null || !mounted) return;
      if (bytes.length > maxCoverBytes) {
        _showCoverMessage(
          'That photo is too large. Please choose another one.',
        );
        return;
      }
      setState(() {
        _coverUrl = 'data:image/jpeg;base64,${base64Encode(bytes)}';
      });
    } catch (_) {
      if (mounted) _showCoverMessage('Could not open your photos. Try again.');
    }
  }

  // Opens the gallery and shrinks the photo so it fits in one Firestore
  // document next to the event's other fields.
  static Future<Uint8List?> _pickFromGallery() async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 900,
      maxHeight: 900,
      imageQuality: 60,
    );
    return file?.readAsBytes();
  }

  void _showCoverMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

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

class _UploadCoverTile extends StatelessWidget {
  const _UploadCoverTile({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: const BorderSide(color: AppColors.border),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Icon(
                Icons.add_photo_alternate_outlined,
                size: 22,
                color: AppColors.textSecondary,
              ),
              SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Upload cover image',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'JPG or PNG · Optional',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CurrentCoverTile extends StatelessWidget {
  const _CurrentCoverTile({
    required this.url,
    required this.onReplace,
    required this.onRemove,
  });

  final String url;
  final VoidCallback onReplace;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.only(left: 14, right: 4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              width: 44,
              height: 44,
              child: EventCover(url: url, height: 44),
            ),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'Current cover',
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
          ),
          TextButton(onPressed: onReplace, child: const Text('Replace')),
          TextButton(
            onPressed: onRemove,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.textSecondary,
            ),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
  }
}

// The largest cover photo we keep. A Firestore document holds at most 1 MB,
// and the photo is stored inside the event document as base64 text.
const maxCoverBytes = 600 * 1024;

// When the organizer adds no cover photo, the event gets one that matches its
// category, so the feed never shows an empty cover.
const _defaultCovers = {
  'Arts':
      'https://images.unsplash.com/photo-1489599849927-2ee91cede3ba?auto=format&fit=crop&w=900&h=600&q=70',
  'Social':
      'https://images.unsplash.com/photo-1529156069898-49953e39b3ac?auto=format&fit=crop&w=900&h=600&q=70',
  'Sports':
      'https://images.unsplash.com/photo-1476480862126-209bfaa8edc8?auto=format&fit=crop&w=900&h=600&q=70',
  'Academic':
      'https://images.unsplash.com/photo-1434030216411-0b793f4b4173?auto=format&fit=crop&w=900&h=600&q=70',
  'Volunteering':
      'https://images.unsplash.com/photo-1559027615-cd4628902d4a?auto=format&fit=crop&w=900&h=600&q=70',
};

String defaultCoverFor(String? category) =>
    _defaultCovers[category] ?? _defaultCovers['Social']!;
