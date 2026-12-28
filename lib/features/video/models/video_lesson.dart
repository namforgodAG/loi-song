import 'package:flutter/foundation.dart';

enum VideoSourceType {
  youtube('YouTube'),
  vimeo('Vimeo'),
  hls('HLS Stream');

  const VideoSourceType(this.label);
  final String label;
}

@immutable
class VideoLesson {
  const VideoLesson({
    required this.id,
    required this.title,
    required this.speaker,
    required this.description,
    required this.sourceType,
    required this.url,
    required this.durationSeconds,
    this.relatedBookTitle,
  });

  final String id;
  final String title;
  final String speaker;
  final String description;
  final VideoSourceType sourceType;
  final String url;
  final int durationSeconds;
  final String? relatedBookTitle;

  String get formattedDuration => formatSeconds(durationSeconds);

  static String formatSeconds(int seconds) {
    final safe = seconds.clamp(0, 360000);
    final mins = safe ~/ 60;
    final secs = safe % 60;
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }
}

/// Dữ liệu mẫu video bài học dùng chung cho Nhóm nhỏ & Thư viện.
abstract final class VideoLessonsData {
  static const List<VideoLesson> lessons = [
    VideoLesson(
      id: 'v1',
      title: 'Bình an giữa thử thách (Thi Thiên 23)',
      speaker: 'Mục sư Nguyễn Minh An',
      description:
          'Bài chia sẻ ngắn giúp nhóm nhỏ cùng suy ngẫm về ý nghĩa hình ảnh Đấng chăn giữ hiền lành và sự an nghỉ thật.',
      sourceType: VideoSourceType.youtube,
      url: 'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
      durationSeconds: 745, // 12:25
      relatedBookTitle: 'Suối Nguồn Bình An',
    ),
    VideoLesson(
      id: 'v2',
      title: 'Cách đọc chậm và cầu nguyện cùng Thi Thiên',
      speaker: 'Ban Biên Tập Thiên Thư',
      description:
          'Hướng dẫn thực hành Lectio Divina đơn giản cho buổi tĩnh nguyện 15 phút mỗi sáng.',
      sourceType: VideoSourceType.vimeo,
      url: 'https://vimeo.com/76979871',
      durationSeconds: 560, // 09:20
      relatedBookTitle: 'Hành Trình Đọc Sách Thi Thiên',
    ),
    VideoLesson(
      id: 'v3',
      title: 'Giới thiệu ứng dụng đọc sách & nhóm nhỏ Thiên Thư',
      speaker: 'Ban Mục Vụ Hội Thánh',
      description:
          'Video phát qua chuẩn HLS tốc độ cao, tự động điều chỉnh chất lượng theo mạng di động.',
      sourceType: VideoSourceType.hls,
      url: 'https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8',
      durationSeconds: 420, // 07:00
    ),
  ];
}
