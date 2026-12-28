import 'package:flutter/foundation.dart';

/// Một bình luận trả lời theo luồng bên trong chủ đề thảo luận.
@immutable
class DiscussionReply {
  const DiscussionReply({
    required this.id,
    required this.authorName,
    required this.content,
    required this.timeAgo,
  });

  final String id;
  final String authorName;
  final String content;
  final String timeAgo;
}

@immutable
class DiscussionMessage {
  const DiscussionMessage({
    required this.id,
    required this.authorName,
    required this.content,
    required this.timeAgo,
    this.replies = const [],
    this.bookExcerpt,
    this.bookSourceLabel,
  });

  final String id;
  final String authorName;
  final String content;
  final String timeAgo;
  final List<DiscussionReply> replies;

  /// Trích dẫn đoạn văn được gửi từ màn hình đọc sách ("Đưa vào thảo luận nhóm").
  final String? bookExcerpt;
  final String? bookSourceLabel;

  int get replyCount => replies.length;

  DiscussionMessage copyWith({List<DiscussionReply>? replies}) {
    return DiscussionMessage(
      id: id,
      authorName: authorName,
      content: content,
      timeAgo: timeAgo,
      replies: replies ?? this.replies,
      bookExcerpt: bookExcerpt,
      bookSourceLabel: bookSourceLabel,
    );
  }
}

@immutable
class SmallGroupInfo {
  const SmallGroupInfo({
    required this.id,
    required this.name,
    required this.schedule,
    required this.location,
    required this.memberCount,
    required this.currentLessonTitle,
    required this.currentLessonSubtitle,
    required this.readingMinutes,
    required this.hasVideoLesson,
    required this.discussions,
  });

  final String id;
  final String name;
  final String schedule;
  final String location;
  final int memberCount;
  final String currentLessonTitle;
  final String currentLessonSubtitle;
  final int readingMinutes;
  final bool hasVideoLesson;
  final List<DiscussionMessage> discussions;

  SmallGroupInfo copyWith({
    String? name,
    String? schedule,
    String? location,
    int? memberCount,
    String? currentLessonTitle,
    String? currentLessonSubtitle,
    int? readingMinutes,
    bool? hasVideoLesson,
    List<DiscussionMessage>? discussions,
  }) {
    return SmallGroupInfo(
      id: id,
      name: name ?? this.name,
      schedule: schedule ?? this.schedule,
      location: location ?? this.location,
      memberCount: memberCount ?? this.memberCount,
      currentLessonTitle: currentLessonTitle ?? this.currentLessonTitle,
      currentLessonSubtitle:
          currentLessonSubtitle ?? this.currentLessonSubtitle,
      readingMinutes: readingMinutes ?? this.readingMinutes,
      hasVideoLesson: hasVideoLesson ?? this.hasVideoLesson,
      discussions: discussions ?? this.discussions,
    );
  }
}
