import 'package:campusconnect/services/settings_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('category is All when nothing is saved', () async {
    SharedPreferences.setMockInitialValues({});

    expect(await SettingsService().loadCategory(), 'All');
  });

  test('a saved category is loaded back', () async {
    SharedPreferences.setMockInitialValues({});
    final settings = SettingsService();

    await settings.saveCategory('Sports');

    expect(await settings.loadCategory(), 'Sports');
  });

  test('recent searches are newest first without duplicates', () async {
    SharedPreferences.setMockInitialValues({});
    final settings = SettingsService();

    await settings.addRecentSearch('film');
    await settings.addRecentSearch('yoga');
    await settings.addRecentSearch('  Film ');

    expect(await settings.loadRecentSearches(), ['Film', 'yoga']);
  });

  test('only the last 5 searches are kept and blank ones are skipped',
      () async {
    SharedPreferences.setMockInitialValues({});
    final settings = SettingsService();

    for (final search in ['a', 'b', 'c', 'd', 'e', 'f', '   ']) {
      await settings.addRecentSearch(search);
    }

    expect(await settings.loadRecentSearches(), ['f', 'e', 'd', 'c', 'b']);
  });

  test('broken saved searches give an empty list instead of a crash',
      () async {
    SharedPreferences.setMockInitialValues({'recent_searches': 'not a list'});

    expect(await SettingsService().loadRecentSearches(), isEmpty);
  });

  test('clearing removes the saved searches', () async {
    SharedPreferences.setMockInitialValues({
      'recent_searches': ['film'],
    });
    final settings = SettingsService();

    await settings.clearRecentSearches();

    expect(await settings.loadRecentSearches(), isEmpty);
  });

  test('clearAll resets both the saved category and recent searches', () async {
    SharedPreferences.setMockInitialValues({
      'feed_category': 'Sports',
      'recent_searches': ['film', 'yoga'],
    });
    final settings = SettingsService();

    await settings.clearAll();

    expect(await settings.loadCategory(), 'All');
    expect(await settings.loadRecentSearches(), isEmpty);
  });
}
