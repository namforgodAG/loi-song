import 'package:flutter_test/flutter_test.dart';
import 'package:loi_song/data/state/library_store.dart';

void main() {
  test('LibraryStore nhập sách mới và xoá/gỡ sách chính xác', () {
    final store = LibraryStore();
    final initialCount = store.books.length;

    final added = store.importBook(
      title: 'Ánh Sáng Trong Đêm',
      author: 'Trần Minh Quang',
      category: 'Tĩnh nguyện',
      contentText: 'Đoạn thứ nhất.\n\nĐoạn thứ hai.',
    );

    expect(store.books.length, initialCount + 1);
    expect(store.books.first.id, added.id);
    expect(store.books.first.title, 'Ánh Sáng Trong Đêm');
    expect(store.books.first.sampleParagraphs.length, 2);

    final filtered = store.filterByCategory('Tĩnh nguyện');
    expect(filtered.any((b) => b.id == added.id), isTrue);

    final removed = store.removeBook(added.id);
    expect(removed, isTrue);
    expect(store.books.length, initialCount);
    expect(store.findById(added.id), isNull);
  });
}
