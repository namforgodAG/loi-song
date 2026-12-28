import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../data/state/community_store.dart';
import '../groups/groups_screen.dart';
import '../offline/offline_library_service.dart';
import '../prayers/prayers_screen.dart';
import '../profile/profile_screen.dart';
import '../quiz/bible_quiz_screen.dart';
import '../reader/services/tts/tts_settings_store.dart';

/// Màn hình Cộng đồng gom gọn 4 mục:
/// - Nhóm nhỏ (tạo, sửa, xoá, thảo luận)
/// - Cầu thay
/// - Đố vui (Đố Kinh Thánh)
/// - Cá nhân (tài khoản, vai trò, giọng đọc VieNeu-TTS, giao diện & đồng bộ)
class CommunityScreen extends StatefulWidget {
  const CommunityScreen({
    super.key,
    required this.currentThemeMode,
    required this.onThemeModeChanged,
    required this.communityStore,
    required this.offlineService,
    required this.ttsSettingsStore,
    required this.subTabNotifier,
  });

  final ReadingThemeMode currentThemeMode;
  final ValueChanged<ReadingThemeMode> onThemeModeChanged;
  final CommunityStore communityStore;
  final OfflineLibraryService offlineService;
  final TtsSettingsStore ttsSettingsStore;
  final ValueNotifier<int> subTabNotifier;

  @override
  State<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends State<CommunityScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 4,
      vsync: this,
      initialIndex: widget.subTabNotifier.value.clamp(0, 3),
    );
    widget.subTabNotifier.addListener(_syncFromNotifier);
    _tabController.addListener(_syncToNotifier);
  }

  void _syncFromNotifier() {
    final target = widget.subTabNotifier.value.clamp(0, 3);
    if (_tabController.index != target) {
      _tabController.animateTo(target);
    }
  }

  void _syncToNotifier() {
    if (widget.subTabNotifier.value != _tabController.index) {
      widget.subTabNotifier.value = _tabController.index;
    }
  }

  @override
  void dispose() {
    widget.subTabNotifier.removeListener(_syncFromNotifier);
    _tabController.removeListener(_syncToNotifier);
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screenPadding,
              AppSpacing.md,
              AppSpacing.screenPadding,
              AppSpacing.xs,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Cộng đồng',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: AppSpacing.sm),
                Container(
                  decoration: BoxDecoration(
                    color: palette.surfaceElevated,
                    borderRadius: AppSpacing.pillRadius,
                    border: Border.all(color: palette.border),
                  ),
                  padding: const EdgeInsets.all(3),
                  child: TabBar(
                    controller: _tabController,
                    dividerColor: Colors.transparent,
                    indicatorSize: TabBarIndicatorSize.tab,
                    labelPadding: const EdgeInsets.symmetric(horizontal: 2),
                    indicator: BoxDecoration(
                      color: palette.surface,
                      borderRadius: AppSpacing.pillRadius,
                    ),
                    labelColor: palette.accent,
                    unselectedLabelColor: palette.textSecondary,
                    labelStyle: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                    unselectedLabelStyle: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                    tabs: const [
                      Tab(text: 'Nhóm nhỏ'),
                      Tab(text: 'Cầu thay'),
                      Tab(text: 'Đố vui'),
                      Tab(text: 'Cá nhân'),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                GroupsScreen(store: widget.communityStore),
                PrayersScreen(store: widget.communityStore),
                const BibleQuizScreen(),
                ProfileScreen(
                  currentThemeMode: widget.currentThemeMode,
                  onThemeModeChanged: widget.onThemeModeChanged,
                  store: widget.communityStore,
                  offlineService: widget.offlineService,
                  ttsSettingsStore: widget.ttsSettingsStore,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
