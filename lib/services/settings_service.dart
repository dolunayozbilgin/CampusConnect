import 'package:shared_preferences/shared_preferences.dart';

// Small settings kept on the device with SharedPreferences.
class SettingsService {
  static const _categoryKey = 'feed_category';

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
}
