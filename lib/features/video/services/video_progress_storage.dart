import 'package:shared_preferences/shared_preferences.dart';

/// Lưu và khôi phục vị trí xem video dở cho từng bài học.
class VideoProgressStorage {
  static String _key(String videoId) => 'video_progress_sec_$videoId';

  static Future<int> loadSeconds(String videoId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_key(videoId)) ?? 0;
  }

  static Future<void> saveSeconds(String videoId, int seconds) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_key(videoId), seconds);
  }
}
