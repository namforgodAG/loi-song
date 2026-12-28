import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Ảnh chụp trạng thái nghe sách hiện tại để đồng bộ ra:
/// - **Màn hình khoá** (Android Media Notification / iOS Now Playing)
/// - **Dynamic Island / Live Activity** (iOS 16.1+) & thanh media nổi khi mở app khác song song.
@immutable
class NowPlayingSnapshot {
  const NowPlayingSnapshot({
    required this.bookTitle,
    required this.author,
    required this.chapterTitle,
    required this.voiceName,
    required this.isPlaying,
    required this.isVisible,
    required this.speed,
    required this.paragraphIndex,
    required this.totalParagraphs,
    this.activeWord = '',
    this.activeParagraph = '',
  });

  final String bookTitle;
  final String author;
  final String chapterTitle;
  final String voiceName;
  final bool isPlaying;
  final bool isVisible;
  final double speed;
  final int paragraphIndex;
  final int totalParagraphs;
  final String activeWord;
  final String activeParagraph;

  double get progress =>
      totalParagraphs <= 0 ? 0.0 : ((paragraphIndex + 1) / totalParagraphs).clamp(0.0, 1.0);

  Map<String, dynamic> toMap() => {
    'bookTitle': bookTitle,
    'author': author,
    'chapterTitle': chapterTitle,
    'voiceName': voiceName,
    'isPlaying': isPlaying,
    'isVisible': isVisible,
    'speed': speed,
    'paragraphIndex': paragraphIndex,
    'totalParagraphs': totalParagraphs,
    'progress': progress,
    'activeWord': activeWord,
    'activeParagraph': activeParagraph,
  };
}

/// Cầu nối đẩy trạng thái đọc sách ra hệ điều hành (Lock Screen & Dynamic Island)
/// qua `MethodChannel('vn.hoithanh.loi_song/live_activity')`.
/// An toàn trên môi trường không có plugin native (không gây văng app hay lỗi test).
class BackgroundAudioBridge {
  static const MethodChannel _channel = MethodChannel(
    'vn.hoithanh.loi_song/live_activity',
  );

  NowPlayingSnapshot? _lastSnapshot;
  NowPlayingSnapshot? get lastSnapshot => _lastSnapshot;

  Future<void> sync(NowPlayingSnapshot snapshot) async {
    _lastSnapshot = snapshot;
    try {
      await _channel.invokeMethod<void>(
        snapshot.isVisible ? 'updateNowPlaying' : 'stopNowPlaying',
        snapshot.toMap(),
      );
    } on MissingPluginException {
      // Kênh native iOS WidgetKit / Android MediaSession chưa được gắn trong bản test.
    } catch (_) {}
  }

  Future<void> stop() async {
    _lastSnapshot = null;
    try {
      await _channel.invokeMethod<void>('stopNowPlaying');
    } on MissingPluginException {
      // Bỏ qua an toàn khi chạy test hoặc desktop.
    } catch (_) {}
  }
}
