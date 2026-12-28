import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../data/models/prayer_request.dart';
import '../../data/state/community_store.dart';

enum _PrayerFilter {
  all('Tất cả'),
  active('Cần cầu thay'),
  answered('Đã nhậm lời');

  const _PrayerFilter(this.label);
  final String label;
}

class PrayersScreen extends StatefulWidget {
  const PrayersScreen({super.key, required this.store});

  final CommunityStore store;

  @override
  State<PrayersScreen> createState() => _PrayersScreenState();
}

class _PrayersScreenState extends State<PrayersScreen> {
  _PrayerFilter _filter = _PrayerFilter.all;

  List<PrayerRequest> _filterRequests(List<PrayerRequest> all) {
    return switch (_filter) {
      _PrayerFilter.all => all,
      _PrayerFilter.active => all.where((r) => !r.isAnswered).toList(),
      _PrayerFilter.answered => all.where((r) => r.isAnswered).toList(),
    };
  }

  void _openNewPrayerSheet() {
    final palette = context.palette;
    final contentController = TextEditingController();
    var isAnonymous = false;
    var selectedGroupName = widget.store.selectedGroup.name;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: palette.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppSpacing.radiusLg),
        ),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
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
                'Gửi lời cầu nguyện',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.sm),
              DropdownButtonFormField<String>(
                initialValue: selectedGroupName,
                decoration: InputDecoration(
                  labelText: 'Chia sẻ với nhóm',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                  ),
                ),
                items: widget.store.groups
                    .map(
                      (g) => DropdownMenuItem(
                        value: g.name,
                        child: Text(g.name),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value != null) {
                    setModalState(() => selectedGroupName = value);
                  }
                },
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: contentController,
                maxLines: 3,
                decoration: InputDecoration(
                  hintText: 'Viết lời cầu nguyện để mọi người cùng hiệp nguyện...',
                  filled: true,
                  fillColor: palette.background,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Đăng ẩn danh'),
                subtitle: const Text('Tên của bạn sẽ hiển thị là “Ẩn danh”.'),
                value: isAnonymous,
                onChanged: (val) => setModalState(() => isAnonymous = val),
              ),
              const SizedBox(height: AppSpacing.sm),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: palette.accent,
                    foregroundColor: palette.accentOnColor,
                  ),
                  onPressed: () {
                    final text = contentController.text.trim();
                    if (text.isEmpty) return;
                    widget.store.addPrayer(
                      content: text,
                      groupName: selectedGroupName,
                      isAnonymous: isAnonymous,
                    );
                    Navigator.pop(context);
                  },
                  child: const Text('Đăng lời cầu thay'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final items = _filterRequests(widget.store.prayers);

        return SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screenPadding,
              AppSpacing.md,
              AppSpacing.screenPadding,
              AppSpacing.xxl,
            ),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Cùng nhau hiệp nguyện',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Cầu thay',
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                      ],
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: _openNewPrayerSheet,
                    style: FilledButton.styleFrom(
                      backgroundColor: palette.accent,
                      foregroundColor: palette.accentOnColor,
                      shape: const RoundedRectangleBorder(
                        borderRadius: AppSpacing.pillRadius,
                      ),
                    ),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Gửi lời'),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),

              // Bộ lọc
              Wrap(
                spacing: AppSpacing.xs,
                children: _PrayerFilter.values.map((filter) {
                  final selected = _filter == filter;
                  return ChoiceChip(
                    label: Text(filter.label),
                    selected: selected,
                    onSelected: (_) => setState(() => _filter = filter),
                    showCheckmark: false,
                    backgroundColor: palette.surface,
                    selectedColor: palette.accentSoft,
                    side: BorderSide(
                      color: selected ? palette.accent : palette.border,
                    ),
                    shape: const RoundedRectangleBorder(
                      borderRadius: AppSpacing.pillRadius,
                    ),
                    labelStyle: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: selected ? palette.accent : palette.textSecondary,
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: AppSpacing.md),

              for (final item in items) ...[
                _PrayerCard(
                  request: item,
                  onTogglePrayed: () => widget.store.togglePrayed(item.id),
                  onToggleAnswered: () => widget.store.toggleAnswered(item.id),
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

class _PrayerCard extends StatelessWidget {
  const _PrayerCard({
    required this.request,
    required this.onTogglePrayed,
    required this.onToggleAnswered,
  });

  final PrayerRequest request;
  final VoidCallback onTogglePrayed;
  final VoidCallback onToggleAnswered;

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
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        request.displayName,
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        '${request.groupName} · ${request.timeAgo}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                if (request.isAnswered)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: palette.accentSoft,
                      borderRadius: AppSpacing.pillRadius,
                    ),
                    child: Text(
                      'Đã nhậm lời',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: palette.gold,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              request.content,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton.icon(
                  onPressed: onTogglePrayed,
                  style: OutlinedButton.styleFrom(
                    backgroundColor: request.hasUserPrayed
                        ? palette.accent
                        : palette.background,
                    foregroundColor: request.hasUserPrayed
                        ? palette.accentOnColor
                        : palette.textPrimary,
                    side: BorderSide(
                      color: request.hasUserPrayed
                          ? palette.accent
                          : palette.border,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                  ),
                  icon: Icon(
                    request.hasUserPrayed
                        ? Icons.check_rounded
                        : Icons.volunteer_activism_outlined,
                    size: 16,
                  ),
                  label: Text(
                    request.hasUserPrayed
                        ? 'Đã cầu nguyện'
                        : 'Tôi đã cầu nguyện',
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
                TextButton(
                  onPressed: onToggleAnswered,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                  ),
                  child: Text(
                    request.isAnswered ? 'Mở lại' : 'Đã nhậm lời',
                    style: TextStyle(
                      fontSize: 12,
                      color: palette.gold,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  '${request.prayedCount} người',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
