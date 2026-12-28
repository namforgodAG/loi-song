import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../data/mock/mock_data.dart';
import '../../data/models/user_profile.dart';
import '../../data/state/community_store.dart';
import '../auth/auth_sheet.dart';
import '../offline/offline_library_service.dart';
import '../reader/services/tts/neu_tts_engine.dart';
import '../reader/services/tts/tts_engine.dart';
import '../reader/services/tts/tts_settings_store.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({
    super.key,
    required this.currentThemeMode,
    required this.onThemeModeChanged,
    required this.store,
    required this.offlineService,
    required this.ttsSettingsStore,
  });

  final ReadingThemeMode currentThemeMode;
  final ValueChanged<ReadingThemeMode> onThemeModeChanged;
  final CommunityStore store;
  final OfflineLibraryService offlineService;
  final TtsSettingsStore ttsSettingsStore;

  void _openAuthSheet(BuildContext context) {
    final palette = context.palette;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: palette.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppSpacing.radiusLg),
        ),
      ),
      builder: (_) => AuthSheet(store: store),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final user = store.currentUser;

        return SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screenPadding,
              AppSpacing.md,
              AppSpacing.screenPadding,
              AppSpacing.xxl,
            ),
            children: [
              // Thông tin tài khoản / Đăng nhập
              if (user == null)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.cardPadding),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Chưa đăng nhập',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Đăng nhập để tham gia nhóm nhỏ, thảo luận và gửi lời cầu thay.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: palette.accent,
                              foregroundColor: palette.accentOnColor,
                            ),
                            onPressed: () => _openAuthSheet(context),
                            icon: const Icon(Icons.login_rounded, size: 18),
                            label: const Text('Đăng nhập (Google / Apple / Email)'),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                Row(
                  children: [
                    CircleAvatar(
                      radius: 28,
                      backgroundColor: palette.accentSoft,
                      child: Text(
                        user.initials,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              color: palette.accent,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user.displayName,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${user.email} · ${user.provider.label}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: palette.accentSoft,
                              borderRadius: AppSpacing.pillRadius,
                            ),
                            child: Text(
                              user.role.label,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    color: palette.accent,
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Đăng xuất',
                      onPressed: store.signOut,
                      icon: Icon(
                        Icons.logout_rounded,
                        color: palette.textSecondary,
                        size: 20,
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: AppSpacing.lg),

              // Thống kê nhanh
              const Row(
                children: [
                  Expanded(
                    child: _StatCard(value: '4', label: 'Sách đã mở'),
                  ),
                  SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _StatCard(value: '18', label: 'Ghi chú'),
                  ),
                  SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _StatCard(value: '12', label: 'Ngày liên tiếp'),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),

              // Quản lý vai trò thử nghiệm (chỉ để xem trước quyền trong bản MVP)
              if (user != null) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.cardPadding),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Vai trò trong hội thánh (xem thử quyền)',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          user.role.description,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: UserRole.values.map((role) {
                            final selected = role == user.role;
                            return ChoiceChip(
                              label: Text(role.label),
                              selected: selected,
                              showCheckmark: false,
                              selectedColor: palette.accentSoft,
                              side: BorderSide(
                                color: selected
                                    ? palette.accent
                                    : palette.border,
                              ),
                              labelStyle: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                                color: selected
                                    ? palette.accent
                                    : palette.textSecondary,
                              ),
                              onSelected: (_) => store.switchRoleForDemo(role),
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
              ],

              // Cài đặt giao diện đọc (Sáng / Sepia / Tối)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.cardPadding),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Giao diện đọc sách',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        currentThemeMode.description,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Row(
                        children: ReadingThemeMode.values.map((mode) {
                          final selected = mode == currentThemeMode;
                          return Expanded(
                            child: Padding(
                              padding: EdgeInsets.only(
                                right: mode == ReadingThemeMode.dark ? 0 : 8,
                              ),
                              child: OutlinedButton(
                                onPressed: () => onThemeModeChanged(mode),
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: selected
                                      ? palette.accent
                                      : palette.background,
                                  foregroundColor: selected
                                      ? palette.accentOnColor
                                      : palette.textPrimary,
                                  side: BorderSide(
                                    color: selected
                                        ? palette.accent
                                        : palette.border,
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
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              // Thẻ tải sách offline & đồng bộ tự động
              ListenableBuilder(
                listenable: offlineService,
                builder: (context, _) {
                  final downloadedCount = offlineService.downloadedBookIds.length;
                  final pending = offlineService.pendingCount;
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.cardPadding),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                offlineService.isOnline
                                    ? Icons.cloud_done_outlined
                                    : Icons.cloud_off_outlined,
                                color: offlineService.isOnline
                                    ? palette.accent
                                    : palette.gold,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Đọc offline & Đồng bộ tự động',
                                  style: Theme.of(context).textTheme.titleMedium,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Đã lưu $downloadedCount sách trên máy · '
                            '${pending == 0 ? "Tất cả đã đồng bộ" : "$pending mục đang chờ mạng"}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              offlineService.isOnline
                                  ? 'Đang kết nối mạng'
                                  : 'Chế độ ngoại tuyến (thử nghiệm)',
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                            subtitle: Text(
                              'Tắt để xếp hàng ghi chú/vị trí đọc, bật lại sẽ tự động đồng bộ.',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            value: offlineService.isOnline,
                            onChanged: offlineService.setOnline,
                          ),
                          if (pending > 0 || offlineService.isSyncing)
                            Align(
                              alignment: Alignment.centerRight,
                              child: OutlinedButton.icon(
                                onPressed: offlineService.isOnline &&
                                        !offlineService.isSyncing
                                    ? offlineService.syncNow
                                    : null,
                                icon: const Icon(Icons.sync_rounded, size: 17),
                                label: Text(
                                  offlineService.isSyncing
                                      ? 'Đang đồng bộ...'
                                      : 'Đồng bộ ngay',
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: AppSpacing.lg),

              // Thẻ cấu hình giọng đọc AI VieNeu-TTS (Miền Nam)
              ListenableBuilder(
                listenable: ttsSettingsStore,
                builder: (context, _) {
                  final provider = ttsSettingsStore.provider;
                  final isBundled = provider == TtsProviderType.bundledOffline;
                  final isServer = provider == TtsProviderType.neuTts;
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.cardPadding),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.record_voice_over_outlined,
                                color: palette.accent,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Giọng đọc VieNeu-TTS (Miền Nam)',
                                  style: Theme.of(context).textTheme.titleMedium,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            provider.description,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              ChoiceChip(
                                label: const Text('Nhúng sẵn (Không server)'),
                                selected: isBundled,
                                showCheckmark: false,
                                selectedColor: palette.accentSoft,
                                side: BorderSide(
                                  color: isBundled
                                      ? palette.accent
                                      : palette.border,
                                ),
                                onSelected: (_) => ttsSettingsStore.update(
                                  provider: TtsProviderType.bundledOffline,
                                ),
                              ),
                              ChoiceChip(
                                label: const Text('Qua máy chủ'),
                                selected: isServer,
                                showCheckmark: false,
                                selectedColor: palette.accentSoft,
                                side: BorderSide(
                                  color: isServer
                                      ? palette.accent
                                      : palette.border,
                                ),
                                onSelected: (_) => ttsSettingsStore.update(
                                  provider: TtsProviderType.neuTts,
                                ),
                              ),
                              ChoiceChip(
                                label: const Text('Giọng thiết bị'),
                                selected: !isBundled && !isServer,
                                showCheckmark: false,
                                selectedColor: palette.accentSoft,
                                side: BorderSide(
                                  color: (!isBundled && !isServer)
                                      ? palette.accent
                                      : palette.border,
                                ),
                                onSelected: (_) => ttsSettingsStore.update(
                                  provider: TtsProviderType.device,
                                ),
                              ),
                            ],
                          ),
                          if (isBundled || isServer) ...[
                            const SizedBox(height: AppSpacing.sm),
                            DropdownButtonFormField<String>(
                              initialValue: VieNeuSouthernVoices.all.any(
                                (v) => v.id == ttsSettingsStore.voiceId,
                              )
                                  ? ttsSettingsStore.voiceId
                                  : VieNeuSouthernVoices.defaultVoiceId,
                              isExpanded: true,
                              decoration: InputDecoration(
                                labelText: 'Chọn giọng Miền Nam (VieNeu-TTS)',
                                isDense: true,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(
                                    AppSpacing.radiusSm,
                                  ),
                                ),
                              ),
                              items: VieNeuSouthernVoices.all
                                  .map(
                                    (v) => DropdownMenuItem(
                                      value: v.id,
                                      child: Text(
                                        v.displayLabel,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (value) {
                                if (value != null) {
                                  ttsSettingsStore.update(voiceId: value);
                                }
                              },
                            ),
                          ],
                          if (isBundled) ...[
                            const SizedBox(height: AppSpacing.xs),
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: palette.accentSoft,
                                borderRadius: BorderRadius.circular(
                                  AppSpacing.radiusSm,
                                ),
                              ),
                              child: Text(
                                'Đang chọn: ${ttsSettingsStore.voiceId} (100% offline, không lệ thuộc giọng mặc định của máy). '
                                'Dùng tệp manifest tại assets/audio/<mã_sách>/${VieNeuSouthernVoices.slugForVoice(ttsSettingsStore.voiceId)}/manifest.json. '
                                'Chạy scripts/tao_giong_thuc_doan.sh để đóng gói âm thanh thật từ VieNeu-TTS vào APK.',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                          ],
                          if (isServer) ...[
                            const SizedBox(height: AppSpacing.xs),
                            TextFormField(
                              initialValue: ttsSettingsStore.serverUrl,
                              keyboardType: TextInputType.url,
                              decoration: InputDecoration(
                                labelText: 'Địa chỉ máy chủ VieNeu-TTS',
                                hintText: 'https://tts.hoithanh.vn',
                                isDense: true,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(
                                    AppSpacing.radiusSm,
                                  ),
                                ),
                              ),
                              onFieldSubmitted: (value) =>
                                  ttsSettingsStore.update(serverUrl: value),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: AppSpacing.lg),

              // Danh sách cài đặt & lộ trình tính năng
              Card(
                child: Column(
                  children: [
                    _SettingsTile(
                      icon: Icons.bookmark_border_rounded,
                      title: 'Ghi chú & đoạn đã tô sáng',
                      trailing: '${MockData.notes.length} mục mẫu',
                    ),
                    const Divider(height: 1),
                    const _SettingsTile(
                      icon: Icons.record_voice_over_outlined,
                      title: 'Giọng đọc tiếng Việt (TTS)',
                      trailing: 'Đã sẵn sàng',
                    ),
                    const Divider(height: 1),
                    const _SettingsTile(
                      icon: Icons.play_circle_outline_rounded,
                      title: 'Video bài học (YouTube/Vimeo/HLS)',
                      trailing: 'Đã sẵn sàng',
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        child: Column(
          children: [
            Text(value, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 2),
            Text(
              label,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  const _SettingsTile({
    required this.icon,
    required this.title,
    required this.trailing,
  });

  final IconData icon;
  final String title;
  final String trailing;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return ListTile(
      leading: Icon(icon, color: palette.accent, size: 22),
      title: Text(title, style: Theme.of(context).textTheme.bodyMedium),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(trailing, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(width: 4),
          Icon(
            Icons.chevron_right_rounded,
            color: palette.textSecondary,
            size: 18,
          ),
        ],
      ),
      onTap: () {},
    );
  }
}
