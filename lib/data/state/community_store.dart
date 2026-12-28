import 'package:flutter/foundation.dart';

import '../models/prayer_request.dart';
import '../models/small_group.dart';
import '../models/user_profile.dart';

/// Bộ quản lý trạng thái cộng đồng (dùng dữ liệu mẫu cục bộ ở bản MVP,
/// sẵn sàng thay thế bằng repository kết nối Supabase ở bước triển khai).
class CommunityStore extends ChangeNotifier {
  CommunityStore({
    UserProfile? initialUser,
    List<SmallGroupInfo>? initialGroups,
    List<PrayerRequest>? initialPrayers,
  }) : _currentUser = initialUser ?? _defaultUser,
       _groups = initialGroups ?? _defaultGroups,
       _prayers = initialPrayers ?? _defaultPrayers,
       _selectedGroupId = (initialGroups ?? _defaultGroups).first.id;

  static const UserProfile _defaultUser = UserProfile(
    id: 'u_minh_an',
    displayName: 'Nguyễn Minh An',
    email: 'minhan@hoithanh.vn',
    role: UserRole.member,
    provider: AuthProviderType.email,
    groupIds: ['g1', 'g2'],
  );

  static const List<SmallGroupInfo> _defaultGroups = [
    SmallGroupInfo(
      id: 'g1',
      name: 'Nhóm Gia Đình Quận 7',
      schedule: 'Tối Thứ Năm · 19:30',
      location: 'Nhà anh chị Hùng – Thảo (hoặc trực tuyến qua Zoom)',
      memberCount: 12,
      currentLessonTitle: 'Bài 4: Bình an giữa thử thách',
      currentLessonSubtitle: 'Kinh Thánh nền tảng: Thi Thiên 23:1–6',
      readingMinutes: 15,
      hasVideoLesson: true,
      discussions: [
        DiscussionMessage(
          id: 'd1',
          authorName: 'Anh Minh Đức',
          content:
              'Câu “dẫn tôi đến mé nước bình tịnh” nhắc mình rằng Chúa không ép buộc vội vàng, mà Ngài dẫn dắt từng bước nhẹ nhàng.',
          timeAgo: '1 giờ trước',
          bookExcerpt:
              'Bình an thật không đến từ hoàn cảnh hoàn hảo, mà từ sự hiện diện bền vững của Chúa.',
          bookSourceLabel: 'Suối Nguồn Bình An · Chương 1',
          replies: [
            DiscussionReply(
              id: 'r1',
              authorName: 'Chị Thảo Vy',
              content: 'Đúng rồi anh ạ, câu này tuần này em cũng đọc đi đọc lại nhiều lần.',
              timeAgo: '42 phút trước',
            ),
            DiscussionReply(
              id: 'r2',
              authorName: 'Anh Hùng',
              content: 'Tối Thứ Năm mình cùng chia sẻ thêm cách giữ tĩnh lặng mỗi sáng nhé!',
              timeAgo: '15 phút trước',
            ),
          ],
        ),
        DiscussionMessage(
          id: 'd2',
          authorName: 'Chị Thảo Vy',
          content:
              'Mọi người chuẩn bị câu hỏi số 3 trong chương 5 sách Suối Nguồn Bình An để tối Thứ Năm cùng chia sẻ nhé!',
          timeAgo: 'Hôm qua',
        ),
      ],
    ),
    SmallGroupInfo(
      id: 'g2',
      name: 'Nhóm Thanh Niên',
      schedule: 'Tối Thứ Sáu · 20:00',
      location: 'Phòng sinh hoạt tầng 2 — Hội thánh',
      memberCount: 18,
      currentLessonTitle: 'Bài 2: Đọc chậm Thi Thiên',
      currentLessonSubtitle: 'Kinh Thánh nền tảng: Thi Thiên 42:1–5',
      readingMinutes: 12,
      hasVideoLesson: true,
      discussions: [
        DiscussionMessage(
          id: 'd3',
          authorName: 'Bảo Trân',
          content:
              'Khi đối diện với áp lực công việc, cách cầu nguyện chân thật như tác giả Thi Thiên giúp lòng mình nhẹ hơn rất nhiều.',
          timeAgo: '3 giờ trước',
          replies: [
            DiscussionReply(
              id: 'r3',
              authorName: 'Quốc Huy',
              content: 'Cảm ơn Trân đã chia sẻ, rất khích lệ!',
              timeAgo: '1 giờ trước',
            ),
          ],
        ),
      ],
    ),
  ];

  static const List<PrayerRequest> _defaultPrayers = [
    PrayerRequest(
      id: 'p1',
      authorName: 'Chị Lan Anh',
      groupName: 'Nhóm Gia Đình Quận 7',
      timeAgo: '2 giờ trước',
      content:
          'Xin hội thánh cùng cầu thay cho ca phẫu thuật của mẹ em vào sáng thứ Năm tuần này được bình an và bác sĩ có sự khôn ngoan.',
      prayedCount: 14,
    ),
    PrayerRequest(
      id: 'p2',
      authorName: 'Thành viên',
      groupName: 'Nhóm Thanh Niên',
      timeAgo: '5 giờ trước',
      content:
          'Xin Chúa dẫn dắt quyết định chuyển công việc mới và giữ lòng em luôn bình an, trung tín.',
      prayedCount: 9,
      isAnonymous: true,
      hasUserPrayed: true,
    ),
    PrayerRequest(
      id: 'p3',
      authorName: 'Anh Hoàng Nam',
      groupName: 'Nhóm Trung Niên',
      timeAgo: '1 ngày trước',
      content:
          'Cảm tạ Chúa! Cháu bé nhà em đã hết sốt và xuất viện sáng nay. Xin cảm ơn cả nhóm đã hiệp nguyện.',
      prayedCount: 23,
      isAnswered: true,
    ),
  ];

  UserProfile? _currentUser;
  List<SmallGroupInfo> _groups;
  List<PrayerRequest> _prayers;
  String _selectedGroupId;

  UserProfile? get currentUser => _currentUser;
  bool get isSignedIn => _currentUser != null;
  List<SmallGroupInfo> get groups => List.unmodifiable(_groups);
  List<PrayerRequest> get prayers => List.unmodifiable(_prayers);
  String get selectedGroupId => _selectedGroupId;

  SmallGroupInfo get selectedGroup {
    return _groups.firstWhere(
      (g) => g.id == _selectedGroupId,
      orElse: () => _groups.first,
    );
  }

  /// Danh sách nhóm mà người dùng được phép xem (theo vai trò).
  List<SmallGroupInfo> get visibleGroups {
    final user = _currentUser;
    if (user == null) return [];
    if (user.role == UserRole.admin) return List.unmodifiable(_groups);
    return _groups.where((g) => user.groupIds.contains(g.id)).toList();
  }

  void selectGroup(String groupId) {
    if (_selectedGroupId == groupId) return;
    _selectedGroupId = groupId;
    notifyListeners();
  }

  void signIn({
    required AuthProviderType provider,
    String? email,
    String? displayName,
    UserRole role = UserRole.member,
  }) {
    final resolvedEmail = (email != null && email.trim().isNotEmpty)
        ? email.trim()
        : switch (provider) {
            AuthProviderType.google => 'minhan.google@hoithanh.vn',
            AuthProviderType.apple => 'minhan.apple@hoithanh.vn',
            AuthProviderType.email => 'thanhvien@hoithanh.vn',
          };
    final resolvedName = (displayName != null && displayName.trim().isNotEmpty)
        ? displayName.trim()
        : _defaultUser.displayName;

    _currentUser = UserProfile(
      id: 'u_${DateTime.now().millisecondsSinceEpoch}',
      displayName: resolvedName,
      email: resolvedEmail,
      role: role,
      provider: provider,
      groupIds: const ['g1', 'g2'],
    );
    notifyListeners();
  }

  void signOut() {
    _currentUser = null;
    notifyListeners();
  }

  void switchRoleForDemo(UserRole role) {
    final user = _currentUser;
    if (user == null) return;
    _currentUser = user.copyWith(role: role);
    notifyListeners();
  }

  /// Tạo nhóm nhỏ mới và tự động thêm người tạo vào nhóm.
  SmallGroupInfo createGroup({
    required String name,
    required String schedule,
    required String location,
    String currentLessonTitle = 'Bài 1: Giới thiệu nhóm nhỏ',
    String currentLessonSubtitle = 'Kinh Thánh nền tảng: Công Vụ 2:42–47',
  }) {
    final newId = 'g_${DateTime.now().microsecondsSinceEpoch}';
    final group = SmallGroupInfo(
      id: newId,
      name: name.trim(),
      schedule: schedule.trim().isEmpty ? 'Đang cập nhật lịch' : schedule.trim(),
      location: location.trim().isEmpty ? 'Trực tuyến qua Zoom' : location.trim(),
      memberCount: 1,
      currentLessonTitle: currentLessonTitle.trim().isEmpty
          ? 'Bài 1: Giới thiệu nhóm nhỏ'
          : currentLessonTitle.trim(),
      currentLessonSubtitle: currentLessonSubtitle.trim().isEmpty
          ? 'Kinh Thánh nền tảng: Công Vụ 2:42–47'
          : currentLessonSubtitle.trim(),
      readingMinutes: 15,
      hasVideoLesson: false,
      discussions: const [],
    );
    _groups = [group, ..._groups];
    final user = _currentUser;
    if (user != null && !user.groupIds.contains(newId)) {
      _currentUser = user.copyWith(groupIds: [newId, ...user.groupIds]);
    }
    _selectedGroupId = newId;
    notifyListeners();
    return group;
  }

  /// Sửa thông tin một nhóm nhỏ đã có.
  void updateGroup({
    required String groupId,
    required String name,
    required String schedule,
    required String location,
    String? currentLessonTitle,
    String? currentLessonSubtitle,
  }) {
    _groups = _groups.map((group) {
      if (group.id != groupId) return group;
      return group.copyWith(
        name: name.trim().isEmpty ? group.name : name.trim(),
        schedule: schedule.trim().isEmpty ? group.schedule : schedule.trim(),
        location: location.trim().isEmpty ? group.location : location.trim(),
        currentLessonTitle: currentLessonTitle?.trim().isNotEmpty == true
            ? currentLessonTitle!.trim()
            : group.currentLessonTitle,
        currentLessonSubtitle: currentLessonSubtitle?.trim().isNotEmpty == true
            ? currentLessonSubtitle!.trim()
            : group.currentLessonSubtitle,
      );
    }).toList();
    notifyListeners();
  }

  /// Xoá một nhóm nhỏ khỏi danh sách.
  bool deleteGroup(String groupId) {
    final before = _groups.length;
    _groups = _groups.where((g) => g.id != groupId).toList();
    final removed = _groups.length != before;
    if (removed) {
      final user = _currentUser;
      if (user != null) {
        _currentUser = user.copyWith(
          groupIds: user.groupIds.where((id) => id != groupId).toList(),
        );
      }
      if (_selectedGroupId == groupId) {
        _selectedGroupId = _groups.isNotEmpty ? _groups.first.id : '';
      }
      notifyListeners();
    }
    return removed;
  }

  /// Thêm một chủ đề thảo luận mới (có thể kèm đoạn trích từ sách).
  void addDiscussion({
    required String groupId,
    required String content,
    String? bookExcerpt,
    String? bookSourceLabel,
  }) {
    final author = _currentUser?.displayName ?? 'Thành viên';
    final newMessage = DiscussionMessage(
      id: 'd_${DateTime.now().microsecondsSinceEpoch}',
      authorName: author,
      content: content.trim(),
      timeAgo: 'Vừa xong',
      bookExcerpt: bookExcerpt?.trim(),
      bookSourceLabel: bookSourceLabel?.trim(),
    );
    _groups = _groups.map((group) {
      if (group.id != groupId) return group;
      return group.copyWith(discussions: [newMessage, ...group.discussions]);
    }).toList();
    _selectedGroupId = groupId;
    notifyListeners();
  }

  /// Trả lời một bình luận theo luồng.
  void addReply({
    required String groupId,
    required String discussionId,
    required String content,
  }) {
    final trimmed = content.trim();
    if (trimmed.isEmpty) return;
    final author = _currentUser?.displayName ?? 'Thành viên';
    final reply = DiscussionReply(
      id: 'r_${DateTime.now().microsecondsSinceEpoch}',
      authorName: author,
      content: trimmed,
      timeAgo: 'Vừa xong',
    );
    _groups = _groups.map((group) {
      if (group.id != groupId) return group;
      final nextDiscussions = group.discussions.map((d) {
        if (d.id != discussionId) return d;
        return d.copyWith(replies: [...d.replies, reply]);
      }).toList();
      return group.copyWith(discussions: nextDiscussions);
    }).toList();
    notifyListeners();
  }

  /// Đăng lời cầu nguyện mới (hỗ trợ ẩn danh).
  void addPrayer({
    required String content,
    required String groupName,
    required bool isAnonymous,
  }) {
    final trimmed = content.trim();
    if (trimmed.isEmpty) return;
    final request = PrayerRequest(
      id: 'p_${DateTime.now().microsecondsSinceEpoch}',
      authorName: _currentUser?.displayName ?? 'Thành viên',
      groupName: groupName,
      timeAgo: 'Vừa xong',
      content: trimmed,
      prayedCount: 0,
      isAnonymous: isAnonymous,
    );
    _prayers = [request, ..._prayers];
    notifyListeners();
  }

  /// Bật/tắt nút "Tôi đã cầu nguyện".
  void togglePrayed(String prayerId) {
    _prayers = _prayers.map((item) {
      if (item.id != prayerId) return item;
      final next = !item.hasUserPrayed;
      return item.copyWith(
        hasUserPrayed: next,
        prayedCount: (item.prayedCount + (next ? 1 : -1)).clamp(0, 999999),
      );
    }).toList();
    notifyListeners();
  }

  /// Đánh dấu "Đã được nhậm lời" (hoặc hoàn tác).
  void toggleAnswered(String prayerId) {
    _prayers = _prayers.map((item) {
      if (item.id != prayerId) return item;
      return item.copyWith(isAnswered: !item.isAnswered);
    }).toList();
    notifyListeners();
  }
}
