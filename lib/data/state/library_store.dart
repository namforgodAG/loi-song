import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../features/library/services/library_persistence_service.dart';
import '../../features/reader/services/cross_library_search.dart';
import '../../features/reader/services/reader_storage.dart';
import '../mock/mock_data.dart';
import '../models/book.dart';

/// Quản lý danh sách sách trong thư viện: thêm / nhập sách mới, xoá / gỡ sách
/// và **lưu trữ vĩnh viễn** trên bộ nhớ nội bộ của thiết bị qua các lần tắt/mở app.
class LibraryStore extends ChangeNotifier {
  LibraryStore({
    List<Book>? initialBooks,
    LibraryPersistenceService? persistence,
  }) : _books = List<Book>.of(initialBooks ?? MockData.books),
       _defaultBookIds = (initialBooks ?? MockData.books)
           .map((b) => b.id)
           .toSet(),
       _persistence = persistence ?? LibraryPersistenceService();

  final List<Book> _books;
  final Set<String> _defaultBookIds;
  final LibraryPersistenceService _persistence;
  Future<void> _writeQueue = Future<void>.value();
  bool _initialized = false;

  bool get isInitialized => _initialized;

  List<Book> get books => List.unmodifiable(_books);

  List<Book> get _customBooks =>
      _books.where((b) => !_defaultBookIds.contains(b.id)).toList();

  /// Khôi phục toàn bộ sách người dùng đã nhập + tiến độ đọc đã lưu trên máy.
  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    try {
      final snapshot = await _persistence.loadLibrary();
      if (snapshot.removedBookIds.isNotEmpty) {
        _books.removeWhere((b) => snapshot.removedBookIds.contains(b.id));
      }
      if (snapshot.importedBooks.isNotEmpty) {
        final existingIds = _books.map((b) => b.id).toSet();
        final toPrepend = snapshot.importedBooks
            .where((b) => !existingIds.contains(b.id))
            .toList();
        if (toPrepend.isNotEmpty) {
          _books.insertAll(0, toPrepend);
        }
      }
      // Đồng bộ chương đang đọc & phần trăm tiến độ đã lưu cho từng cuốn sách trên kệ
      for (var i = 0; i < _books.length; i++) {
        final b = _books[i];
        final pos = await ReaderStorage.loadPosition(b.id);
        if (pos != null) {
          final currentCh = (pos.chapterIndex + 1).clamp(
            1,
            b.totalChapters < 1 ? 1 : b.totalChapters,
          );
          _books[i] = b.copyWith(
            currentChapter: currentCh,
            progress: pos.progress.clamp(0.0, 1.0),
          );
        }
      }
      notifyListeners();
    } catch (_) {
      // Giữ nguyên danh sách mặc định an toàn nếu bộ nhớ thiết bị gặp lỗi.
    }
  }

  Future<void> _enqueueWrite(Future<void> Function() task) {
    _writeQueue = _writeQueue.then((_) => task()).catchError((_) {});
    return _writeQueue;
  }

  List<Book> filterByCategory(String category) {
    if (category == 'Tất cả') return List.unmodifiable(_books);
    return _books.where((book) => book.category == category).toList();
  }

  Book? findById(String id) {
    for (final book in _books) {
      if (book.id == id) return book;
    }
    return null;
  }

  /// Nhập thêm một cuốn sách mới vào đầu thư viện và tự động lưu xuống bộ nhớ máy.
  void addBook(Book book) {
    _books.removeWhere((b) => b.id == book.id);
    _books.insert(0, book);
    notifyListeners();
    final customSnapshot = _customBooks;
    unawaited(
      _enqueueWrite(
        () => _persistence.saveImportedBook(
          book,
          allCustomBooksInOrder: customSnapshot,
        ),
      ),
    );
  }

  /// Nhập thêm sách và chờ ghi xong hoàn toàn xuống ổ đĩa trước khi đóng bảng nhập.
  Future<void> addBookAndPersist(Book book) async {
    _books.removeWhere((b) => b.id == book.id);
    _books.insert(0, book);
    notifyListeners();
    final customSnapshot = _customBooks;
    await _enqueueWrite(
      () => _persistence.saveImportedBook(
        book,
        allCustomBooksInOrder: customSnapshot,
      ),
    );
  }

  Book _buildManualBook({
    required String title,
    required String author,
    required String category,
    String? contentText,
    String? epubAssetPath,
    Uint8List? coverImageBytes,
    String formatLabel = 'TXT',
  }) {
    final trimmedTitle = title.trim();
    final trimmedAuthor = author.trim().isEmpty
        ? 'Chưa rõ tác giả'
        : author.trim();
    final paragraphs = (contentText ?? '')
        .split(RegExp(r'\n+'))
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();

    final colorPalette = _coverColorsForCategory(category);
    return Book(
      id: 'b_custom_${DateTime.now().microsecondsSinceEpoch}',
      title: trimmedTitle,
      author: trimmedAuthor,
      category: category,
      description: paragraphs.isNotEmpty
          ? paragraphs.first
          : 'Sách được nhập vào thư viện cá nhân.',
      totalChapters: 1,
      currentChapter: 1,
      progress: 0.0,
      coverStartColor: colorPalette.$1,
      coverEndColor: colorPalette.$2,
      epubAssetPath: epubAssetPath,
      coverImageBytes: coverImageBytes,
      formatLabel: formatLabel,
      sourceLabel: 'Nhập tay / Dán chữ',
      sampleParagraphs: paragraphs.isNotEmpty
          ? paragraphs
          : ['Đây là nội dung khởi đầu của cuốn sách "$trimmedTitle".'],
    );
  }

  /// Tạo nhanh sách mới từ thông tin nhập tay hoặc nội dung dán vào.
  Book importBook({
    required String title,
    required String author,
    required String category,
    String? contentText,
    String? epubAssetPath,
    Uint8List? coverImageBytes,
    String formatLabel = 'TXT',
  }) {
    final newBook = _buildManualBook(
      title: title,
      author: author,
      category: category,
      contentText: contentText,
      epubAssetPath: epubAssetPath,
      coverImageBytes: coverImageBytes,
      formatLabel: formatLabel,
    );
    addBook(newBook);
    return newBook;
  }

  /// Tạo sách nhập tay và chờ lưu hoàn tất xuống bộ nhớ thiết bị.
  Future<Book> importBookAndPersist({
    required String title,
    required String author,
    required String category,
    String? contentText,
    String? epubAssetPath,
    Uint8List? coverImageBytes,
    String formatLabel = 'TXT',
  }) async {
    final newBook = _buildManualBook(
      title: title,
      author: author,
      category: category,
      contentText: contentText,
      epubAssetPath: epubAssetPath,
      coverImageBytes: coverImageBytes,
      formatLabel: formatLabel,
    );
    await addBookAndPersist(newBook);
    return newBook;
  }

  /// Cập nhật chương hiện tại & phần trăm tiến độ đọc lên kệ sách và lưu lại.
  void updateReadingProgress(
    String bookId, {
    required int currentChapter,
    required double progress,
  }) {
    final idx = _books.indexWhere((b) => b.id == bookId);
    if (idx < 0) return;
    final old = _books[idx];
    final clampedCh = currentChapter.clamp(
      1,
      old.totalChapters < 1 ? 1 : old.totalChapters,
    );
    final clampedProg = progress.clamp(0.0, 1.0);
    if (old.currentChapter == clampedCh &&
        (old.progress - clampedProg).abs() < 0.005) {
      return;
    }
    _books[idx] = old.copyWith(
      currentChapter: clampedCh,
      progress: clampedProg,
    );
    notifyListeners();
    if (!_defaultBookIds.contains(bookId)) {
      final customSnapshot = _customBooks;
      unawaited(
        _enqueueWrite(() => _persistence.saveManifestOrder(customSnapshot)),
      );
    }
  }

  /// Xoá / gỡ một cuốn sách khỏi thư viện và xoá tệp đã lưu trên thiết bị.
  bool removeBook(String bookId) {
    final before = _books.length;
    final isBuiltIn = _defaultBookIds.contains(bookId);
    _books.removeWhere((b) => b.id == bookId);
    final removed = _books.length != before;
    if (removed) {
      CrossLibrarySearch.clearCacheForBook(bookId);
      notifyListeners();
      final customSnapshot = _customBooks;
      unawaited(
        _enqueueWrite(
          () => _persistence.deleteBook(
            bookId,
            isBuiltInDefault: isBuiltIn,
            remainingCustomBooks: customSnapshot,
          ),
        ),
      );
    }
    return removed;
  }

  /// Chờ mọi thao tác ghi xuống ổ đĩa hoàn tất (hữu ích trong kiểm thử).
  Future<void> flushPersistence() => _writeQueue;

  (Color, Color) _coverColorsForCategory(String category) {
    return switch (category) {
      'Kinh Thánh' => (const Color(0xFF7D4E24), const Color(0xFF4A2E14)),
      'Đời sống' => (const Color(0xFF3F5E4D), const Color(0xFF24382D)),
      'Thần học' => (const Color(0xFF5C4B66), const Color(0xFF33293A)),
      _ => (const Color(0xFF2D4A5E), const Color(0xFF1B2E3C)),
    };
  }
}
