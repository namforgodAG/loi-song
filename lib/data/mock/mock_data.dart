import 'package:flutter/material.dart';

import '../default_bibles.dart';
import '../models/book.dart';
import '../models/prayer_request.dart';
import '../models/reading_note.dart';
import '../models/small_group.dart';

/// Dữ liệu mẫu tiếng Việt chân thực cho Giai đoạn 1 (chưa kết nối backend).
abstract final class MockData {
  static const List<String> bookCategories = [
    'Tất cả',
    'Kinh Thánh',
    'Tĩnh nguyện',
    'Đời sống',
    'Thần học',
  ];

  static const List<Book> books = [
    DefaultBibles.bdhd2010,
    DefaultBibles.nvb2002,
    Book(
      id: 'b1',
      title: 'Suối Nguồn Bình An',
      author: 'Mục sư Nguyễn Minh An',
      category: 'Tĩnh nguyện',
      description:
          'Những suy ngẫm ngắn mỗi buổi sáng giúp tâm hồn lắng lại và bước đi vững vàng giữa nhịp sống hiện đại.',
      totalChapters: 12,
      currentChapter: 5,
      progress: 0.68,
      coverStartColor: Color(0xFF2D4A5E),
      coverEndColor: Color(0xFF1B2E3C),
      hasAudio: true,
      epubAssetPath: 'assets/books/suoi_nguon_binh_an.epub',
      sampleParagraphs: [
        'Giữa nhịp sống hối hả mỗi ngày, tâm hồn con người thường tìm kiếm sự yên nghỉ trong những điều tạm bợ. Nhưng bình an thật không đến từ hoàn cảnh hoàn hảo, mà từ sự hiện diện bền vững của Chúa.',
        'Mỗi buổi sáng, hãy dành mười lăm phút tĩnh lặng để mở Lời Ngài trước khi mở điện thoại. Bạn sẽ nhận ra một ngày bắt đầu bằng lời cầu nguyện luôn có một nhịp điệu khác.',
      ],
    ),
    Book(
      id: 'b2',
      title: 'Hành Trình Đọc Sách Thi Thiên',
      author: 'Ban Biên Tập Thiên Thư',
      category: 'Kinh Thánh',
      description:
          'Hướng dẫn đọc chậm và cầu nguyện cùng những Thi Thiên quen thuộc qua từng mùa cảm xúc của đời sống đức tin.',
      totalChapters: 3,
      currentChapter: 1,
      progress: 0.34,
      coverStartColor: Color(0xFF7D4E24),
      coverEndColor: Color(0xFF4A2E14),
      hasAudio: true,
      epubAssetPath: 'assets/books/hanh_trinh_thi_thien.epub',
      sampleParagraphs: [
        'Thi Thiên là cuốn nhật ký cầu nguyện của dân Chúa qua nhiều thế hệ. Ở đó có niềm vui vỡ òa, có tiếng khóc thầm lặng, và có đức tin đứng vững giữa đêm tối.',
        'Khi đọc Thi Thiên, đừng vội vàng lướt qua. Hãy đọc chậm lại từng câu, để lời thơ ấy trở thành chính lời cầu nguyện của bạn hôm nay.',
      ],
    ),
    Book(
      id: 'b3',
      title: 'Bước Đi Trong Ân Điển',
      author: 'Trần Thu Hà',
      category: 'Đời sống',
      description:
          'Chia sẻ thực tế về cách áp dụng ân điển và sự tha thứ trong gia đình, công sở và mối thông công hội thánh.',
      totalChapters: 10,
      currentChapter: 2,
      progress: 0.12,
      coverStartColor: Color(0xFF3F5E4D),
      coverEndColor: Color(0xFF24382D),
      sampleParagraphs: [
        'Ân điển không chỉ là cánh cửa bước vào đức tin, mà còn là con đường chúng ta bước đi mỗi ngày trong gia đình, công sở và hội thánh.',
      ],
    ),
    Book(
      id: 'b4',
      title: 'Nền Tảng Đức Tin Căn Bản',
      author: 'TS. Lê Quốc Bảo',
      category: 'Thần học',
      description:
          'Tài liệu học tập ngắn gọn, dễ hiểu dành cho tân tín hữu và các nhóm nhỏ tìm hiểu Kinh Thánh.',
      totalChapters: 8,
      currentChapter: 1,
      progress: 0.0,
      coverStartColor: Color(0xFF5C4B66),
      coverEndColor: Color(0xFF33293A),
      sampleParagraphs: [
        'Hiểu đúng về Kinh Thánh giúp đời sống đức tin có gốc rễ sâu chắc, không dễ bị lung lay trước những biến động của thời đại.',
      ],
    ),
  ];

  static const SmallGroupInfo myGroup = SmallGroupInfo(
    id: 'g1',
    name: 'Nhóm Gia Đình Quận 7',
    schedule: 'Tối Thứ Năm · 19:30',
    location: 'Nhà anh chị Hùng – Thảo (hoặc trực tuyến qua Zoom)',
    memberCount: 12,
    currentLessonTitle: 'Bài 4: Bình an giữa thử thách',
    currentLessonSubtitle: 'Kinh Thánh nền tảng: Thi Thiên 23:1–6',
    readingMinutes: 15,
    hasVideoLesson: true,
    discussions: [
      DiscussionMessage(
        id: 'd1',
        authorName: 'Anh Minh Đức',
        content:
            'Câu “dẫn tôi đến mé nước bình tịnh” nhắc mình rằng Chúa không ép buộc vội vàng, mà Ngài dẫn dắt từng bước nhẹ nhàng.',
        timeAgo: '1 giờ trước',
        replies: [
          DiscussionReply(
            id: 'r1',
            authorName: 'Chị Thảo Vy',
            content: 'Rất đồng ý với anh!',
            timeAgo: '40 phút trước',
          ),
        ],
      ),
      DiscussionMessage(
        id: 'd2',
        authorName: 'Chị Thảo Vy',
        content:
            'Mọi người chuẩn bị câu hỏi số 3 trong chương 5 sách Suối Nguồn Bình An để tối Thứ Năm cùng chia sẻ nhé!',
        timeAgo: 'Hôm qua',
      ),
    ],
  );

  static const List<PrayerRequest> prayers = [
    PrayerRequest(
      id: 'p1',
      authorName: 'Chị Lan Anh',
      groupName: 'Nhóm Gia Đình Quận 7',
      timeAgo: '2 giờ trước',
      content:
          'Xin hội thánh cùng cầu thay cho ca phẫu thuật của mẹ em vào sáng thứ Năm tuần này được bình an và bác sĩ có sự khôn ngoan.',
      prayedCount: 14,
    ),
    PrayerRequest(
      id: 'p2',
      authorName: 'Thành viên',
      groupName: 'Nhóm Thanh Niên',
      timeAgo: '5 giờ trước',
      content:
          'Xin Chúa dẫn dắt quyết định chuyển công việc mới và giữ lòng em luôn bình an, trung tín.',
      prayedCount: 9,
      isAnonymous: true,
      hasUserPrayed: true,
    ),
    PrayerRequest(
      id: 'p3',
      authorName: 'Anh Hoàng Nam',
      groupName: 'Nhóm Trung Niên',
      timeAgo: '1 ngày trước',
      content:
          'Cảm tạ Chúa! Cháu bé nhà em đã hết sốt và xuất viện sáng nay. Xin cảm ơn cả nhóm đã hiệp nguyện.',
      prayedCount: 23,
      isAnswered: true,
    ),
  ];

  static const List<ReadingNote> notes = [
    ReadingNote(
      id: 'n1',
      bookTitle: 'Suối Nguồn Bình An',
      chapterLabel: 'Chương 5',
      excerpt:
          'Bình an thật không đến từ hoàn cảnh hoàn hảo, mà từ sự hiện diện bền vững của Chúa.',
      note: 'Câu nhắc nhở rất hay cho tuần này.',
      createdLabel: 'Hôm qua',
    ),
    ReadingNote(
      id: 'n2',
      bookTitle: 'Hành Trình Đọc Sách Thi Thiên',
      chapterLabel: 'Chương 3',
      excerpt:
          'Hãy đọc chậm lại từng câu, để lời thơ ấy trở thành chính lời cầu nguyện của bạn hôm nay.',
      createdLabel: '3 ngày trước',
    ),
  ];
}
