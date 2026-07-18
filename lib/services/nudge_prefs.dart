import 'package:shared_preferences/shared_preferences.dart';

/// On-device nudge preferences — the tiny "training" layer. When the user
/// dismisses a nudge ("don't remind me" / "fewer like this"), the choice is
/// persisted locally and future insights respect it. Like everything else,
/// this never leaves the device.
class NudgePrefs {
  static SharedPreferences? _prefs;

  static Future<void> _ensure() async =>
      _prefs ??= await SharedPreferences.getInstance();

  static String _placeKey(String category, String place) =>
      'nudge.hide.$category.$place';
  static String _categoryKey(String category) => 'nudge.hideCategory.$category';

  /// True if this specific nudge, or its whole category, is muted.
  static Future<bool> isHidden(String category, String place) async {
    await _ensure();
    return (_prefs!.getBool(_placeKey(category, place)) ?? false) ||
        (_prefs!.getBool(_categoryKey(category)) ?? false);
  }

  static Future<void> hidePlace(String category, String place) async {
    await _ensure();
    await _prefs!.setBool(_placeKey(category, place), true);
  }

  static Future<void> hideCategory(String category) async {
    await _ensure();
    await _prefs!.setBool(_categoryKey(category), true);
  }
}
