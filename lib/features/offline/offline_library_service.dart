import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum SyncItemType { readingPosition, highlight, note }

@immutable
class PendingSyncItem {
  const PendingSyncItem({
    required this.id,
    required this.bookId,
    required this.type,
    required this.summary,
    required this.createdAtIso,
  });

  final String id;
  final String bookId;
  final SyncItemType type;
  final String summary;
  final String createdAtIso;

  Map<String, dynamic> toJson() => {
    'id': id,
    'bookId': bookId,
    'type': type.name,
    'summary': summary,
    'createdAtIso': createdAtIso,
  };

  factory PendingSyncItem.fromJson(Map<String, dynamic> json) {
    return PendingSyncItem(
      id: (json['id'] as String?) ?? '',
      bookId: (json['bookId'] as String?) ?? '',
      type: SyncItemType.values.firstWhere(
        (e) => e.name == json['type'],
        orElse: () => SyncItemType.readingPosition,
      ),
      summary: (json['summary'] as String?) ?? '',
      createdAtIso: (json['createdAtIso'] as String?) ?? '',
    );
  }
}

/// Quản lý tải sách offline và hàng đợi tự động đồng bộ khi có mạng trở lại.
class OfflineLibraryService extends ChangeNotifier {
  static const _downloadedKey = 'offline_downloaded_books_v1';
  static const _queueKey = 'offline_sync_queue_v1';
  static const _lastSyncedKey = 'offline_last_synced_v1';

  final Set<String> _downloadedBookIds = {};
  final Set<String> _downloadingBookIds = {};
  final List<PendingSyncItem> _pendingQueue = [];

  bool _isOnline = true;
  bool _isSyncing = false;
  DateTime? _lastSyncedAt;

  Set<String> get downloadedBookIds => Set.unmodifiable(_downloadedBookIds);
  List<PendingSyncItem> get pendingQueue => List.unmodifiable(_pendingQueue);
  bool get isOnline => _isOnline;
  bool get isSyncing => _isSyncing;
  DateTime? get lastSyncedAt => _lastSyncedAt;
  int get pendingCount => _pendingQueue.length;

  bool isDownloaded(String bookId) => _downloadedBookIds.contains(bookId);
  bool isDownloading(String bookId) => _downloadingBookIds.contains(bookId);

  Future<void> initialize() async {
    final prefs = await SharedPreferences.getInstance();
    final ids = prefs.getStringList(_downloadedKey) ?? [];
    _downloadedBookIds
      ..clear()
      ..addAll(ids);

    final rawQueue = prefs.getString(_queueKey);
    if (rawQueue != null) {
      try {
        final list = jsonDecode(rawQueue) as List<dynamic>;
        _pendingQueue
          ..clear()
          ..addAll(
            list.map(
              (e) => PendingSyncItem.fromJson(e as Map<String, dynamic>),
            ),
          );
      } catch (_) {}
    }

    final lastIso = prefs.getString(_lastSyncedKey);
    if (lastIso != null) {
      _lastSyncedAt = DateTime.tryParse(lastIso);
    }
    notifyListeners();
  }

  Future<void> removeDownload(String bookId) async {
    if (_downloadedBookIds.remove(bookId)) {
      await _persistDownloaded();
      notifyListeners();
    }
  }

  Future<void> toggleDownload(String bookId) async {
    if (_downloadedBookIds.contains(bookId)) {
      _downloadedBookIds.remove(bookId);
      await _persistDownloaded();
      notifyListeners();
      return;
    }

    _downloadingBookIds.add(bookId);
    notifyListeners();
    await Future<void>.delayed(const Duration(milliseconds: 220));
    _downloadingBookIds.remove(bookId);
    _downloadedBookIds.add(bookId);
    await _persistDownloaded();
    notifyListeners();
  }

  /// Thêm một thay đổi (vị trí đọc / highlight / ghi chú) vào hàng đợi đồng bộ.
  Future<void> enqueueChange({
    required String bookId,
    required SyncItemType type,
    required String summary,
  }) async {
    _pendingQueue.add(
      PendingSyncItem(
        id: 'sync_${DateTime.now().microsecondsSinceEpoch}',
        bookId: bookId,
        type: type,
        summary: summary,
        createdAtIso: DateTime.now().toIso8601String(),
      ),
    );
    await _persistQueue();
    notifyListeners();

    if (_isOnline) {
      await syncNow();
    }
  }

  /// Bật/tắt chế độ mạng (khi có mạng trở lại sẽ tự động đồng bộ hàng đợi).
  Future<void> setOnline(bool online) async {
    if (_isOnline == online) return;
    _isOnline = online;
    notifyListeners();
    if (_isOnline && _pendingQueue.isNotEmpty) {
      await syncNow();
    }
  }

  Future<void> syncNow() async {
    if (!_isOnline || _isSyncing) return;
    _isSyncing = true;
    notifyListeners();

    // Khi gắn Supabase thật, đây là nơi gửi từng mục trong _pendingQueue lên server.
    await Future<void>.delayed(const Duration(milliseconds: 120));
    _pendingQueue.clear();
    _lastSyncedAt = DateTime.now();
    _isSyncing = false;

    final prefs = await SharedPreferences.getInstance();
    await _persistQueue();
    await prefs.setString(_lastSyncedKey, _lastSyncedAt!.toIso8601String());
    notifyListeners();
  }

  Future<void> _persistDownloaded() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_downloadedKey, _downloadedBookIds.toList());
  }

  Future<void> _persistQueue() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _queueKey,
      jsonEncode(_pendingQueue.map((e) => e.toJson()).toList()),
    );
  }
}
