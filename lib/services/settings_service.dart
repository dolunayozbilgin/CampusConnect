import 'package:shared_preferences/shared_preferences.dart';

// Small settings kept on the device with SharedPreferences.
class SettingsService {
  static const _categoryKey = 'feed_category';
  static const _recentKey = 'recent_searches';
  static const maxRecentSearches = 5;

  // The feed category the user picked last time, 'All' if there is none.
  Future<String> loadCategory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_categoryKey) ?? 'All';
    } catch (e) {
      return 'All';
    }
  }

  Future<void> saveCategory(String category) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_categoryKey, category);
    } catch (e) {
      // Not saving a setting should never break the feed.
    }
  }

  // Searches the user ran on the feed, newest first. Bad or missing saved
  // data gives an empty list.
  Future<List<String>> loadRecentSearches() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getStringList(_recentKey) ?? [];
      return saved
          .where((search) => search.trim().isNotEmpty)
          .take(maxRecentSearches)
          .toList();
    } catch (e) {
      return [];
    }
  }

  // Moves the search to the front of the list and returns the new list.
  Future<List<String>> addRecentSearch(String search) async {
    final text = search.trim();
    final list = await loadRecentSearches();
    if (text.isEmpty) return list;

    list.removeWhere((old) => old.toLowerCase() == text.toLowerCase());
    list.insert(0, text);
    final updated = list.take(maxRecentSearches).toList();

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_recentKey, updated);
    } catch (e) {
      // The list still shows for this session even if saving failed.
    }
    return updated;
  }

  Future<void> clearRecentSearches() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_recentKey);
    } catch (e) {
      // Nothing to clear.
    }
  }

  // Removes all saved per-user feed preferences when signing out so the next
  // account on the same device starts from a clean slate.
  Future<void> clearAll() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_categoryKey);
      await prefs.remove(_recentKey);
    } catch (e) {
      // Failing to clear preferences should not block sign out.
    }
  }
}
