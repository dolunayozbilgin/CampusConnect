import '../models/campus_event.dart';

// Sample events. The feed uses them until Firestore is connected, and they
// are also the data we will seed into the 'events' collection.
final List<CampusEvent> sampleEvents = [
  CampusEvent(
    id: 'film-night',
    title: 'Campus Film Night',
    category: 'Arts',
    day: DateTime(2026, 12, 16),
    timeRange: '19:00–21:00',
    location: 'Student Union, Room 204',
    going: 20,
    capacity: 20,
    imageUrl: 'https://images.unsplash.com/photo-1489599849927-2ee91cede3ba?auto=format&fit=crop&w=900&h=600&q=70',
    initials: ['DÖ', 'EA', 'DY'],
    description: 'An evening screening of a student-picked classic, with popcorn and a short discussion afterwards.',
    host: 'Film Club',
  ),
  CampusEvent(
    id: 'photo-walk',
    title: 'Photography Walk',
    category: 'Arts',
    day: DateTime(2026, 12, 16),
    timeRange: '16:00–18:00',
    location: 'North Gate',
    going: 12,
    capacity: 20,
    imageUrl: 'https://images.unsplash.com/photo-1452587925148-ce544e77e70d?auto=format&fit=crop&w=900&h=600&q=70',
    initials: ['DY', 'EA', 'KS'],
    description: 'A relaxed walk around campus to practise composition and light. Any camera or phone is welcome.',
    host: 'Photography Society',
  ),
  CampusEvent(
    id: 'campus-5k',
    title: 'Campus 5K',
    category: 'Sports',
    day: DateTime(2026, 12, 19),
    timeRange: '08:00–09:30',
    location: 'North Gate',
    going: 14,
    capacity: 40,
    imageUrl: 'https://images.unsplash.com/photo-1476480862126-209bfaa8edc8?auto=format&fit=crop&w=900&h=600&q=70',
    initials: ['AG', 'SK'],
    description: 'A friendly 5K loop around campus for all paces. Water and snacks at the finish line.',
    host: 'Running Club',
  ),
  CampusEvent(
    id: 'study-group',
    title: 'Midterm Study Group',
    category: 'Academic',
    day: DateTime(2026, 12, 17),
    timeRange: '18:00–20:00',
    location: 'Student Union, Room 204',
    going: 9,
    capacity: 16,
    imageUrl: 'https://images.unsplash.com/photo-1434030216411-0b793f4b4173?auto=format&fit=crop&w=900&h=600&q=70',
    initials: ['EA', 'DÖ'],
    description: 'Bring your notes and questions. We split into small groups by course and review together.',
    host: 'CS Student Society',
  ),
  CampusEvent(
    id: 'shelter-visit',
    title: 'Shelter Visit',
    category: 'Volunteering',
    day: DateTime(2026, 12, 20),
    timeRange: '11:00–14:00',
    location: 'North Gate',
    going: 7,
    capacity: 15,
    imageUrl: 'https://images.unsplash.com/photo-1559027615-cd4628902d4a?auto=format&fit=crop&w=900&h=600&q=70',
    initials: ['KS', 'AG', 'SK'],
    description: 'Spend the afternoon helping out at the local animal shelter. Transport from campus is provided.',
    host: 'Volunteering Club',
  ),
];

// Firestore-ready maps of the sample events, for seeding the 'events' collection.
List<Map<String, dynamic>> sampleEventMaps() {
  return sampleEvents.map((event) => event.toMap()).toList();
}
