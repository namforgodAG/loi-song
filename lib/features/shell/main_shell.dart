import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../data/state/community_store.dart';
import '../../data/state/library_store.dart';
import '../community/community_screen.dart';
import '../library/library_screen.dart';
import '../offline/offline_library_service.dart';
import '../reader/services/tts/tts_settings_store.dart';

/// Khung điều hướng chính tối giản gồm 2 tab dưới cùng:
/// - Thư viện (đọc sách, nghe VieNeu-TTS Miền Nam, nhập/xoá sách, video bài học)
/// - Cộng đồng (gom Nhóm nhỏ, Cầu thay, Đố vui và Cá nhân)
class MainShell extends StatefulWidget {
  const MainShell({
    super.key,
    required this.currentThemeMode,
    required this.onThemeModeChanged,
    required this.communityStore,
    required this.libraryStore,
    required this.offlineService,
    required this.ttsSettingsStore,
  });

  final ReadingThemeMode currentThemeMode;
  final ValueChanged<ReadingThemeMode> onThemeModeChanged;
  final CommunityStore communityStore;
  final LibraryStore libraryStore;
  final OfflineLibraryService offlineService;
  final TtsSettingsStore ttsSettingsStore;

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
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: palette.border)),
        ),
        child: NavigationBar(
          selectedIndex: _selectedIndex,
          onDestinationSelected: (index) =>
              setState(() => _selectedIndex = index),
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
          ],
        ),
      ),
    );
  }
}
