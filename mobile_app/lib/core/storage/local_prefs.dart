import 'package:shared_preferences/shared_preferences.dart';

/// Lightweight on-device key/value persistence so ManimPocket works 100% offline.
abstract final class LocalPrefs {
  static const String keyLocale = 'manimpocket.locale';
  static const String keyCompletedLessons = 'manimpocket.completed_lessons';
  static const String keyTotalXp = 'manimpocket.total_xp';
  static const String keyStreakDays = 'manimpocket.streak_days';
  static const String keyLastCode = 'manimpocket.last_code';
  static const String keyLastFileName = 'manimpocket.last_filename';

  static Future<SharedPreferences?> _instance() async {
    try {
      return await SharedPreferences.getInstance();
    } catch (_) {
      return null;
    }
  }

  static Future<void> saveLocale(String name) async {
    final prefs = await _instance();
    await prefs?.setString(keyLocale, name);
  }

  static Future<String?> loadLocale() async {
    final prefs = await _instance();
    return prefs?.getString(keyLocale);
  }

  static Future<void> saveProgress({
    required Set<String> completedIds,
    required int totalXp,
    required int streakDays,
  }) async {
    final prefs = await _instance();
    await prefs?.setStringList(keyCompletedLessons, completedIds.toList());
    await prefs?.setInt(keyTotalXp, totalXp);
    await prefs?.setInt(keyStreakDays, streakDays);
  }

  static Future<({Set<String> completedIds, int totalXp, int streakDays})?>
      loadProgress() async {
    final prefs = await _instance();
    if (prefs == null) return null;
    final ids = prefs.getStringList(keyCompletedLessons);
    final xp = prefs.getInt(keyTotalXp);
    final streak = prefs.getInt(keyStreakDays);
    if (ids == null && xp == null && streak == null) return null;
    return (
      completedIds: (ids ?? const []).toSet(),
      totalXp: xp ?? 120,
      streakDays: streak ?? 3,
    );
  }

  static Future<void> saveLastScene({
    required String fileName,
    required String code,
  }) async {
    final prefs = await _instance();
    await prefs?.setString(keyLastFileName, fileName);
    await prefs?.setString(keyLastCode, code);
  }

  static Future<({String fileName, String code})?> loadLastScene() async {
    final prefs = await _instance();
    final fileName = prefs?.getString(keyLastFileName);
    final code = prefs?.getString(keyLastCode);
    if (fileName == null || code == null || code.trim().isEmpty) return null;
    return (fileName: fileName, code: code);
  }
}
