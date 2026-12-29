import 'package:flutter/foundation.dart';

/// Các nhà cung cấp giọng đọc tiếng Việt được kiến trúc hỗ trợ.
enum TtsProviderType {
  bundledOffline(
    'Giọng Miền Nam nhúng sẵn (Không server)',
    '100% offline · File audio VieNeu-TTS tạo sẵn trong app',
  ),
  neuTts(
    'VieNeu-TTS (Qua máy chủ)',
    'Không phụ thuộc thiết bị · Đọc mọi văn bản mới',
  ),
  device('Giọng thiết bị (Offline)', 'Miễn phí, có sẵn trên Android/iOS'),
  googleCloud('Google Cloud TTS', 'Giọng Neural tiếng Việt tự nhiên'),
  fptAi('FPT.AI Speech', 'Giọng đọc tiếng Việt Bắc/Trung/Nam'),
  elevenLabs('ElevenLabs AI', 'Giọng AI truyền cảm cao cấp');

  const TtsProviderType(this.label, this.description);
  final String label;
  final String description;
}

/// Các tùy chọn hẹn giờ tắt khi nghe sách (kèm giảm âm lượng dần khi gần hết giờ).
enum SleepTimerMode {
  off('Tắt hẹn giờ', null),
  min15('15 phút', Duration(minutes: 15)),
  min30('30 phút', Duration(minutes: 30)),
  min45('45 phút', Duration(minutes: 45)),
  min60('60 phút', Duration(minutes: 60)),
  endOfChapter('Hết chương', null);

  const SleepTimerMode(this.label, this.duration);
  final String label;
  final Duration? duration;
}

/// Giao diện chuẩn (Interface) cho mọi bộ máy đọc giọng nói tiếng Việt.
///
/// Khi muốn gắn Google Cloud TTS, FPT.AI hoặc ElevenLabs trong tương lai,
/// chỉ cần tạo một class mới `implements TtsEngine` và truyền vào `TtsController`
/// mà không phải viết lại bất kỳ màn hình giao diện nào.
abstract interface class TtsEngine {
  TtsProviderType get providerType;

  /// Callback được gọi khi bộ máy đọc xong đoạn văn hiện tại.
  set onParagraphComplete(VoidCallback? callback);

  /// Callback khi có lỗi phát âm thanh.
  set onError(ValueChanged<String>? callback);

  /// Khởi tạo bộ máy (ngôn ngữ tiếng Việt vi-VN).
  Future<void> initialize();

  /// Đọc một đoạn văn bản với tốc độ chỉ định (0.5 - 2.5).
  Future<void> speak(String text, {required double speed});

  /// Dừng đọc ngay lập tức.
  Future<void> stop();

  /// Tạm dừng (nếu engine hỗ trợ).
  Future<void> pause();

  /// Cập nhật tốc độ đọc đang phát.
  Future<void> setSpeed(double speed);

  /// Giải phóng tài nguyên khi đóng màn hình đọc.
  Future<void> dispose();
}

/// Callback báo vị trí từ đang đọc (startOffset, endOffset) trong đoạn văn.
typedef TtsWordProgressCallback = void Function(int start, int end);

/// Interface mở rộng cho các bộ máy đọc hỗ trợ tô sáng từng từ theo thời gian thực.
abstract interface class WordProgressTtsEngine implements TtsEngine {
  set onWordProgress(TtsWordProgressCallback? callback);
}

/// Interface mở rộng cho phép tải trước (prefetch) đoạn tiếp theo để nghe liền mạch kiểu Lazibook.
abstract interface class PrefetchTtsEngine implements TtsEngine {
  Future<void> prefetch(String text, {required double speed});
}

/// Interface mở rộng hỗ trợ chỉnh âm lượng mượt (fade-out hẹn giờ ngủ).
abstract interface class VolumeTtsEngine implements TtsEngine {
  Future<void> setVolume(double volume);
}
