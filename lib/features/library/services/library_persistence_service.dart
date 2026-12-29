import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../data/models/book.dart';

/// Kết quả khôi phục thư viện đã lưu cục bộ trên thiết bị.
class PersistedLibrarySnapshot {
  const PersistedLibrarySnapshot({
    required this.importedBooks,
    required this.removedBookIds,
  });

  final List<Book> importedBooks;
  final Set<String> removedBookIds;
}

/// Bộ lưu trữ **vĩnh viễn** sách người dùng thêm vào ứng dụng trên Android & iOS:
/// - Lưu tệp nhị phân lớn (`epubBytes`, `originalBytes`, `coverImageBytes`, `originalHtml`)
///   trực tiếp vào thư mục nội bộ riêng của ứng dụng (`filesDir` trên Android /
///   `ApplicationSupport` trên iOS) — không giới hạn dung lượng, không bị trình dọn rác xoá.
/// - Lưu chỉ mục metadata gọn nhẹ + danh sách sách mặc định đã gỡ trong `SharedPreferences`.
/// - Tự động dự phòng sang `SharedPreferences` nếu chạy trên môi trường không có ổ đĩa (Web / Test).
class LibraryPersistenceService {
  LibraryPersistenceService({this.overrideRootDirPath});

  static const String _manifestKey = 'thien_thu_imported_books_v1';
  static const String _removedIdsKey = 'thien_thu_removed_book_ids_v1';
  static const String _blobPrefix = 'thien_thu_book_blob_v1_';
  static const MethodChannel _appChannel = MethodChannel(
    'vn.hoithanh.loi_song/live_activity',
  );

  /// Cho phép truyền thư mục riêng khi chạy kiểm thử tự động.
  final String? overrideRootDirPath;
  String? _resolvedBooksDirPath;
  bool _probedDir = false;

  Future<Directory?> _resolveBooksDirectory() async {
    if (kIsWeb) return null;
    if (_resolvedBooksDirPath != null) {
      return Directory(_resolvedBooksDirPath!);
    }
    if (_probedDir && overrideRootDirPath == null) return null;
    _probedDir = true;

    String? basePath = overrideRootDirPath;
    if (basePath == null || basePath.isEmpty) {
      try {
        basePath = await _appChannel.invokeMethod<String>('getAppStorageDir');
      } catch (_) {
        basePath = null;
      }
    }

    if (basePath == null || basePath.isEmpty) return null;

    try {
      final dir = Directory('$basePath/thien_thu_books');
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      _resolvedBooksDirPath = dir.path;
      return dir;
    } catch (_) {
      return null;
    }
  }

  String _safeFolderName(String bookId) =>
      bookId.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');

  /// Lưu một cuốn sách mới nhập (tệp nhị phân + cập nhật chỉ mục).
  Future<void> saveImportedBook(
    Book book, {
    required List<Book> allCustomBooksInOrder,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final rootDir = await _resolveBooksDirectory();
    final sameOriginalAsEpub =
        book.epubBytes != null &&
        book.originalBytes != null &&
        (identical(book.epubBytes, book.originalBytes) ||
            book.epubBytes!.length == book.originalBytes!.length);

    if (rootDir != null) {
      final bookDir = Directory('${rootDir.path}/${_safeFolderName(book.id)}');
      if (!await bookDir.exists()) {
        await bookDir.create(recursive: true);
      }
      if (book.epubBytes != null && book.epubBytes!.isNotEmpty) {
        await File(
          '${bookDir.path}/book.epub',
        ).writeAsBytes(book.epubBytes!, flush: true);
      }
      if (!sameOriginalAsEpub &&
          book.originalBytes != null &&
          book.originalBytes!.isNotEmpty) {
        await File(
          '${bookDir.path}/original.bin',
        ).writeAsBytes(book.originalBytes!, flush: true);
      }
      if (book.coverImageBytes != null && book.coverImageBytes!.isNotEmpty) {
        await File(
          '${bookDir.path}/cover.bin',
        ).writeAsBytes(book.coverImageBytes!, flush: true);
      }
      if (book.originalHtml != null && book.originalHtml!.isNotEmpty) {
        await File(
          '${bookDir.path}/original.html',
        ).writeAsString(book.originalHtml!, flush: true);
      }
    } else {
      // Dự phòng cho môi trường Web hoặc kiểm thử không gắn ổ đĩa
      final blob = <String, dynamic>{
        if (book.epubBytes != null && book.epubBytes!.isNotEmpty)
          'epub': base64Encode(book.epubBytes!),
        if (!sameOriginalAsEpub &&
            book.originalBytes != null &&
            book.originalBytes!.isNotEmpty)
          'orig': base64Encode(book.originalBytes!),
        'sameOrig': sameOriginalAsEpub,
        if (book.coverImageBytes != null && book.coverImageBytes!.isNotEmpty)
          'cover': base64Encode(book.coverImageBytes!),
        if (book.originalHtml != null && book.originalHtml!.isNotEmpty)
          'html': book.originalHtml,
      };
      await prefs.setString('$_blobPrefix${book.id}', jsonEncode(blob));
    }

    await saveManifestOrder(allCustomBooksInOrder, prefs: prefs);
  }

  /// Cập nhật danh sách metadata theo đúng thứ tự kệ sách hiện tại.
  Future<void> saveManifestOrder(
    List<Book> customBooks, {
    SharedPreferences? prefs,
  }) async {
    final p = prefs ?? await SharedPreferences.getInstance();
    final encoded = customBooks.map(_encodeBookMeta).toList();
    await p.setString(_manifestKey, jsonEncode(encoded));
  }

  /// Xoá vĩnh viễn tệp sách nhập và đánh dấu sách mặc định đã gỡ (nếu có).
  Future<void> deleteBook(
    String bookId, {
    required bool isBuiltInDefault,
    required List<Book> remainingCustomBooks,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    if (isBuiltInDefault) {
      final removed = (prefs.getStringList(_removedIdsKey) ?? const <String>[])
          .toSet()
        ..add(bookId);
      await prefs.setStringList(_removedIdsKey, removed.toList());
    } else {
      await prefs.remove('$_blobPrefix$bookId');
      final rootDir = await _resolveBooksDirectory();
      if (rootDir != null) {
        final bookDir = Directory('${rootDir.path}/${_safeFolderName(bookId)}');
        if (await bookDir.exists()) {
          try {
            await bookDir.delete(recursive: true);
          } catch (_) {}
        }
      }
    }
    await saveManifestOrder(remainingCustomBooks, prefs: prefs);
  }

  /// Tải lại toàn bộ sách người dùng đã thêm + danh sách sách mặc định đã xoá khi mở app.
  Future<PersistedLibrarySnapshot> loadLibrary() async {
    final prefs = await SharedPreferences.getInstance();
    final removedIds =
        (prefs.getStringList(_removedIdsKey) ?? const <String>[]).toSet();
    final rawManifest = prefs.getString(_manifestKey);
    if (rawManifest == null || rawManifest.trim().isEmpty) {
      return PersistedLibrarySnapshot(
        importedBooks: const [],
        removedBookIds: removedIds,
      );
    }

    final rootDir = await _resolveBooksDirectory();
    final List<dynamic> decodedList;
    try {
      decodedList = jsonDecode(rawManifest) as List<dynamic>;
    } catch (_) {
      return PersistedLibrarySnapshot(
        importedBooks: const [],
        removedBookIds: removedIds,
      );
    }

    final restored = <Book>[];
    for (final item in decodedList) {
      if (item is! Map) continue;
      final map = Map<String, dynamic>.from(item);
      final id = (map['id'] ?? '').toString();
      if (id.isEmpty || removedIds.contains(id)) continue;

      Uint8List? epubBytes;
      Uint8List? originalBytes;
      Uint8List? coverBytes;
      String? originalHtml;

      if (rootDir != null) {
        final bookDir = Directory('${rootDir.path}/${_safeFolderName(id)}');
        if (await bookDir.exists()) {
          final epubFile = File('${bookDir.path}/book.epub');
          if (await epubFile.exists()) {
            try {
              epubBytes = await epubFile.readAsBytes();
            } catch (_) {}
          }
          final origFile = File('${bookDir.path}/original.bin');
          if (await origFile.exists()) {
            try {
              originalBytes = await origFile.readAsBytes();
            } catch (_) {}
          } else if (map['sameOriginalAsEpub'] == true) {
            originalBytes = epubBytes;
          }
          final coverFile = File('${bookDir.path}/cover.bin');
          if (await coverFile.exists()) {
            try {
              coverBytes = await coverFile.readAsBytes();
            } catch (_) {}
          }
          final htmlFile = File('${bookDir.path}/original.html');
          if (await htmlFile.exists()) {
            try {
              originalHtml = await htmlFile.readAsString();
            } catch (_) {}
          }
        }
      }

      // Kiểm tra bản dự phòng trong SharedPreferences nếu chưa đọc được từ thư mục
      if (epubBytes == null &&
          originalBytes == null &&
          coverBytes == null &&
          originalHtml == null) {
        final rawBlob = prefs.getString('$_blobPrefix$id');
        if (rawBlob != null && rawBlob.isNotEmpty) {
          try {
            final blob = jsonDecode(rawBlob) as Map<String, dynamic>;
            if (blob['epub'] is String) {
              epubBytes = base64Decode(blob['epub'] as String);
            }
            if (blob['orig'] is String) {
              originalBytes = base64Decode(blob['orig'] as String);
            } else if (blob['sameOrig'] == true) {
              originalBytes = epubBytes;
            }
            if (blob['cover'] is String) {
              coverBytes = base64Decode(blob['cover'] as String);
            }
            if (blob['html'] is String) {
              originalHtml = blob['html'] as String;
            }
          } catch (_) {}
        }
      }

      final paras = (map['sampleParagraphs'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .where((s) => s.trim().isNotEmpty)
          .toList();

      restored.add(
        Book(
          id: id,
          title: (map['title'] ?? 'Sách đã nhập').toString(),
          author: (map['author'] ?? 'Chưa rõ tác giả').toString(),
          category: (map['category'] ?? 'Đời sống').toString(),
          description: (map['description'] ?? '').toString(),
          totalChapters: (map['totalChapters'] as num?)?.toInt() ?? 1,
          currentChapter: (map['currentChapter'] as num?)?.toInt() ?? 1,
          progress: (map['progress'] as num?)?.toDouble() ?? 0.0,
          coverStartColor: Color(
            (map['coverStartColor'] as num?)?.toInt() ?? 0xFF2D4A5E,
          ),
          coverEndColor: Color(
            (map['coverEndColor'] as num?)?.toInt() ?? 0xFF1B2E3C,
          ),
          sampleParagraphs: paras.isNotEmpty
              ? paras
              : ['Sách "${map['title'] ?? ''}" đã được lưu trong thư viện.'],
          hasAudio: map['hasAudio'] == true,
          epubAssetPath: map['epubAssetPath'] as String?,
          epubBytes: epubBytes,
          originalBytes: originalBytes,
          coverImageBytes: coverBytes,
          originalHtml: originalHtml,
          formatLabel: (map['formatLabel'] ?? 'EPUB').toString(),
          sourceLabel: map['sourceLabel'] as String?,
        ),
      );
    }

    return PersistedLibrarySnapshot(
      importedBooks: restored,
      removedBookIds: removedIds,
    );
  }

  Map<String, dynamic> _encodeBookMeta(Book b) {
    final sameOriginalAsEpub =
        b.epubBytes != null &&
        b.originalBytes != null &&
        (identical(b.epubBytes, b.originalBytes) ||
            b.epubBytes!.length == b.originalBytes!.length);
    return {
      'id': b.id,
      'title': b.title,
      'author': b.author,
      'category': b.category,
      'description': b.description,
      'totalChapters': b.totalChapters,
      'currentChapter': b.currentChapter,
      'progress': b.progress,
      'coverStartColor': b.coverStartColor.toARGB32(),
      'coverEndColor': b.coverEndColor.toARGB32(),
      'sampleParagraphs': b.sampleParagraphs.take(120).toList(),
      'hasAudio': b.hasAudio,
      'epubAssetPath': b.epubAssetPath,
      'formatLabel': b.formatLabel,
      'sourceLabel': b.sourceLabel,
      'sameOriginalAsEpub': sameOriginalAsEpub,
    };
  }
}
