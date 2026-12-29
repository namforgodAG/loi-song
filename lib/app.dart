import 'package:flutter/material.dart';

import 'core/theme/app_colors.dart';
import 'core/theme/app_theme.dart';
import 'data/state/community_store.dart';
import 'data/state/library_store.dart';
import 'features/offline/offline_library_service.dart';
import 'features/reader/services/tts/global_audio_store.dart';
import 'features/reader/services/tts/tts_settings_store.dart';
import 'features/shell/main_shell.dart';

/// Ứng dụng gốc Lời Sống, quản lý chủ đề, thư viện, cộng đồng, TTS toàn cục và offline.
class LoiSongApp extends StatefulWidget {
  const LoiSongApp({
    super.key,
    this.communityStore,
    this.libraryStore,
    this.offlineService,
    this.ttsSettingsStore,
    this.globalAudioStore,
  });

  final CommunityStore? communityStore;
  final LibraryStore? libraryStore;
  final OfflineLibraryService? offlineService;
  final TtsSettingsStore? ttsSettingsStore;
  final GlobalAudioStore? globalAudioStore;

  @override
  State<LoiSongApp> createState() => _LoiSongAppState();
}

class _LoiSongAppState extends State<LoiSongApp> {
  ReadingThemeMode _themeMode = ReadingThemeMode.light;
  late final CommunityStore _communityStore;
  late final LibraryStore _libraryStore;
  late final OfflineLibraryService _offlineService;
  late final TtsSettingsStore _ttsSettingsStore;
  late final GlobalAudioStore _globalAudioStore;
  late final bool _ownsStore;
  late final bool _ownsLibrary;
  late final bool _ownsOffline;
  late final bool _ownsTts;
  late final bool _ownsAudio;

  @override
  void initState() {
    super.initState();
    _ownsStore = widget.communityStore == null;
    _ownsLibrary = widget.libraryStore == null;
    _ownsOffline = widget.offlineService == null;
    _ownsTts = widget.ttsSettingsStore == null;
    _ownsAudio = widget.globalAudioStore == null;
    _communityStore = widget.communityStore ?? CommunityStore();
    _libraryStore = widget.libraryStore ?? LibraryStore();
    _offlineService = widget.offlineService ?? OfflineLibraryService();
    _ttsSettingsStore = widget.ttsSettingsStore ?? TtsSettingsStore();
    _globalAudioStore =
        widget.globalAudioStore ??
        GlobalAudioStore(ttsSettingsStore: _ttsSettingsStore);
    _offlineService.initialize();
    _ttsSettingsStore.initialize();
    _libraryStore.initialize();
  }

  @override
  void dispose() {
    if (_ownsAudio) {
      _globalAudioStore.dispose();
    }
    if (_ownsStore) {
      _communityStore.dispose();
    }
    if (_ownsLibrary) {
      _libraryStore.dispose();
    }
    if (_ownsOffline) {
      _offlineService.dispose();
    }
    if (_ownsTts) {
      _ttsSettingsStore.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Thiên Thư',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.fromMode(_themeMode),
      home: MainShell(
        currentThemeMode: _themeMode,
        onThemeModeChanged: (mode) => setState(() => _themeMode = mode),
        communityStore: _communityStore,
        libraryStore: _libraryStore,
        offlineService: _offlineService,
        ttsSettingsStore: _ttsSettingsStore,
        globalAudioStore: _globalAudioStore,
      ),
    );
  }
}
