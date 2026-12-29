import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/campus_event.dart';
import '../models/event_filters.dart';
import '../providers/events_provider.dart';
import '../services/event_service.dart';
import '../services/settings_service.dart';
import '../utils/app_colors.dart';
import '../widgets/attendee_initials.dart';
import '../widgets/event_cover.dart';
import '../widgets/event_date_tile.dart';
import '../widgets/event_tag.dart';
import 'create_event_screen.dart';
import 'event_details_screen.dart';
import 'filters_screen.dart';
import 'my_events_screen.dart';
import 'profile_screen.dart';

class EventFeedScreen extends StatefulWidget {
  const EventFeedScreen({super.key, this.now});

  // The current time, used to hide events that already ended. Tests pass a
  // fixed time so the sample events stay visible on any day.
  final DateTime Function()? now;

  @override
  State<EventFeedScreen> createState() => _EventFeedScreenState();
}

class _EventFeedScreenState extends State<EventFeedScreen> {
  static const _categories = [
    'All',
    'Arts',
    'Social',
    'Sports',
    'Academic',
    'Volunteering',
  ];

  final _searchController = TextEditingController();
  int _tab = 0;
  String _category = 'All';
  String _query = '';
  EventFilters _filters = const EventFilters();
  final _settings = SettingsService();
  List<String> _recent = [];
  // Set once the user picks a category, so the saved one loading late
  // does not replace it.
  bool _pickedCategory = false;

  @override
  void initState() {
    super.initState();
    _loadSavedCategory();
    _loadRecentSearches();
  }

  // Opens the feed on the category the user picked last time.
  Future<void> _loadSavedCategory() async {
    final saved = await _settings.loadCategory();
    if (!mounted || _pickedCategory || !_categories.contains(saved)) return;
    setState(() => _category = saved);
  }

  Future<void> _loadRecentSearches() async {
    final saved = await _settings.loadRecentSearches();
    if (!mounted) return;
    setState(() => _recent = saved);
  }

  Future<void> _saveSearch(String search) async {
    final updated = await _settings.addRecentSearch(search);
    if (!mounted) return;
    setState(() => _recent = updated);
  }

  void _useRecentSearch(String search) {
    _searchController.text = search;
    setState(() => _query = search);
    _saveSearch(search);
  }

  void _clearRecentSearches() {
    setState(() => _recent = []);
    _settings.clearRecentSearches();
  }

  void _selectCategory(String name) {
    _pickedCategory = true;
    setState(() => _category = name);
    _settings.saveCategory(name);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<CampusEvent> _visible(List<CampusEvent> all) {
    final query = _query.trim().toLowerCase();
    final now = (widget.now ?? DateTime.now)();
    return all.where((event) {
      // Cancelled events only show up in My Events.
      if (event.isCancelled) return false;
      // Past events only show up in My Events.
      if (event.end.isBefore(now)) return false;
      final categoryOk = _category == 'All' || event.category == _category;
      if (!categoryOk) return false;
      if (!_filters.matches(event)) return false;
      if (query.isEmpty) return true;
      return event.title.toLowerCase().contains(query) ||
          event.location.toLowerCase().contains(query);
    }).toList();
  }

  void _clearFilters() {
    _searchController.clear();
    _pickedCategory = true;
    setState(() {
      _query = '';
      _category = 'All';
      _filters = const EventFilters();
    });
    _settings.saveCategory('All');
  }

  Future<void> _openFilters() async {
    final chosen = await Navigator.push<EventFilters>(
      context,
      MaterialPageRoute(builder: (_) => FiltersScreen(initial: _filters)),
    );
    // null means the user went back without applying.
    if (chosen != null) {
      setState(() => _filters = chosen);
    }
  }

  @override
  Widget build(BuildContext context) {
    // main.dart provides the Firestore service. Tests build the feed without
    // it, so they fall back to the sample events.
    return ChangeNotifierProvider(
      create: (context) => EventsProvider(
        service: Provider.of<EventService?>(context, listen: false),
      ),
      child: _buildPage(),
    );
  }

  Widget _buildPage() {
    // Keep the feed phone-width on a desktop window so cards and covers
    // don't stretch into a thin strip.
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Scaffold(
          body: SafeArea(
            child: switch (_tab) {
              0 => _buildFeed(),
              1 => const MyEventsScreen(),
              _ => const ProfileScreen(),
            },
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: (index) => setState(() => _tab = index),
            backgroundColor: AppColors.surface,
            indicatorColor: AppColors.primaryLight,
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home),
                label: 'Feed',
              ),
              NavigationDestination(
                icon: Icon(Icons.calendar_today_outlined),
                selectedIcon: Icon(Icons.calendar_today),
                label: 'My Events',
              ),
              NavigationDestination(
                icon: Icon(Icons.person_outline),
                selectedIcon: Icon(Icons.person),
                label: 'Profile',
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFeed() {
    return Consumer<EventsProvider>(
      builder: (context, provider, _) => _buildFeedContent(provider),
    );
  }

  // Last searches as chips under the search box. Tapping one runs it again.
  Widget _buildRecentSearches() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 8, 0),
      child: Row(
        children: [
          const Icon(Icons.history, size: 16, color: AppColors.textSecondary),
          const SizedBox(width: 6),
          Expanded(
            child: SizedBox(
              height: 32,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _recent.length,
                separatorBuilder: (_, _) => const SizedBox(width: 6),
                itemBuilder: (context, index) {
                  final search = _recent[index];
                  return ActionChip(
                    label: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 140),
                      child: Text(search, overflow: TextOverflow.ellipsis),
                    ),
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    onPressed: () => _useRecentSearch(search),
                  );
                },
              ),
            ),
          ),
          TextButton(
            onPressed: _clearRecentSearches,
            child: const Text('Clear'),
          ),
        ],
      ),
    );
  }

  Widget _buildFeedContent(EventsProvider provider) {
    final events = _visible(provider.events);
    final countLabel = provider.isLoading
        ? ''
        : events.length == 1
            ? '1 event'
            : '${events.length} events';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 12, 0),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'Event Feed',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                ),
              ),
              TextButton.icon(
                onPressed: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const CreateEventScreen(),
                    ),
                  );
                  // A published event was added to the list; redraw the feed.
                  if (mounted) setState(() {});
                },
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Create'),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: TextField(
            controller: _searchController,
            onChanged: (value) => setState(() => _query = value),
            onSubmitted: _saveSearch,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Search campus events',
              prefixIcon: const Icon(Icons.search, size: 20),
              suffixIcon: IconButton(
                onPressed: _openFilters,
                tooltip: 'Filters',
                // Blue icon tells the user some filters are on.
                icon: Icon(
                  Icons.tune,
                  size: 20,
                  color: _filters.isActive ? AppColors.primary : null,
                ),
              ),
            ),
          ),
        ),
        if (_query.isEmpty && _recent.isNotEmpty) _buildRecentSearches(),
        const SizedBox(height: 14),
        SizedBox(
          height: 40,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: _categories.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final name = _categories[index];
              final selected = name == _category;
              return ChoiceChip(
                label: Text(name),
                selected: selected,
                showCheckmark: false,
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                labelStyle: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: selected ? AppColors.primary : AppColors.textPrimary,
                ),
                selectedColor: AppColors.primaryLight,
                backgroundColor: AppColors.surface,
                side: BorderSide(
                  color: selected ? AppColors.primaryLight : AppColors.border,
                ),
                onSelected: (_) => _selectCategory(name),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
          child: Row(
            children: [
              const Text(
                'Campus events',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const Spacer(),
              Text(
                countLabel,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        if (provider.isOffline) const _OfflineBanner(),
        Expanded(
          child: provider.isLoading
              ? const Center(child: CircularProgressIndicator())
              : provider.error != null
              ? _FeedError(message: provider.error!, onRetry: provider.retry)
              : provider.events.isEmpty
              ? const _NoEventsYet()
              : events.isEmpty
              ? _EmptyFeed(onClear: _clearFilters)
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                  itemCount: events.length + 1,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    if (index == events.length) {
                      return const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: Text(
                          "You're all caught up. Check back for more events.",
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      );
                    }
                    return _EventCard(event: events[index]);
                  },
                ),
        ),
      ],
    );
  }
}

class _NoEventsYet extends StatelessWidget {
  const _NoEventsYet();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.event_busy_outlined, size: 28, color: AppColors.textHint),
          SizedBox(height: 12),
          Text(
            'No events yet',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          SizedBox(height: 8),
          Text(
            'New campus events will show up here.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _FeedError extends StatelessWidget {
  const _FeedError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.error_outline, size: 28, color: AppColors.error),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 16),
          OutlinedButton(onPressed: onRetry, child: const Text('Try again')),
        ],
      ),
    );
  }
}

class _EmptyFeed extends StatelessWidget {
  const _EmptyFeed({required this.onClear});

  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.search, size: 28, color: AppColors.textHint),
          const SizedBox(height: 12),
          const Text(
            'No events found',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          const Text(
            'Try another search or clear your filters to see upcoming events.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: onClear,
            child: const Text('Clear search & filters'),
          ),
        ],
      ),
    );
  }
}

class _EventCard extends StatelessWidget {
  const _EventCard({required this.event});

  final CampusEvent event;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: AppColors.surface,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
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
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  height: 168,
                  width: double.infinity,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      EventCover(url: event.imageUrl),
                      Positioned(
                        left: 10,
                        bottom: 10,
                        child: EventDateTile(day: event.day),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Flexible(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            event.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        EventTag(
                          label: event.category,
                          background: AppColors.tagGreen,
                          foreground: AppColors.tagGreenText,
                        ),
                      ],
                    ),
                  ),
                  if (event.isFull) ...[
                    const Spacer(),
                    const EventTag(
                      label: 'Full',
                      background: AppColors.tagAmber,
                      foreground: AppColors.tagAmberText,
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              Text(
                '${formatEventDay(event.day)} · ${event.timeRange}',
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  const Icon(
                    Icons.location_on_outlined,
                    size: 16,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      event.location,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  AttendeeInitials(initials: event.initials),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      '${event.going} / ${event.capacity} going',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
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

// Shown while the events come from the phone's cache instead of the server.
class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.primaryLight,
        borderRadius: BorderRadius.circular(10),
      ),
      child: const Row(
        children: [
          Icon(Icons.cloud_off, size: 18, color: AppColors.primary),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              "You're offline. Events may be out of date.",
              style: TextStyle(fontSize: 13, color: AppColors.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}
