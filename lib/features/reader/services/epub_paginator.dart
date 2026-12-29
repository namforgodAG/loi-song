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
/// - Đoạn văn quá dài tự tách gọn tại ranh giới câu tiếng Việt (`.`, `!`, `?`, `;`) nhưng **giữ nguyên 100%
///   định dạng in đậm, in nghiêng, số chú thích pop-up và quy tắc thụt đầu dòng** y hệt chế độ Cuộn.
class EpubPaginator {
  static List<BookPageSlice> paginate({
    required EpubDocument document,
    required double width,
    required double height,
    required ReaderSettings settings,
  }) {
    final hPad = settings.horizontalPaddingFor(width);
    final usableW = (width - hPad * 2).clamp(120.0, 2000.0);
    // Trừ thanh tiêu đề trên (86px), thanh công cụ dưới + footer số trang (~168px) để trang không tràn.
    final usableH = (height - 86 - 168).clamp(180.0, 3000.0);
    final charsPerLine = (usableW / (settings.fontSize * 0.58))
        .floor()
        .clamp(12, 180);
    final lineH = settings.fontSize * settings.lineHeight;
    final linesPerPage = (usableH / lineH).floor().clamp(5, 110);
    final budget = (charsPerLine * linesPerPage * 0.80).round().clamp(
      180,
      20000,
    );

    int costOf(EpubBlock b) {
      final spacingChars = ((18 / lineH) * charsPerLine).round();
      final footnoteExtra = b.footnotes.isNotEmpty ? charsPerLine * 2 : 0;
      switch (b.type) {
        case EpubBlockType.image:
          return (budget * 0.56).round();
        case EpubBlockType.table:
          return charsPerLine * (b.tableRows.length * 2 + 2) + spacingChars;
        case EpubBlockType.heading:
          final hLines = (b.plainText.length / (charsPerLine * 0.75)).ceil().clamp(1, 6);
          return charsPerLine * (hLines + 2) + spacingChars;
        case EpubBlockType.blockquote:
        case EpubBlockType.poetry:
          final innerCharsPerLine = (charsPerLine - 4).clamp(10, 180);
          final lines = (b.plainText.length / innerCharsPerLine).ceil().clamp(1, 200);
          return (lines + 1) * charsPerLine + spacingChars + footnoteExtra;
        default:
          final lines = (b.plainText.length / charsPerLine).ceil().clamp(1, 200);
          return lines * charsPerLine + spacingChars + footnoteExtra;
      }
    }

    final pages = <BookPageSlice>[];
    for (var c = 0; c < document.chapters.length; c++) {
      final rawBlocks = _splitOversizedParagraphs(
        document.chapters[c].blocks,
        maxChars: (budget * 0.72).round().clamp(260, 2000),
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

  /// Cắt danh sách `InlineSpanRun` theo khoảng ký tự `[start, end)` mà vẫn giữ nguyên in đậm, in nghiêng và chú thích.
  static List<InlineSpanRun> _sliceRuns(
    List<InlineSpanRun> runs,
    int start,
    int end,
  ) {
    if (end <= start) return const [];
    final out = <InlineSpanRun>[];
    var cursor = 0;
    for (final r in runs) {
      final rStart = cursor;
      final rEnd = cursor + r.text.length;
      cursor = rEnd;
      if (rEnd <= start || rStart >= end) continue;
      final localStart = (start - rStart).clamp(0, r.text.length);
      final localEnd = (end - rStart).clamp(localStart, r.text.length);
      if (localEnd > localStart) {
        out.add(
          InlineSpanRun(
            text: r.text.substring(localStart, localEnd),
            isBold: r.isBold,
            isItalic: r.isItalic,
            footnoteId: r.footnoteId,
          ),
        );
      }
    }
    return out;
  }

  /// Tách đoạn văn quá dài theo ranh giới câu nhưng bảo toàn định dạng và ngữ cảnh đoạn trước.
  static List<EpubBlock> _splitOversizedParagraphs(
    List<EpubBlock> blocks, {
    required int maxChars,
  }) {
    final result = <EpubBlock>[];
    for (var idx = 0; idx < blocks.length; idx++) {
      final b = blocks[idx];
      final prevType = idx > 0 ? blocks[idx - 1].type : null;
      if (b.type != EpubBlockType.paragraph &&
          b.type != EpubBlockType.blockquote) {
        result.add(b);
        continue;
      }
      final fullRaw = b.runs.map((r) => r.text).join();
      if (fullRaw.trim().length <= maxChars) {
        if (prevType != null && b.prevBlockTypeOverride == null) {
          result.add(
            EpubBlock(
              id: b.id,
              type: b.type,
              runs: b.runs,
              imageBytes: b.imageBytes,
              imageAlt: b.imageAlt,
              tableRows: b.tableRows,
              footnotes: b.footnotes,
              sourceBlockId: b.sourceBlockId,
              sourceCharOffset: b.sourceCharOffset,
              isContinuation: b.isContinuation,
              prevBlockTypeOverride: prevType,
            ),
          );
        } else {
          result.add(b);
        }
        continue;
      }

      final sentences = RegExp(r'[^.!?…]+[.!?…]*\s*').allMatches(fullRaw).toList();
      if (sentences.length <= 1) {
        result.add(b);
        continue;
      }

      var sliceStart = 0;
      var sliceEnd = 0;
      var partIdx = 0;

      void flushSlice(int sStart, int sEnd) {
        var trimmedStart = sStart;
        var trimmedEnd = sEnd;
        while (trimmedStart < trimmedEnd &&
            RegExp(r'\s').hasMatch(fullRaw[trimmedStart])) {
          trimmedStart++;
        }
        while (trimmedEnd > trimmedStart &&
            RegExp(r'\s').hasMatch(fullRaw[trimmedEnd - 1])) {
          trimmedEnd--;
        }
        if (trimmedEnd <= trimmedStart) return;

        final slicedRuns = _sliceRuns(b.runs, trimmedStart, trimmedEnd);
        if (slicedRuns.isEmpty) return;

        final usedFootnoteIds = slicedRuns
            .map((r) => r.footnoteId)
            .whereType<String>()
            .toSet();
        final matchingFootnotes = b.footnotes
            .where((f) => usedFootnoteIds.contains(f.id))
            .toList();

        result.add(
          EpubBlock(
            id: partIdx == 0 ? b.id : '${b.id}_p$partIdx',
            type: b.type,
            runs: slicedRuns,
            footnotes: matchingFootnotes,
            sourceBlockId: b.canonicalId,
            sourceCharOffset: b.sourceCharOffset + trimmedStart,
            isContinuation: partIdx > 0 || b.isContinuation,
            prevBlockTypeOverride: partIdx == 0 ? prevType : EpubBlockType.paragraph,
          ),
        );
        partIdx++;
      }

      for (final m in sentences) {
        if (sliceEnd > sliceStart && (m.end - sliceStart) > maxChars) {
          flushSlice(sliceStart, sliceEnd);
          sliceStart = m.start;
        }
        sliceEnd = m.end;
      }
      if (sliceEnd > sliceStart) {
        flushSlice(sliceStart, sliceEnd);
      }
    }
    return result;
  }
}
