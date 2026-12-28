import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../mock/mock_data.dart';
import '../models/book.dart';

/// Quản lý danh sách sách trong thư viện: thêm / nhập sách mới và xoá / gỡ sách.
class LibraryStore extends ChangeNotifier {
  LibraryStore({List<Book>? initialBooks})
    : _books = List<Book>.of(initialBooks ?? MockData.books);

  final List<Book> _books;

  List<Book> get books => List.unmodifiable(_books);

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

  /// Nhập thêm một cuốn sách mới vào đầu thư viện.
  void addBook(Book book) {
    _books.insert(0, book);
    notifyListeners();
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
    final newBook = Book(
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
    addBook(newBook);
    return newBook;
  }

  /// Xoá / gỡ một cuốn sách khỏi thư viện.
  bool removeBook(String bookId) {
    final before = _books.length;
    _books.removeWhere((b) => b.id == bookId);
    final removed = _books.length != before;
    if (removed) {
      notifyListeners();
    }
    return removed;
  }

  (Color, Color) _coverColorsForCategory(String category) {
    return switch (category) {
      'Kinh Thánh' => (const Color(0xFF7D4E24), const Color(0xFF4A2E14)),
      'Đời sống' => (const Color(0xFF3F5E4D), const Color(0xFF24382D)),
      'Thần học' => (const Color(0xFF5C4B66), const Color(0xFF33293A)),
      _ => (const Color(0xFF2D4A5E), const Color(0xFF1B2E3C)),
    };
  }
}
