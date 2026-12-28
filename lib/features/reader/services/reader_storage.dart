import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/reader_settings.dart';

/// Lưu trữ cục bộ toàn bộ cài đặt đọc, vị trí đọc, đánh dấu trang và highlight/ghi chú.
class ReaderStorage {
  static const _settingsKey = 'reader_settings_v1';
  static String _positionKey(String bookId) => 'reader_pos_$bookId';
  static String _bookmarksKey(String bookId) => 'reader_bm_$bookId';
  static String _highlightsKey(String bookId) => 'reader_hl_$bookId';

  static Future<ReaderSettings> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_settingsKey);
    if (raw == null) return const ReaderSettings();
    try {
      return ReaderSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const ReaderSettings();
    }
  }

  static Future<void> saveSettings(ReaderSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_settingsKey, jsonEncode(settings.toJson()));
  }

  static Future<ReadingPosition?> loadPosition(String bookId) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_positionKey(bookId));
    if (raw == null) return null;
    try {
      return ReadingPosition.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  static Future<void> savePosition(
    String bookId,
    ReadingPosition position,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_positionKey(bookId), jsonEncode(position.toJson()));
  }

  static Future<List<ReaderBookmark>> loadBookmarks(String bookId) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_bookmarksKey(bookId));
    if (raw == null) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => ReaderBookmark.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveBookmarks(
    String bookId,
    List<ReaderBookmark> bookmarks,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _bookmarksKey(bookId),
      jsonEncode(bookmarks.map((b) => b.toJson()).toList()),
    );
  }

  static Future<Map<String, ReaderHighlight>> loadHighlights(
    String bookId,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_highlightsKey(bookId));
    if (raw == null) return {};
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return map.map(
        (key, value) => MapEntry(
          key,
          ReaderHighlight.fromJson(value as Map<String, dynamic>),
        ),
      );
    } catch (_) {
      return {};
    }
  }

  static Future<void> saveHighlights(
    String bookId,
    Map<String, ReaderHighlight> highlights,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _highlightsKey(bookId),
      jsonEncode(highlights.map((k, v) => MapEntry(k, v.toJson()))),
    );
  }
}
