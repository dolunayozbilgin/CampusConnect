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
}
