import '../../features/reader/models/cross_reference.dart';

/// Danh mục tham chiếu chéo mẫu cho 2 file EPUB tiếng Việt.
/// Khi bấm vào từ khóa được gạch chân nét đứt trong sách, popup sẽ mở ngay dưới màn hình.
abstract final class CrossReferencesData {
  static const List<CrossReference> all = [
    CrossReference(
      id: 'xref_tt23',
      keyword: 'Thi Thiên 23:1–2',
      type: CrossReferenceType.book,
      title: 'Thi Thiên 23 — Lời cầu nguyện an nghỉ',
      sourceLabel: 'Hành Trình Đọc Sách Thi Thiên · Chương 1',
      excerpt:
          '“Khi đọc Thi Thiên, đừng vội vàng lướt qua. Hãy đọc chậm lại từng câu, để lời thơ ấy trở thành chính lời cầu nguyện của bạn hôm nay.”',
      targetBookId: 'b2',
      targetChapterIndex: 0,
    ),
    CrossReference(
      id: 'xref_binh_an',
      keyword: 'bình an thật',
      type: CrossReferenceType.book,
      title: 'Đối chiếu chủ đề: Bình an giữa thử thách',
      sourceLabel: 'Hành Trình Đọc Sách Thi Thiên · Chương 2',
      excerpt:
          '“Sự chân thật chính là cánh cửa đầu tiên của sự thờ phượng. Bạn không cần phải giấu giếm sự yếu đuối — hãy trông cậy Đức Chúa Trời.”',
      targetBookId: 'b2',
      targetChapterIndex: 1,
    ),
    CrossReference(
      id: 'xref_nhat_ky',
      keyword: 'nhật ký cầu nguyện',
      type: CrossReferenceType.book,
      title: 'Thực hành tĩnh lặng mỗi sáng',
      sourceLabel: 'Suối Nguồn Bình An · Chương 1',
      excerpt:
          '“Mỗi buổi sáng, hãy dành mười lăm phút tĩnh lặng để mở Lời Ngài trước khi mở điện thoại. Bạn sẽ nhận ra một ngày bắt đầu bằng lời cầu nguyện luôn có một nhịp điệu khác.”',
      targetBookId: 'b1',
      targetChapterIndex: 0,
    ),
    CrossReference(
      id: 'xref_mt11',
      keyword: 'Ma-thi-ơ 11:28',
      type: CrossReferenceType.web,
      title: 'Đọc toàn văn Ma-thi-ơ 11 (Bản Truyền Thống)',
      sourceLabel: 'Liên kết tham khảo trên Internet',
      excerpt:
          '“Hỡi những kẻ mệt mỏi và gánh nặng, hãy đến cùng ta, ta sẽ cho các ngươi được yên nghỉ.” — Xem ngữ cảnh đầy đủ trong trình duyệt an toàn ngay trong ứng dụng.',
      url: 'https://www.bible.com/vi/bible/193/MAT.11.VI1934',
    ),
    CrossReference(
      id: 'xref_mt5',
      keyword: 'Ma-thi-ơ 5:9',
      type: CrossReferenceType.web,
      title: 'Đọc Bài giảng trên núi (Ma-thi-ơ 5)',
      sourceLabel: 'Liên kết tham khảo trên Internet',
      excerpt:
          '“Phước cho những kẻ làm cho người hòa thuận, vì sẽ được gọi là con Đức Chúa Trời.” — Mở trang Kinh Thánh trực tuyến để đối chiếu nhiều bản dịch.',
      url: 'https://www.bible.com/vi/bible/193/MAT.5.VI1934',
    ),
    CrossReference(
      id: 'xref_tt119',
      keyword: 'Thi Thiên 119:105',
      type: CrossReferenceType.web,
      title: 'Nghiên cứu Thi Thiên 119',
      sourceLabel: 'Liên kết tham khảo trên Internet',
      excerpt:
          '“Lời Chúa là ngọn đèn cho chân tôi, ánh sáng cho đường lối tôi.” — Mở nguồn tham khảo trên Internet.',
      url: 'https://www.bible.com/vi/bible/193/PSA.119.VI1934',
    ),
  ];

  /// Tìm tất cả tham chiếu chéo có từ khóa xuất hiện trong một đoạn văn.
  static List<CrossReference> matchInText(String text) {
    final lower = text.toLowerCase();
    return all
        .where((ref) => lower.contains(ref.keyword.toLowerCase()))
        .toList();
  }
}
