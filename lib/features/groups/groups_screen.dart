import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../data/models/small_group.dart';
import '../../data/state/community_store.dart';
import '../video/models/video_lesson.dart';
import '../video/video_player_screen.dart';

class GroupsScreen extends StatefulWidget {
  const GroupsScreen({super.key, required this.store});

  final CommunityStore store;

  @override
  State<GroupsScreen> createState() => _GroupsScreenState();
}

class _GroupsScreenState extends State<GroupsScreen> {
  final Set<String> _expandedDiscussionIds = {};

  void _openNewDiscussionSheet(SmallGroupInfo group) {
    final palette = context.palette;
    final controller = TextEditingController();

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: palette.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppSpacing.radiusLg),
        ),
      ),
      builder: (context) => Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.xl,
          AppSpacing.lg,
          AppSpacing.xl,
          MediaQuery.viewInsetsOf(context).bottom + AppSpacing.xl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Chia sẻ trong ${group.name}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: controller,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: 'Viết suy ngẫm hoặc câu hỏi cho bài học tuần này...',
                filled: true,
                fillColor: palette.background,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: palette.accent,
                  foregroundColor: palette.accentOnColor,
                ),
                onPressed: () {
                  final text = controller.text.trim();
                  if (text.isEmpty) return;
                  widget.store.addDiscussion(groupId: group.id, content: text);
                  Navigator.pop(context);
                },
                child: const Text('Đăng thảo luận'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openReplySheet(SmallGroupInfo group, DiscussionMessage discussion) {
    final palette = context.palette;
    final controller = TextEditingController();

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: palette.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppSpacing.radiusLg),
        ),
      ),
      builder: (context) => Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.xl,
          AppSpacing.lg,
          AppSpacing.xl,
          MediaQuery.viewInsetsOf(context).bottom + AppSpacing.xl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Trả lời ${discussion.authorName}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              discussion.content,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: controller,
              maxLines: 2,
              autofocus: true,
              decoration: InputDecoration(
                hintText: 'Viết phản hồi của bạn...',
                filled: true,
                fillColor: palette.background,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: palette.accent,
                  foregroundColor: palette.accentOnColor,
                ),
                onPressed: () {
                  final text = controller.text.trim();
                  if (text.isEmpty) return;
                  widget.store.addReply(
                    groupId: group.id,
                    discussionId: discussion.id,
                    content: text,
                  );
                  setState(() => _expandedDiscussionIds.add(discussion.id));
                  Navigator.pop(context);
                },
                child: const Text('Gửi phản hồi'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openGroupFormSheet({SmallGroupInfo? existing}) {
    final palette = context.palette;
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final scheduleCtrl = TextEditingController(text: existing?.schedule ?? '');
    final locationCtrl = TextEditingController(text: existing?.location ?? '');
    final lessonCtrl = TextEditingController(
      text: existing?.currentLessonTitle ?? '',
    );
    final subCtrl = TextEditingController(
      text: existing?.currentLessonSubtitle ?? '',
    );
    String? errorText;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: palette.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppSpacing.radiusLg),
        ),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.xl,
            AppSpacing.lg,
            AppSpacing.xl,
            MediaQuery.viewInsetsOf(sheetCtx).bottom + AppSpacing.xl,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  existing == null ? 'Tạo nhóm nhỏ mới' : 'Sửa thông tin nhóm',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpacing.sm),
                TextField(
                  controller: nameCtrl,
                  onChanged: (_) {
                    if (errorText != null) setModalState(() => errorText = null);
                  },
                  decoration: InputDecoration(
                    labelText: 'Tên nhóm nhỏ *',
                    hintText: 'Ví dụ: Nhóm Gia Đình Bình Thạnh',
                    errorText: errorText,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                TextField(
                  controller: scheduleCtrl,
                  decoration: InputDecoration(
                    labelText: 'Lịch sinh hoạt',
                    hintText: 'Ví dụ: Tối Thứ Tư · 19:30',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                TextField(
                  controller: locationCtrl,
                  decoration: InputDecoration(
                    labelText: 'Địa điểm / Link họp',
                    hintText: 'Ví dụ: Phòng nhóm tầng 2 hoặc Zoom',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                TextField(
                  controller: lessonCtrl,
                  decoration: InputDecoration(
                    labelText: 'Bài học tuần này',
                    hintText: 'Ví dụ: Bài 1: Sống trong ân điển',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                TextField(
                  controller: subCtrl,
                  decoration: InputDecoration(
                    labelText: 'Kinh Thánh nền tảng',
                    hintText: 'Ví dụ: Thi Thiên 23:1–6',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: palette.accent,
                      foregroundColor: palette.accentOnColor,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                    ),
                    onPressed: () {
                      final name = nameCtrl.text.trim();
                      if (name.isEmpty) {
                        setModalState(
                          () => errorText = 'Vui lòng nhập tên nhóm.',
                        );
                        return;
                      }
                      if (existing == null) {
                        widget.store.createGroup(
                          name: name,
                          schedule: scheduleCtrl.text,
                          location: locationCtrl.text,
                          currentLessonTitle: lessonCtrl.text,
                          currentLessonSubtitle: subCtrl.text,
                        );
                      } else {
                        widget.store.updateGroup(
                          groupId: existing.id,
                          name: name,
                          schedule: scheduleCtrl.text,
                          location: locationCtrl.text,
                          currentLessonTitle: lessonCtrl.text,
                          currentLessonSubtitle: subCtrl.text,
                        );
                      }
                      Navigator.pop(sheetCtx);
                    },
                    child: Text(existing == null ? 'Tạo nhóm' : 'Lưu thay đổi'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _confirmDeleteGroup(SmallGroupInfo group) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Xoá nhóm nhỏ?'),
        content: Text(
          'Bạn có chắc muốn xoá nhóm “${group.name}” cùng toàn bộ thảo luận của nhóm không?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Huỷ'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: const Text('Xoá nhóm'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      widget.store.deleteGroup(group.id);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đã xoá nhóm “${group.name}”.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final groups = widget.store.visibleGroups;
        if (groups.isEmpty) {
          return SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.store.isSignedIn
                          ? 'Chưa có nhóm nhỏ nào.'
                          : 'Hãy đăng nhập ở mục Cá nhân để xem hoặc tạo nhóm nhỏ.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    if (widget.store.isSignedIn) ...[
                      const SizedBox(height: AppSpacing.md),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: palette.accent,
                          foregroundColor: palette.accentOnColor,
                        ),
                        onPressed: () => _openGroupFormSheet(),
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('Tạo nhóm nhỏ mới'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        }

        final group = widget.store.selectedGroup;

        return SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screenPadding,
              AppSpacing.md,
              AppSpacing.screenPadding,
              AppSpacing.xxl,
            ),
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Nhóm nhỏ (${groups.length})',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => _openGroupFormSheet(),
                        style: OutlinedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          shape: const RoundedRectangleBorder(
                            borderRadius: AppSpacing.pillRadius,
                          ),
                        ),
                        icon: const Icon(Icons.add_rounded, size: 16),
                        label: const Text('Tạo nhóm', style: TextStyle(fontSize: 12.5)),
                      ),
                      FilledButton.icon(
                        onPressed: () => _openNewDiscussionSheet(group),
                        style: FilledButton.styleFrom(
                          backgroundColor: palette.accent,
                          foregroundColor: palette.accentOnColor,
                          visualDensity: VisualDensity.compact,
                          shape: const RoundedRectangleBorder(
                            borderRadius: AppSpacing.pillRadius,
                          ),
                        ),
                        icon: const Icon(Icons.edit_outlined, size: 15),
                        label: const Text('Thảo luận', style: TextStyle(fontSize: 12.5)),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),

              // Bộ chọn danh sách nhóm nhỏ
              SizedBox(
                height: 36,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: groups.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(width: AppSpacing.xs),
                  itemBuilder: (context, index) {
                    final item = groups[index];
                    final selected = item.id == group.id;
                    return ChoiceChip(
                      label: Text(item.name),
                      selected: selected,
                      showCheckmark: false,
                      selectedColor: palette.accentSoft,
                      backgroundColor: palette.surface,
                      side: BorderSide(
                        color: selected ? palette.accent : palette.border,
                      ),
                      shape: const RoundedRectangleBorder(
                        borderRadius: AppSpacing.pillRadius,
                      ),
                      labelStyle: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: selected
                            ? palette.accent
                            : palette.textSecondary,
                      ),
                      onSelected: (_) => widget.store.selectGroup(item.id),
                    );
                  },
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // Thẻ lịch họp & bài học tuần này
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.cardPadding),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Wrap(
                              spacing: AppSpacing.sm,
                              runSpacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: palette.accentSoft,
                                    borderRadius: AppSpacing.pillRadius,
                                  ),
                                  child: Text(
                                    group.schedule,
                                    style: Theme.of(context).textTheme.bodySmall
                                        ?.copyWith(
                                          color: palette.accent,
                                          fontWeight: FontWeight.w600,
                                        ),
                                  ),
                                ),
                                Text(
                                  '${group.memberCount} thành viên',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          PopupMenuButton<String>(
                            tooltip: 'Quản lý nhóm',
                            icon: Icon(
                              Icons.more_vert_rounded,
                              size: 20,
                              color: palette.textSecondary,
                            ),
                            onSelected: (action) {
                              if (action == 'edit') {
                                _openGroupFormSheet(existing: group);
                              } else if (action == 'delete') {
                                _confirmDeleteGroup(group);
                              }
                            },
                            itemBuilder: (_) => const [
                              PopupMenuItem(
                                value: 'edit',
                                child: Row(
                                  children: [
                                    Icon(Icons.edit_outlined, size: 18),
                                    SizedBox(width: 8),
                                    Text('Sửa nhóm'),
                                  ],
                                ),
                              ),
                              PopupMenuItem(
                                value: 'delete',
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.delete_outline_rounded,
                                      size: 18,
                                      color: Colors.red,
                                    ),
                                    SizedBox(width: 8),
                                    Text(
                                      'Xoá nhóm',
                                      style: TextStyle(color: Colors.red),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        group.name,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(
                            Icons.location_on_outlined,
                            size: 15,
                            color: palette.textSecondary,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              group.location,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: palette.background,
                          borderRadius: BorderRadius.circular(
                            AppSpacing.radiusSm,
                          ),
                          border: Border.all(color: palette.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'BÀI HỌC TUẦN NÀY',
                              style: Theme.of(context).textTheme.labelSmall
                                  ?.copyWith(color: palette.gold),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              group.currentLessonTitle,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              group.currentLessonSubtitle,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Wrap(
                              spacing: AppSpacing.md,
                              runSpacing: 4,
                              children: [
                                _MetaChip(
                                  icon: Icons.menu_book_rounded,
                                  label: '${group.readingMinutes} phút đọc',
                                ),
                                if (group.hasVideoLesson)
                                  ActionChip(
                                    avatar: Icon(
                                      Icons.play_circle_filled_rounded,
                                      size: 16,
                                      color: palette.accent,
                                    ),
                                    label: Text(
                                      'Xem video bài học',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            color: palette.accent,
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                    backgroundColor: palette.accentSoft,
                                    side: BorderSide.none,
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () {
                                      final lesson =
                                          VideoLessonsData.lessons.first;
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute<void>(
                                          builder: (_) =>
                                              VideoPlayerScreen(lesson: lesson),
                                        ),
                                      );
                                    },
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xl),

              Text(
                'Thảo luận theo bài học (${group.discussions.length})',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.sm),

              for (final message in group.discussions) ...[
                _DiscussionCard(
                  message: message,
                  expanded: _expandedDiscussionIds.contains(message.id),
                  onToggleExpand: () {
                    setState(() {
                      if (_expandedDiscussionIds.contains(message.id)) {
                        _expandedDiscussionIds.remove(message.id);
                      } else {
                        _expandedDiscussionIds.add(message.id);
                      }
                    });
                  },
                  onReplyTap: () => _openReplySheet(group, message),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: palette.textSecondary),
        const SizedBox(width: 4),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}

class _DiscussionCard extends StatelessWidget {
  const _DiscussionCard({
    required this.message,
    required this.expanded,
    required this.onToggleExpand,
    required this.onReplyTap,
  });

  final DiscussionMessage message;
  final bool expanded;
  final VoidCallback onToggleExpand;
  final VoidCallback onReplyTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.cardPadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  message.authorName,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                ),
                Text(
                  message.timeAgo,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
            if (message.bookExcerpt != null &&
                message.bookExcerpt!.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xs),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(12, 8, 10, 8),
                decoration: BoxDecoration(
                  color: palette.background,
                  borderRadius: const BorderRadius.horizontal(
                    right: Radius.circular(8),
                  ),
                  border: Border(
                    left: BorderSide(color: palette.gold, width: 3),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '“${message.bookExcerpt}”',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: palette.textPrimary,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                    if (message.bookSourceLabel != null) ...[
                      const SizedBox(height: 3),
                      Text(
                        '— ${message.bookSourceLabel}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: palette.gold,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.xs),
            Text(message.content, style: Theme.of(context).textTheme.bodyMedium),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                InkWell(
                  borderRadius: AppSpacing.pillRadius,
                  onTap: onToggleExpand,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 4,
                      horizontal: 2,
                    ),
                    child: Text(
                      message.replyCount == 0
                          ? 'Chưa có phản hồi'
                          : '${message.replyCount} phản hồi ${expanded ? "▲" : "▼"}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: palette.accent,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: onReplyTap,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  icon: Icon(
                    Icons.reply_rounded,
                    size: 16,
                    color: palette.accent,
                  ),
                  label: Text(
                    'Trả lời',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: palette.accent,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            if (expanded && message.replies.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xs),
              Container(
                padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
                decoration: BoxDecoration(
                  color: palette.background,
                  borderRadius: BorderRadius.circular(10),
                  border: Border(
                    left: BorderSide(color: palette.border, width: 2),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < message.replies.length; i++) ...[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            message.replies[i].authorName,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: palette.textPrimary,
                                ),
                          ),
                          Text(
                            message.replies[i].timeAgo,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        message.replies[i].content,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: palette.textPrimary,
                        ),
                      ),
                      if (i + 1 < message.replies.length)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 6),
                          child: Divider(height: 1),
                        ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
