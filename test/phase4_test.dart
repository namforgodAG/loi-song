import 'package:flutter_test/flutter_test.dart';
import 'package:loi_song/data/models/user_profile.dart';
import 'package:loi_song/data/state/community_store.dart';

void main() {
  test('Đăng nhập, đăng xuất và đổi vai trò hoạt động đúng', () {
    final store = CommunityStore();
    expect(store.isSignedIn, isTrue);

    store.signOut();
    expect(store.isSignedIn, isFalse);
    expect(store.visibleGroups, isEmpty);

    store.signIn(
      provider: AuthProviderType.google,
      displayName: 'Trần Minh Tâm',
      email: 'tam@hoithanh.vn',
      role: UserRole.leader,
    );
    expect(store.isSignedIn, isTrue);
    expect(store.currentUser!.role, UserRole.leader);
    expect(store.currentUser!.role.canModerate, isTrue);

    store.switchRoleForDemo(UserRole.admin);
    expect(store.currentUser!.role, UserRole.admin);
  });

  test('Đưa trích dẫn sách vào thảo luận nhóm và trả lời theo luồng', () {
    final store = CommunityStore();
    final initialCount = store.selectedGroup.discussions.length;

    store.addDiscussion(
      groupId: 'g1',
      content: 'Đoạn này rất khích lệ mình.',
      bookExcerpt: 'Bình an thật đến từ Chúa.',
      bookSourceLabel: 'Suối Nguồn Bình An · Chương 1',
    );

    final added = store.selectedGroup.discussions.first;
    expect(store.selectedGroup.discussions.length, initialCount + 1);
    expect(added.bookExcerpt, 'Bình an thật đến từ Chúa.');
    expect(added.replyCount, 0);

    store.addReply(
      groupId: 'g1',
      discussionId: added.id,
      content: 'Amen, cảm ơn bạn đã chia sẻ!',
    );
    expect(store.selectedGroup.discussions.first.replyCount, 1);
  });

  test('Đăng lời cầu nguyện ẩn danh, hiệp nguyện và đánh dấu nhậm lời', () {
    final store = CommunityStore();
    final initialCount = store.prayers.length;

    store.addPrayer(
      content: 'Xin cầu thay cho chuyến đi truyền giáo.',
      groupName: 'Nhóm Gia Đình Quận 7',
      isAnonymous: true,
    );
    expect(store.prayers.length, initialCount + 1);

    final added = store.prayers.first;
    expect(added.isAnonymous, isTrue);
    expect(added.displayName, 'Ẩn danh');
    expect(added.prayedCount, 0);

    store.togglePrayed(added.id);
    expect(store.prayers.first.prayedCount, 1);
    expect(store.prayers.first.hasUserPrayed, isTrue);

    store.toggleAnswered(added.id);
    expect(store.prayers.first.isAnswered, isTrue);
  });
}
