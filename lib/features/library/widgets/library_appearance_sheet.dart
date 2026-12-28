import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../models/library_display_settings.dart';

/// Bảng tinh chỉnh giao diện trực tiếp ngay trong Thư viện:
/// - Chủ đề màu (Sáng / Sepia / Tối)
/// - Kiểu hiển thị (Lưới 2 cột / Lưới 3 cột / Danh sách)
/// - Cỡ bìa sách (Gọn / Vừa / Lớn)
/// - Sắp xếp & bật/tắt thành phần hiển thị
class LibraryAppearanceSheet extends StatelessWidget {
  const LibraryAppearanceSheet({
    super.key,
    required this.displayStore,
    required this.currentThemeMode,
    required this.onThemeModeChanged,
  });

  final LibraryDisplayStore displayStore;
  final ReadingThemeMode currentThemeMode;
  final ValueChanged<ReadingThemeMode> onThemeModeChanged;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return ListenableBuilder(
      listenable: displayStore,
      builder: (context, _) {
        final s = displayStore.settings;

        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xl,
              AppSpacing.md,
              AppSpacing.xl,
              AppSpacing.xl,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: AppSpacing.md),
                    decoration: BoxDecoration(
                      color: palette.border,
                      borderRadius: AppSpacing.pillRadius,
                    ),
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Tinh chỉnh giao diện Thư viện',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    TextButton(
                      onPressed: displayStore.reset,
                      child: const Text('Đặt lại'),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),

                Text(
                  'Màu nền ứng dụng',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: AppSpacing.xs),
                Row(
                  children: ReadingThemeMode.values.map((mode) {
                    final active = mode == currentThemeMode;
                    return Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(
                          right: mode == ReadingThemeMode.dark ? 0 : 8,
                        ),
                        child: OutlinedButton(
                          onPressed: () => onThemeModeChanged(mode),
                          style: OutlinedButton.styleFrom(
                            backgroundColor: active
                                ? palette.accent
                                : palette.background,
                            foregroundColor: active
                                ? palette.accentOnColor
                                : palette.textPrimary,
                            side: BorderSide(
                              color: active ? palette.accent : palette.border,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                AppSpacing.radiusSm,
                              ),
                            ),
                          ),
                          child: Text(mode.label),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: AppSpacing.md),

                Text(
                  'Bố cục kệ sách',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: LibraryViewMode.values.map((mode) {
                    final active = s.viewMode == mode;
                    return ChoiceChip(
                      label: Text(mode.label),
                      selected: active,
                      showCheckmark: false,
                      selectedColor: palette.accentSoft,
                      side: BorderSide(
                        color: active ? palette.accent : palette.border,
                      ),
                      labelStyle: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: active ? palette.accent : palette.textSecondary,
                      ),
                      onSelected: (_) =>
                          displayStore.update(s.copyWith(viewMode: mode)),
                    );
                  }).toList(),
                ),
                const SizedBox(height: AppSpacing.md),

                if (s.viewMode != LibraryViewMode.list) ...[
                  Text(
                    'Kích thước bìa sách',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: LibraryCoverScale.values.map((scale) {
                      final active = s.coverScale == scale;
                      return ChoiceChip(
                        label: Text(scale.label),
                        selected: active,
                        showCheckmark: false,
                        selectedColor: palette.accentSoft,
                        side: BorderSide(
                          color: active ? palette.accent : palette.border,
                        ),
                        labelStyle: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: active
                              ? palette.accent
                              : palette.textSecondary,
                        ),
                        onSelected: (_) =>
                            displayStore.update(s.copyWith(coverScale: scale)),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],

                Text(
                  'Sắp xếp sách theo',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: LibrarySortMode.values.map((sort) {
                    final active = s.sortBy == sort;
                    return ChoiceChip(
                      label: Text(sort.label),
                      selected: active,
                      showCheckmark: false,
                      selectedColor: palette.accentSoft,
                      side: BorderSide(
                        color: active ? palette.accent : palette.border,
                      ),
                      labelStyle: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: active ? palette.accent : palette.textSecondary,
                      ),
                      onSelected: (_) =>
                          displayStore.update(s.copyWith(sortBy: sort)),
                    );
                  }).toList(),
                ),
                const SizedBox(height: AppSpacing.md),
                const Divider(height: 1),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Hiện thẻ “Đang đọc tiếp”'),
                  value: s.showCurrentlyReading,
                  onChanged: (v) => displayStore.update(
                    s.copyWith(showCurrentlyReading: v),
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Hiện nhãn định dạng (EPUB/PDF/DOCX…)'),
                  value: s.showFormatBadge,
                  onChanged: (v) => displayStore.update(
                    s.copyWith(showFormatBadge: v),
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Hiện thanh tiến độ đọc trên sách'),
                  value: s.showProgressBar,
                  onChanged: (v) => displayStore.update(
                    s.copyWith(showProgressBar: v),
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Hiện mục “Video bài học”'),
                  value: s.showVideoSection,
                  onChanged: (v) => displayStore.update(
                    s.copyWith(showVideoSection: v),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
