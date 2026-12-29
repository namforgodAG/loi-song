import '../../../data/models/book.dart';
import '../models/cross_reference.dart';
import '../models/epub_document.dart';
import 'epub_parser.dart';

/// Công cụ **tham chiếu chéo toàn thư viện**:
/// - Quét **nội dung trong chính cuốn sách đang mở** (mọi chương).
/// - Quét **TẤT CẢ các sách khác** hiện có trong thư viện (sách mẫu + sách người dùng đã nhập).
/// - Tìm đoạn văn trùng khớp cụm từ bôi đen (không phân biệt hoa/thường & hỗ trợ tìm theo từ khoá).
/// - Sinh các liên kết tra cứu Internet an toàn (NVB 2002, BĐHĐ 2010, Google, Wikipedia tiếng Việt).
class CrossLibrarySearch {
  static final Map<String, List<_IndexedChapter>> _cache = {};

  /// Tìm các đoạn liên quan tới [phrase] **bên trong chính cuốn sách đang mở**.
  static List<CrossReference> searchCurrentDocument({
    required String phrase,
    required EpubDocument document,
    required String bookId,
    required String bookTitle,
    int maxResults = 8,
  }) {
    final query = phrase.trim();
    if (query.isEmpty || document.chapters.isEmpty) return const [];

    final queryLower = query.toLowerCase();
    final keywords = queryLower
        .split(RegExp(r'[\s,.;:!?“”"()]+'))
        .where((w) => w.length >= 2)
        .toSet();

    final scored = <(int score, CrossReference ref)>[];
    for (final ch in document.chapters) {
      for (final b in ch.blocks) {
        final para = b.plainText;
        if (para.isEmpty) continue;
        final paraLower = para.toLowerCase();
        var score = 0;
        if (paraLower.contains(queryLower)) {
          score += 100;
        } else if (keywords.isNotEmpty) {
          var matchedWords = 0;
          for (final kw in keywords) {
            if (paraLower.contains(kw)) matchedWords++;
          }
          if (matchedWords >= 2 || (keywords.length == 1 && matchedWords == 1)) {
            score += matchedWords * 15;
          }
        }
        if (score > 0) {
          final snippet = para.length > 210 ? '${para.substring(0, 210)}…' : para;
          scored.add((
            score,
            CrossReference(
              id: 'self_${bookId}_${ch.index}_${scored.length}',
              keyword: query,
              type: CrossReferenceType.book,
              title: ch.title,
              sourceLabel: 'Trong sách này · $bookTitle',
              excerpt: '“$snippet”',
              targetBookId: bookId,
              targetChapterIndex: ch.index,
            ),
          ));
        }
      }
    }

    scored.sort((a, b) => b.$1.compareTo(a.$1));
    return scored.take(maxResults).map((e) => e.$2).toList();
  }

  /// Tìm mọi tham chiếu liên quan tới [phrase] trên tất cả các sách trong [libraryBooks].
  static List<CrossReference> searchLibrary({
    required String phrase,
    required List<Book> libraryBooks,
    String? excludeBookId,
    int maxResults = 12,
  }) {
    final query = phrase.trim();
    if (query.isEmpty) return const [];

    final queryLower = query.toLowerCase();
    final keywords = queryLower
        .split(RegExp(r'[\s,.;:!?“”"()]+'))
        .where((w) => w.length >= 2)
        .toSet();

    final scored = <(int score, CrossReference ref)>[];

    for (final book in libraryBooks) {
      if (book.id == excludeBookId) continue;
      final chapters = _chaptersForBook(book);
      for (final ch in chapters) {
        for (final para in ch.paragraphs) {
          final paraLower = para.toLowerCase();
          var score = 0;
          if (paraLower.contains(queryLower)) {
            score += 100;
          } else if (keywords.isNotEmpty) {
            var matchedWords = 0;
            for (final kw in keywords) {
              if (paraLower.contains(kw)) matchedWords++;
            }
            if (matchedWords >= 2 || (keywords.length == 1 && matchedWords == 1)) {
              score += matchedWords * 15;
            }
          }

          if (score > 0) {
            final snippet = para.length > 210 ? '${para.substring(0, 210)}…' : para;
            scored.add((
              score,
              CrossReference(
                id: 'xref_${book.id}_${ch.index}_${scored.length}',
                keyword: query,
                type: CrossReferenceType.book,
                title: book.title,
                sourceLabel: '${book.author} · ${ch.title}',
                excerpt: '“$snippet”',
                targetBookId: book.id,
                targetChapterIndex: ch.index,
              ),
            ));
          }
        }
      }
    }

    scored.sort((a, b) => b.$1.compareTo(a.$1));

    // Giữ tối đa 3 đoạn trích mỗi sách để đa dạng kết quả.
    final perBook = <String, int>{};
    final results = <CrossReference>[];
    for (final item in scored) {
      final bid = item.$2.targetBookId ?? '';
      final count = perBook[bid] ?? 0;
      if (count >= 3) continue;
      perBook[bid] = count + 1;
      results.add(item.$2);
      if (results.length >= maxResults) break;
    }
    return results;
  }

  /// Tạo danh sách liên kết tra cứu Internet an toàn cho cụm từ [phrase].
  /// Ưu tiên cả hai bản Kinh Thánh mặc định: **NVB 2002** và **BĐHĐ 2010 / Truyền Thống**.
  static List<CrossReference> buildWebLinks(String phrase) {
    final query = phrase.trim();
    if (query.isEmpty) return const [];
    final encoded = Uri.encodeQueryComponent(query);
    return [
      CrossReference(
        id: 'web_bible_nvb_$encoded',
        keyword: query,
        type: CrossReferenceType.web,
        title: 'Kinh Thánh NVB 2002: “$query”',
        sourceLabel: 'BibleGateway · Bản Dịch Mới (NVB)',
        excerpt: 'Tra cứu trực tiếp cụm từ “$query” trong Kinh Thánh Bản Dịch Mới 2002 (NVB).',
        url: 'https://www.biblegateway.com/quicksearch/?quicksearch=$encoded&version=NVB',
      ),
      CrossReference(
        id: 'web_bible_bdhd_$encoded',
        keyword: query,
        type: CrossReferenceType.web,
        title: 'Kinh Thánh BĐHĐ 2010 / TT: “$query”',
        sourceLabel: 'BibleGateway · Tiếng Việt (VIET)',
        excerpt: 'Tìm các câu Kinh Thánh tương ứng để đối chiếu cùng Bản Hiệu Đính 2010.',
        url: 'https://www.biblegateway.com/quicksearch/?quicksearch=$encoded&version=VIET',
      ),
      CrossReference(
        id: 'web_google_$encoded',
        keyword: query,
        type: CrossReferenceType.web,
        title: 'Tìm trên Google: “$query”',
        sourceLabel: 'Trình duyệt trong app an toàn',
        excerpt: 'Xem bài giảng, giải nghĩa và tài liệu học tập trên Internet.',
        url: 'https://www.google.com/search?q=$encoded',
      ),
      CrossReference(
        id: 'web_wiki_$encoded',
        keyword: query,
        type: CrossReferenceType.web,
        title: 'Tra Wikipedia: “$query”',
        sourceLabel: 'Wikipedia Tiếng Việt',
        excerpt: 'Tìm hiểu bối cảnh lịch sử, địa danh và thuật ngữ thần học.',
        url: 'https://vi.wikipedia.org/w/index.php?search=$encoded',
      ),
    ];
  }

  static List<_IndexedChapter> _chaptersForBook(Book book) {
    final cached = _cache[book.id];
    if (cached != null) return cached;

    final list = <_IndexedChapter>[];
    if (book.epubBytes != null && book.epubBytes!.isNotEmpty) {
      try {
        final doc = EpubParser.parseBytesCached(
          book.epubBytes!,
          cacheKey: book.id,
        );
        for (final ch in doc.chapters) {
          final paras = ch.blocks
              .map((b) => b.plainText)
              .where((t) => t.isNotEmpty)
              .toList();
          if (paras.isNotEmpty) {
            list.add(_IndexedChapter(ch.index, ch.title, paras));
          }
        }
      } catch (_) {}
    }

    if (list.isEmpty && book.sampleParagraphs.isNotEmpty) {
      list.add(
        _IndexedChapter(0, 'Chương 1', book.sampleParagraphs),
      );
    }

    if (list.isNotEmpty) {
      _cache[book.id] = list;
    }
    return list;
  }

  static void clearCacheForBook(String bookId) {
    _cache.remove(bookId);
    EpubParser.evictCache(bookId);
  }
}

class _IndexedChapter {
  const _IndexedChapter(this.index, this.title, this.paragraphs);

  final int index;
  final String title;
  final List<String> paragraphs;
}
