import 'package:flutter_test/flutter_test.dart';
import 'package:loi_song/data/state/community_store.dart';
import 'package:loi_song/features/quiz/models/bible_quiz.dart';

void main() {
  test('CommunityStore tạo, sửa và xoá nhóm nhỏ chính xác', () {
    final store = CommunityStore();
    final initialCount = store.groups.length;

    final created = store.createGroup(
      name: 'Nhóm Gia Đình Bình Thạnh',
      schedule: 'Tối Thứ Tư · 19:30',
      location: 'Zoom hội thánh',
    );

    expect(store.groups.length, initialCount + 1);
    expect(store.selectedGroup.id, created.id);
    expect(store.selectedGroup.name, 'Nhóm Gia Đình Bình Thạnh');

    store.updateGroup(
      groupId: created.id,
      name: 'Nhóm Bình Thạnh (Mới)',
      schedule: 'Tối Thứ Bảy · 20:00',
      location: 'Phòng sinh hoạt',
    );
    expect(store.selectedGroup.name, 'Nhóm Bình Thạnh (Mới)');
    expect(store.selectedGroup.schedule, 'Tối Thứ Bảy · 20:00');

    final deleted = store.deleteGroup(created.id);
    expect(deleted, isTrue);
    expect(store.groups.length, initialCount);
  });

  test('BibleQuizData có câu hỏi hợp lệ theo Cựu Ước và Tân Ước', () {
    expect(BibleQuizData.questions.length, greaterThanOrEqualTo(8));
    for (final q in BibleQuizData.questions) {
      expect(q.options.length, 4);
      expect(q.correctIndex, inInclusiveRange(0, 3));
      expect(q.reference.isNotEmpty, isTrue);
    }
    expect(BibleQuizData.filterByCategory('Cựu Ước'), isNotEmpty);
    expect(BibleQuizData.filterByCategory('Tân Ước'), isNotEmpty);
  });
}
