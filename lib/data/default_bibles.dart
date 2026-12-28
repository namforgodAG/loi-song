import 'package:flutter/material.dart';

import '../features/reader/services/tts/bible_reference_tts_normalizer.dart';
import 'models/book.dart';

/// Thông tin 2 bản dịch Kinh Thánh mặc định được tích hợp sẵn trong ứng dụng **Thiên Thư**:
/// 1. **Kinh Thánh Bản Truyền Thống Hiệu Đính (2010)** (`BDHĐ 2010`)
/// 2. **Kinh Thánh Bản Dịch Mới (2002)** (`NVB`)
///
/// Lưu ý bản quyền: Hai bản dịch hiện đại này có bản quyền của Liên hiệp Thánh Kinh Hội (UBS)
/// và Vietnamese Bible, Inc. Vì vậy, ứng dụng cài sẵn mục lục đầy đủ 66 sách (39 Cựu Ước +
/// 27 Tân Ước), thông tin xuất bản học thuật và liên kết đọc trực tuyến chính thức; người dùng
/// có bản quyền tệp EPUB/DOCX/XML đầy đủ có thể nhập trực tiếp vào ứng dụng để đọc offline.
abstract final class DefaultBibles {
  static const String bdhd2010Id = 'bible_bdhd_2010';
  static const String nvb2002Id = 'bible_nvb_2002';

  static const Book bdhd2010 = Book(
    id: bdhd2010Id,
    title: 'Kinh Thánh — Bản Hiệu Đính (2010)',
    author: 'Liên hiệp Thánh Kinh Hội (UBS)',
    category: 'Kinh Thánh',
    description:
        'Bản Truyền Thống Hiệu Đính (2010), hiệu đính từ bản dịch Kinh Thánh Tiếng Việt 1925 dưới sự bảo trợ của Liên hiệp Thánh Kinh Hội. Đầy đủ mục lục 66 sách Cựu Ước và Tân Ước.',
    totalChapters: 66,
    currentChapter: 1,
    progress: 0.0,
    coverStartColor: Color(0xFF1F384A),
    coverEndColor: Color(0xFF0E1E29),
    hasAudio: true,
    formatLabel: 'BĐHĐ 2010',
    sampleParagraphs: [
      'Kinh Thánh Bản Truyền Thống Hiệu Đính (2010) là bản dịch mặc định của ứng dụng Thiên Thư, hoàn tất hiệu đính từ năm 1999 đến 2010 từ bản dịch Kinh Thánh 1925 dưới sự bảo trợ của Liên hiệp Thánh Kinh Hội (United Bible Societies).',
      'Cấu trúc gồm đầy đủ 66 sách: 39 sách Cựu Ước (từ Sáng-thế Ký đến Ma-la-chi) và 27 sách Tân Ước (từ Ma-thi-ơ đến Khải-huyền).',
      'Lưu ý bản quyền: Do BĐHĐ 2010 là ấn bản có bản quyền, ứng dụng không tự nhúng toàn văn chưa cấp phép. Bạn có thể bấm nút “Nhập sách” để gắn tệp EPUB/DOCX hợp pháp của riêng mình hoặc tra cứu trực tuyến từng câu (ví dụ: Ma-thi-ơ 5:16-18, Thi Thiên 23:1-6).',
      'Thư mục học thuật: Ủy ban Hiệu đính Kinh Thánh Tiếng Việt. 2010. Kinh Thánh: Bản Truyền Thống Hiệu Đính (2010). Liên hiệp Thánh Kinh Hội (United Bible Societies).',
    ],
  );

  static const Book nvb2002 = Book(
    id: nvb2002Id,
    title: 'Kinh Thánh — Bản Dịch Mới (2002 · NVB)',
    author: 'Vietnamese Bible, Inc.',
    category: 'Kinh Thánh',
    description:
        'Bản Dịch Mới 2002 (New Vietnamese Bible — NVB), ngôn ngữ tiếng Việt đương đại rõ nghĩa, dễ đọc. Đầy đủ mục lục 66 sách và liên kết đọc trực tuyến chính thức BibleGateway (NVB).',
    totalChapters: 66,
    currentChapter: 1,
    progress: 0.0,
    coverStartColor: Color(0xFF6B3F1D),
    coverEndColor: Color(0xFF3A1F0C),
    hasAudio: true,
    formatLabel: 'NVB 2002',
    sampleParagraphs: [
      'Kinh Thánh Bản Dịch Mới (2002) — New Vietnamese Bible (NVB) là bản dịch mặc định của ứng dụng Thiên Thư, phát hành bởi Vietnamese Bible, Inc. với văn phong tiếng Việt hiện đại, sáng rõ.',
      'Cấu trúc gồm đầy đủ 66 sách: 39 sách Cựu Ước (từ Sáng-thế Ký đến Ma-la-chi) và 27 sách Tân Ước (từ Ma-thi-ơ đến Khải-huyền).',
      'Lưu ý bản quyền: Do NVB 2002 là ấn bản có bản quyền, ứng dụng không tự nhúng toàn văn chưa cấp phép. Bạn có thể tra cứu trực tuyến chính thức trên BibleGateway (mã phiên bản NVB) hoặc nhập tệp EPUB/DOCX hợp pháp của riêng mình để đọc offline và nghe giọng Thục Đoan.',
      'Thư mục học thuật: Vietnamese Bible, Inc. 2002. Kinh Thánh: Bản Dịch Mới (New Vietnamese Bible — NVB). BibleGateway: https://www.biblegateway.com/versions/New-Vietnamese-Bible-NVB/.',
    ],
  );

  static const List<Book> all = [bdhd2010, nvb2002];

  /// Tạo mã HTML đầy đủ mục lục 66 sách và thư mục học thuật cho chế độ xem gốc.
  static String buildIndexHtml(Book edition) {
    final isNvb = edition.id == nvb2002Id;
    final ot = BibleReferenceTtsNormalizer.all66Books
        .where((b) => !b.isNewTestament)
        .map((b) => '<li>${b.canonical}</li>')
        .join();
    final nt = BibleReferenceTtsNormalizer.all66Books
        .where((b) => b.isNewTestament)
        .map((b) => '<li>${b.canonical}</li>')
        .join();
    final citation = isNvb
        ? 'Vietnamese Bible, Inc. 2002. <em>Kinh Thánh: Bản Dịch Mới (New Vietnamese Bible — NVB)</em>. BibleGateway.'
        : 'Ủy ban Hiệu đính Kinh Thánh Tiếng Việt. 2010. <em>Kinh Thánh: Bản Truyền Thống Hiệu Đính (2010)</em>. Liên hiệp Thánh Kinh Hội (United Bible Societies).';
    final onlineUrl = isNvb
        ? 'https://www.biblegateway.com/versions/New-Vietnamese-Bible-NVB/'
        : 'https://www.biblegateway.com/quicksearch/?quicksearch=Ma-thi-%C6%A1+5%3A16-18&version=VIET';

    return '''<!DOCTYPE html>
<html lang="vi"><head><meta charset="utf-8"/><meta name="viewport" content="width=device-width,initial-scale=1"/>
<style>
  body { margin:0; padding:20px; font-family: Georgia, serif; line-height:1.68; color:#2B2318; background:#FAF9F6; }
  h1 { margin:0 0 6px; font-size:21px; }
  h2 { margin:18px 0 8px; font-size:15px; border-bottom:1px solid #DFD3B8; padding-bottom:4px; }
  p { text-indent:1.5em; margin:0 0 10px; }
  h1 + p, h2 + p, .note { text-indent:0 !important; }
  .note { background:#F2ECE0; border-left:3px solid #B48A4A; padding:10px 12px; border-radius:0 8px 8px 0; font-size:13px; margin:12px 0; }
  .cols { columns:2; column-gap:16px; padding-left:18px; font-size:13.5px; }
  .bib p { padding-left:2em; text-indent:-2em !important; font-size:13.5px; }
</style></head><body>
  <h1>${edition.title}</h1>
  <p>${edition.description}</p>
  <div class="note"><strong>Lưu ý bản quyền:</strong> Đây là ấn bản mặc định cài sẵn mục lục 66 sách, thông tin học thuật và liên kết chính thức. Để đọc toàn văn offline, hãy nhập tệp EPUB/DOCX hợp pháp của bạn qua nút <strong>+ Nhập</strong>. <br/>Liên kết: <a href="$onlineUrl">$onlineUrl</a></div>
  <h2>Cựu Ước (39 sách)</h2>
  <ol class="cols">$ot</ol>
  <h2>Tân Ước (27 sách)</h2>
  <ol class="cols">$nt</ol>
  <h2>Thư mục học thuật</h2>
  <div class="bib"><p>$citation</p></div>
</body></html>''';
  }
}
