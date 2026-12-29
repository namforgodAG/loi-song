import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../models/reader_settings.dart';

/// Bảng tùy chỉnh "Aa" lấy cảm hứng từ Apple Books.
class ReaderSettingsSheet extends StatelessWidget {
  const ReaderSettingsSheet({
    super.key,
    required this.settings,
    required this.currentThemeMode,
    required this.onSettingsChanged,
    required this.onThemeModeChanged,
  });

  final ReaderSettings settings;
  final ReadingThemeMode currentThemeMode;
  final ValueChanged<ReaderSettings> onSettingsChanged;
  final ValueChanged<ReadingThemeMode> onThemeModeChanged;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.xl,
          AppSpacing.md,
          AppSpacing.xl,
          AppSpacing.xl,
        ),
        child: SingleChildScrollView(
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
              Text(
                'Tùy chỉnh giao diện đọc',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.md),

              // 3 chế độ nền: Sáng / Sepia / Tối
              Row(
                children: ReadingThemeMode.values.map((mode) {
                  final modePalette = AppPalette.fromMode(mode);
                  final selected = mode == currentThemeMode;
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(
                        right: mode == ReadingThemeMode.dark ? 0 : 8,
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(
                          AppSpacing.radiusSm,
                        ),
                        onTap: () => onThemeModeChanged(mode),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            color: modePalette.background,
                            borderRadius: BorderRadius.circular(
                              AppSpacing.radiusSm,
                            ),
                            border: Border.all(
                              color: selected
                                  ? palette.accent
                                  : modePalette.border,
                              width: selected ? 2 : 1,
                            ),
                          ),
                          child: Column(
                            children: [
                              Text(
                                'Aa',
                                style: TextStyle(
                                  color: modePalette.textPrimary,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 16,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                mode.label,
                                style: TextStyle(
                                  color: modePalette.textSecondary,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: AppSpacing.lg),

              // Độ sáng trong app
              Row(
                children: [
                  Icon(
                    Icons.brightness_low_rounded,
                    size: 18,
                    color: palette.textSecondary,
                  ),
                  Expanded(
                    child: Slider(
                      value: settings.brightness,
                      min: 0.35,
                      max: 1.0,
                      onChanged: (value) => onSettingsChanged(
                        settings.copyWith(brightness: value),
                      ),
                    ),
                  ),
                  Icon(
                    Icons.brightness_high_rounded,
                    size: 18,
                    color: palette.textSecondary,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),

              // Cỡ chữ A- / Slider / A+ (12..34)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'Cỡ chữ (hoặc chụm/tách 2 ngón)',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const Spacer(),
                      Text(
                        '${settings.fontSize.round()} px',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: palette.accent,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      _StepButton(
                        label: 'A-',
                        onTap: settings.fontSize <= 12
                            ? null
                            : () => onSettingsChanged(
                                settings.copyWith(
                                  fontSize: (settings.fontSize - 1).clamp(
                                    12.0,
                                    34.0,
                                  ),
                                ),
                              ),
                      ),
                      Expanded(
                        child: Slider(
                          value: settings.fontSize.clamp(12.0, 34.0),
                          min: 12,
                          max: 34,
                          divisions: 22,
                          onChanged: (value) => onSettingsChanged(
                            settings.copyWith(fontSize: value),
                          ),
                        ),
                      ),
                      _StepButton(
                        label: 'A+',
                        onTap: settings.fontSize >= 34
                            ? null
                            : () => onSettingsChanged(
                                settings.copyWith(
                                  fontSize: (settings.fontSize + 1).clamp(
                                    12.0,
                                    34.0,
                                  ),
                                ),
                              ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),

              // Phông chữ: Có chân (Serif) / Không chân (Sans-serif)
              Row(
                children: [
                  Text(
                    'Phông chữ',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const Spacer(),
                  SegmentedButton<ReaderFontFamily>(
                    segments: ReaderFontFamily.values
                        .map(
                          (f) => ButtonSegment(value: f, label: Text(f.label)),
                        )
                        .toList(),
                    selected: {settings.fontFamily},
                    showSelectedIcon: false,
                    onSelectionChanged: (selection) => onSettingsChanged(
                      settings.copyWith(fontFamily: selection.first),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),

              // Giãn dòng
              Row(
                children: [
                  Text(
                    'Giãn dòng',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const Spacer(),
                  SegmentedButton<double>(
                    segments: const [
                      ButtonSegment(value: 1.45, label: Text('Gọn')),
                      ButtonSegment(value: 1.75, label: Text('Vừa')),
                      ButtonSegment(value: 2.05, label: Text('Thoáng')),
                    ],
                    selected: {settings.lineHeight},
                    showSelectedIcon: false,
                    onSelectionChanged: (selection) => onSettingsChanged(
                      settings.copyWith(lineHeight: selection.first),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),

              // Căn lề văn bản (Trái / Căn đều / Giữa)
              Row(
                children: [
                  Text(
                    'Căn lề',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const Spacer(),
                  SegmentedButton<ReaderTextAlign>(
                    segments: ReaderTextAlign.values
                        .map(
                          (a) => ButtonSegment(
                            value: a,
                            label: Text(
                              a.label,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        )
                        .toList(),
                    selected: {settings.textAlign},
                    showSelectedIcon: false,
                    onSelectionChanged: (selection) => onSettingsChanged(
                      settings.copyWith(textAlign: selection.first),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),

              // Căn lề trang (Margin / Padding so với màn hình, mặc định 0.5)
              Row(
                children: [
                  Text(
                    'Căn lề trang (${settings.pageMargin.toStringAsFixed(1)})',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const Spacer(),
                  if ((settings.pageMargin - 0.5).abs() > 0.04)
                    TextButton(
                      onPressed: () => onSettingsChanged(
                        settings.copyWith(pageMargin: 0.5),
                      ),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 30),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      child: const Text(
                        'Mặc định 0.5',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                ],
              ),
              Row(
                children: [
                  Icon(
                    Icons.fit_screen_outlined,
                    size: 18,
                    color: palette.textSecondary,
                  ),
                  Expanded(
                    child: Slider(
                      value: settings.pageMargin.clamp(0.1, 1.0),
                      min: 0.1,
                      max: 1.0,
                      divisions: 9,
                      label: settings.pageMargin.toStringAsFixed(1),
                      onChanged: (value) => onSettingsChanged(
                        settings.copyWith(
                          pageMargin: double.parse(value.toStringAsFixed(1)),
                        ),
                      ),
                    ),
                  ),
                  Icon(
                    Icons.padding_rounded,
                    size: 18,
                    color: palette.textSecondary,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),

              // Kiểu đọc: Cuộn dọc / Lật trang
              Row(
                children: [
                  Text(
                    'Kiểu đọc',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const Spacer(),
                  SegmentedButton<ReaderLayoutMode>(
                    segments: const [
                      ButtonSegment(
                        value: ReaderLayoutMode.scroll,
                        icon: Icon(Icons.swap_vert_rounded, size: 16),
                        label: Text('Cuộn dọc'),
                      ),
                      ButtonSegment(
                        value: ReaderLayoutMode.paged,
                        icon: Icon(Icons.auto_stories_rounded, size: 16),
                        label: Text('Lật trang'),
                      ),
                    ],
                    selected: {settings.layoutMode},
                    showSelectedIcon: false,
                    onSelectionChanged: (selection) => onSettingsChanged(
                      settings.copyWith(layoutMode: selection.first),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(52, 38),
        padding: EdgeInsets.zero,
        side: BorderSide(color: palette.border),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        ),
      ),
      child: Text(label),
    );
  }
}
