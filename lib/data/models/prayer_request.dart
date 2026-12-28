import 'package:flutter/foundation.dart';

@immutable
class PrayerRequest {
  const PrayerRequest({
    required this.id,
    required this.authorName,
    required this.groupName,
    required this.timeAgo,
    required this.content,
    required this.prayedCount,
    this.isAnonymous = false,
    this.hasUserPrayed = false,
    this.isAnswered = false,
  });

  final String id;
  final String authorName;
  final String groupName;
  final String timeAgo;
  final String content;
  final int prayedCount;
  final bool isAnonymous;
  final bool hasUserPrayed;
  final bool isAnswered;

  String get displayName => isAnonymous ? 'Ẩn danh' : authorName;

  PrayerRequest copyWith({
    int? prayedCount,
    bool? hasUserPrayed,
    bool? isAnswered,
  }) {
    return PrayerRequest(
      id: id,
      authorName: authorName,
      groupName: groupName,
      timeAgo: timeAgo,
      content: content,
      prayedCount: prayedCount ?? this.prayedCount,
      isAnonymous: isAnonymous,
      hasUserPrayed: hasUserPrayed ?? this.hasUserPrayed,
      isAnswered: isAnswered ?? this.isAnswered,
    );
  }
}
