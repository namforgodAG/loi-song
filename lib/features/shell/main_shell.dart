import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../data/state/community_store.dart';
import '../../data/state/library_store.dart';
import '../community/community_screen.dart';
import '../library/library_screen.dart';
import '../offline/offline_library_service.dart';
import '../reader/reader_screen.dart';
import '../reader/services/tts/global_audio_store.dart';
import '../reader/services/tts/tts_settings_store.dart';
import '../reader/widgets/global_mini_player.dart';
import '../reader/widgets/voice_picker_sheet.dart';

/// Khung điều hướng chính tối giản gồm 3 mục dưới cùng:
/// - Thư viện (đọc sách EPUB chuẩn Apple Books, nhập/xoá sách, video bài học)
/// - Cộng đồng (gom Nhóm nhỏ, Cầu thay, Đố vui và Cá nhân)
/// - Giọng đọc (mở nhanh bảng chọn giọng Miền Nam)
/// Kèm thanh Mini-Player kiểu Lazibook chạy nền xuyên suốt khi đang nghe sách.
class MainShell extends StatefulWidget {
  const MainShell({
    super.key,
    required this.currentThemeMode,
    required this.onThemeModeChanged,
    required this.communityStore,
    required this.libraryStore,
    required this.offlineService,
    required this.ttsSettingsStore,
    this.globalAudioStore,
  });

  final ReadingThemeMode currentThemeMode;
  final ValueChanged<ReadingThemeMode> onThemeModeChanged;
  final CommunityStore communityStore;
  final LibraryStore libraryStore;
  final OfflineLibraryService offlineService;
  final TtsSettingsStore ttsSettingsStore;
  final GlobalAudioStore? globalAudioStore;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _selectedIndex = 0;
  final ValueNotifier<int> _communitySubTab = ValueNotifier<int>(0);

  @override
  void dispose() {
    _communitySubTab.dispose();
    super.dispose();
  }

  void _openGroupsTab() {
    _communitySubTab.value = 0;
    setState(() => _selectedIndex = 1);
  }

  void _reopenActiveAudioBook() {
    final store = widget.globalAudioStore;
    final book = store?.activeBook;
    if (store == null || book == null) return;
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ReaderScreen(
          book: book,
          initialChapterIndex: store.activeChapterIndex,
          currentThemeMode: widget.currentThemeMode,
          onThemeModeChanged: widget.onThemeModeChanged,
          communityStore: widget.communityStore,
          libraryStore: widget.libraryStore,
          voiceName: widget.ttsSettingsStore.voiceId,
          ttsSettingsStore: widget.ttsSettingsStore,
          globalAudioStore: store,
          onQuoteSentToGroup: _openGroupsTab,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    final screens = [
      LibraryScreen(
        currentThemeMode: widget.currentThemeMode,
        onThemeModeChanged: widget.onThemeModeChanged,
        communityStore: widget.communityStore,
        libraryStore: widget.libraryStore,
        offlineService: widget.offlineService,
        ttsSettingsStore: widget.ttsSettingsStore,
        globalAudioStore: widget.globalAudioStore,
        onQuoteSentToGroup: _openGroupsTab,
      ),
      CommunityScreen(
        currentThemeMode: widget.currentThemeMode,
        onThemeModeChanged: widget.onThemeModeChanged,
        communityStore: widget.communityStore,
        offlineService: widget.offlineService,
        ttsSettingsStore: widget.ttsSettingsStore,
        subTabNotifier: _communitySubTab,
      ),
    ];

    return Scaffold(
      body: IndexedStack(index: _selectedIndex, children: screens),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.globalAudioStore != null)
            GlobalMiniPlayer(
              store: widget.globalAudioStore!,
              onOpenReader: _reopenActiveAudioBook,
            ),
          Container(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: palette.border)),
            ),
            child: NavigationBar(
              selectedIndex: _selectedIndex,
              onDestinationSelected: (index) {
                if (index == 2) {
                  showVoicePickerSheet(context, store: widget.ttsSettingsStore);
                  return;
                }
                setState(() => _selectedIndex = index);
              },
              backgroundColor: palette.navBackground,
              indicatorColor: palette.accentSoft,
              labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.menu_book_outlined),
                  selectedIcon: Icon(Icons.menu_book_rounded),
                  label: 'Thư viện',
                ),
                NavigationDestination(
                  icon: Icon(Icons.groups_outlined),
                  selectedIcon: Icon(Icons.groups_rounded),
                  label: 'Cộng đồng',
                ),
                NavigationDestination(
                  icon: Icon(Icons.record_voice_over_outlined),
                  selectedIcon: Icon(Icons.record_voice_over_rounded),
                  label: 'Giọng đọc',
                  tooltip: 'Chọn giọng đọc Miền Nam',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
