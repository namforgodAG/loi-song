import '../models/epub_document.dart';
import '../models/reader_settings.dart';

/// Một trang sách đã được phân trang vừa khít màn hình theo chuẩn xuất bản (Apple Books).
class BookPageSlice {
  const BookPageSlice({
    required this.chapterIndex,
    required this.blocks,
    required this.pageInChapter,
    required this.pagesInChapter,
  });

  final int chapterIndex;
  final List<EpubBlock> blocks;
  final int pageInChapter;
  final int pagesInChapter;
}

/// Bộ phân trang EPUB thông minh lấy cảm hứng từ **Apple Books / Readium**:
/// - Tính toán số ký tự/dòng dựa trên kích thước màn hình, cỡ chữ, giãn dòng và hệ số lề `pageMargin`.
/// - Áp dụng quy tắc **keep-with-next**: không bao giờ để tiêu đề (heading) đứng lẻ cuối trang.
/// - Đoạn văn quá dài tự tách gọn tại ranh giới câu tiếng Việt (`.`, `!`, `?`, `;`), không cắt giữa từ.
class EpubPaginator {
  static List<BookPageSlice> paginate({
    required EpubDocument document,
    required double width,
    required double height,
    required ReaderSettings settings,
  }) {
    final hPad = settings.horizontalPaddingFor(width);
    final usableW = (width - hPad * 2).clamp(120.0, 2000.0);
    final usableH = (height - 86 - 140).clamp(200.0, 3000.0);
    final charsPerLine = (usableW / (settings.fontSize * 0.52))
        .floor()
        .clamp(12, 200);
    final lineH = settings.fontSize * settings.lineHeight;
    final linesPerPage = (usableH / lineH).floor().clamp(6, 120);
    final budget = (charsPerLine * linesPerPage * 0.85).round();

    int costOf(EpubBlock b) {
      switch (b.type) {
        case EpubBlockType.image:
          return (budget * 0.52).round();
        case EpubBlockType.table:
          return charsPerLine * (b.tableRows.length * 2 + 1);
        case EpubBlockType.heading:
          return charsPerLine * 3;
        default:
          final lines = (b.plainText.length / charsPerLine).ceil() + 1;
          return lines * charsPerLine + (14 / lineH * charsPerLine).round();
      }
    }

    final pages = <BookPageSlice>[];
    for (var c = 0; c < document.chapters.length; c++) {
      final rawBlocks = _splitOversizedParagraphs(
        document.chapters[c].blocks,
        maxChars: (budget * 0.78).round().clamp(320, 2400),
      );
      final chunks = <List<EpubBlock>>[];
      var current = <EpubBlock>[];
      var used = 0;

      for (var i = 0; i < rawBlocks.length; i++) {
        final b = rawBlocks[i];
        final cost = costOf(b);

        // Quy tắc keep-with-next: không để heading đứng mồ côi cuối trang.
        if (b.type == EpubBlockType.heading &&
            i + 1 < rawBlocks.length &&
            current.isNotEmpty) {
          final nextCost = costOf(rawBlocks[i + 1]);
          if (used + cost + nextCost > budget) {
            chunks.add(current);
            current = <EpubBlock>[];
            used = 0;
          }
        } else if (current.isNotEmpty && used + cost > budget) {
          chunks.add(current);
          current = <EpubBlock>[];
          used = 0;
        }
        current.add(b);
        used += cost;
      }

      if (current.isNotEmpty || chunks.isEmpty) {
        chunks.add(current);
      }

      for (var i = 0; i < chunks.length; i++) {
        pages.add(
          BookPageSlice(
            chapterIndex: c,
            blocks: chunks[i],
            pageInChapter: i,
            pagesInChapter: chunks.length,
          ),
        );
      }
    }
    return pages;
  }

  /// Tách đoạn văn quá dài theo ranh giới câu để không bị cuộn dọc trong chế độ Lật trang.
  static List<EpubBlock> _splitOversizedParagraphs(
    List<EpubBlock> blocks, {
    required int maxChars,
  }) {
    final result = <EpubBlock>[];
    for (final b in blocks) {
      if (b.type != EpubBlockType.paragraph &&
          b.type != EpubBlockType.blockquote) {
        result.add(b);
        continue;
      }
      final text = b.plainText;
      if (text.length <= maxChars || b.runs.any((r) => r.footnoteId != null)) {
        result.add(b);
        continue;
      }
      final sentences = RegExp(r'[^.!?…]+[.!?…]*\s*').allMatches(text);
      final buf = StringBuffer();
      var partIdx = 0;
      void flush() {
        final chunk = buf.toString().trim();
        if (chunk.isEmpty) return;
        result.add(
          EpubBlock(
            id: partIdx == 0 ? b.id : '${b.id}_p$partIdx',
            type: b.type,
            runs: [InlineSpanRun(text: chunk)],
            footnotes: partIdx == 0 ? b.footnotes : const [],
          ),
        );
        partIdx++;
        buf.clear();
      }

      for (final m in sentences) {
        final s = m.group(0)!;
        if (buf.isNotEmpty && buf.length + s.length > maxChars) {
          flush();
        }
        buf.write(s);
      }
      flush();
    }
    return result;
  }
}
