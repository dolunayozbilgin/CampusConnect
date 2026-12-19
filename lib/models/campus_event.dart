class CampusEvent {
  const CampusEvent({
    required this.id,
    required this.title,
    required this.category,
    required this.day,
    required this.timeRange,
    required this.location,
    required this.going,
    required this.capacity,
    required this.imageUrl,
    required this.initials,
    required this.description,
    required this.host,
    this.isOrganizer = false,
    this.isCancelled = false,
    this.createdBy = '',
    this.attendeeIds = const [],
  });

  // Builds an event from a Firestore document. Missing fields get safe defaults.
  factory CampusEvent.fromMap(
    String id,
    Map<String, dynamic> map, {
    String? uid,
  }) {
    final start = _toDate(map['start']) ?? DateTime.now();
    final end = _toDate(map['end']) ?? start;
    final attendees = map['attendeeIds'] is List
        ? (map['attendeeIds'] as List).whereType<String>().toList()
        : const <String>[];
    final createdBy = _string(map['createdBy']);
    final rawCategory = _string(map['category']);

    return CampusEvent(
      id: id,
      title: _string(map['title']),
      category: rawCategory.isEmpty ? 'Social' : rawCategory,
      day: DateTime(start.year, start.month, start.day),
      timeRange: '${_hhmm(start)}–${_hhmm(end)}',
      location: _string(map['location']),
      going: attendees.length,
      capacity: map['capacity'] is num ? (map['capacity'] as num).toInt() : 0,
      imageUrl: _string(map['imageUrl']),
      initials: const [],
      description: _string(map['description']),
      host: _string(map['hostName']),
      isOrganizer: uid != null && createdBy.isNotEmpty && createdBy == uid,
      isCancelled: map['isCancelled'] is bool
          ? map['isCancelled'] as bool
          : false,
      createdBy: createdBy,
      attendeeIds: attendees,
    );
  }

  // Stays the same through edits, so comments can be keyed by it.
  final String id;
  final String title;
  final String category;
  final DateTime day;
  final String timeRange;
  final String location;
  final int going;
  final int capacity;
  final String imageUrl;
  final String description;
  final String host;
  final List<String> initials;
  // True when the signed-in student created this event.
  final bool isOrganizer;
  final bool isCancelled;
  final String createdBy;
  final List<String> attendeeIds;

  bool get isFull => going >= capacity;

  // Start and end times rebuilt from day + "HH:MM–HH:MM".
  DateTime get start => _withTime(day, timeRange.split('–').first);
  DateTime get end => _withTime(day, timeRange.split('–').last);

  // The shape we save to Firestore (see the schema in the README).
  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'description': description,
      'category': category,
      'location': location,
      'start': start,
      'end': end,
      'capacity': capacity,
      'hostName': host,
      'imageUrl': imageUrl,
      'createdBy': createdBy,
      'isCancelled': isCancelled,
      'attendeeIds': attendeeIds,
    };
  }

  CampusEvent copyWith({
    String? title,
    String? category,
    DateTime? day,
    String? timeRange,
    String? location,
    int? capacity,
    String? imageUrl,
    String? description,
    bool? isCancelled,
  }) {
    return CampusEvent(
      id: id,
      title: title ?? this.title,
      category: category ?? this.category,
      day: day ?? this.day,
      timeRange: timeRange ?? this.timeRange,
      location: location ?? this.location,
      going: going,
      capacity: capacity ?? this.capacity,
      imageUrl: imageUrl ?? this.imageUrl,
      initials: initials,
      description: description ?? this.description,
      host: host,
      isOrganizer: isOrganizer,
      isCancelled: isCancelled ?? this.isCancelled,
      createdBy: createdBy,
      attendeeIds: attendeeIds,
    );
  }
}

String _string(Object? value, [String fallback = '']) =>
    value is String ? value : fallback;

// Firestore gives back a Timestamp, tests may pass a DateTime or a string.
DateTime? _toDate(dynamic value) {
  if (value == null) return null;
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
  try {
    return value.toDate();
  } catch (_) {
    return null;
  }
}

String _hhmm(DateTime time) {
  final hour = time.hour.toString().padLeft(2, '0');
  final minute = time.minute.toString().padLeft(2, '0');
  return '$hour:$minute';
}

DateTime _withTime(DateTime day, String hhmm) {
  final parts = hhmm.trim().split(':');
  final hour = parts.isNotEmpty ? int.tryParse(parts[0]) ?? 0 : 0;
  final minute = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
  return DateTime(day.year, day.month, day.day, hour, minute);
}

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

String formatEventDay(DateTime day) {
  final weekday = _weekdays[day.weekday - 1];
  final month = _months[day.month - 1];
  return '$weekday ${day.day} $month ${day.year}';
}

String eventMonthLabel(DateTime day) {
  return _months[day.month - 1].toUpperCase();
}

// "16 Nov · 10:30"
String formatShortDayTime(DateTime time) {
  final hour = time.hour.toString().padLeft(2, '0');
  final minute = time.minute.toString().padLeft(2, '0');
  return '${time.day} ${_months[time.month - 1]} · $hour:$minute';
}
