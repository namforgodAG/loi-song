import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../services/tts/bible_reference_tts_normalizer.dart';
import '../services/tts/device_tts_engine.dart';
import '../services/tts/neu_tts_engine.dart';
import '../services/tts/tts_engine.dart';
import '../services/tts/tts_settings_store.dart';

/// Mở bảng chọn giọng đọc (dùng chung ở thanh dưới cùng của app & trình đọc sách).
Future<void> showVoicePickerSheet(
  BuildContext context, {
  required TtsSettingsStore store,
}) {
  final palette = context.palette;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: palette.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppSpacing.radiusLg)),
    ),
    builder: (_) => VoicePickerSheet(store: store),
  );
}

/// Bảng chọn giọng đọc Miền Nam + nghe thử phát âm (Christ → Crít, Ma-thi-ơ 5:16-18...).
class VoicePickerSheet extends StatefulWidget {
  const VoicePickerSheet({super.key, required this.store});

  final TtsSettingsStore store;

  static const String sampleText =
      'Bình an của Đấng Christ ở cùng anh chị em. Hãy đọc Ma-thi-ơ 5:16-18.';

  @override
  State<VoicePickerSheet> createState() => _VoicePickerSheetState();
}

class _VoicePickerSheetState extends State<VoicePickerSheet> {
  TtsEngine? _previewEngine;
  bool _previewing = false;
  String? _previewNote;
  List<DeviceVoice> _deviceVoices = const [];
  late final TextEditingController _apiKeyCtrl;

  TtsSettingsStore get store => widget.store;

  @override
  void initState() {
    super.initState();
    _apiKeyCtrl = TextEditingController(text: store.apiKey);
    DeviceTtsEngine.listVietnameseVoices().then((v) {
      if (mounted) setState(() => _deviceVoices = v);
    });
  }

  @override
  void dispose() {
    _previewEngine?.dispose();
    _apiKeyCtrl.dispose();
    super.dispose();
  }

  Future<void> _preview() async {
    await _previewEngine?.stop();
    await _previewEngine?.dispose();
    final engine = store.provider == TtsProviderType.device
        ? store.buildEngine()
        : NeuTtsEngine(
            serverUrl: store.serverUrl,
            voiceId: store.voiceId,
            apiKey: store.apiKey,
            fallbackEngine: DeviceTtsEngine(preferredVoiceName: store.deviceVoiceName),
          );
    _previewEngine = engine;
    setState(() {
      _previewing = true;
      _previewNote = null;
    });
    engine.onParagraphComplete = () {
      if (mounted) setState(() => _previewing = false);
    };
    engine.onError = (m) {
      if (mounted) {
        setState(() {
          _previewing = false;
          _previewNote = m;
        });
      }
    };
    await engine.initialize();
    final spoken = BibleReferenceTtsNormalizer.normalize(VoicePickerSheet.sampleText);
    await engine.speak(spoken, speed: 1.0);
    if (NeuTtsEngine.freeQuotaBlocked && mounted) {
      setState(() => _previewNote =
          'VieNeu miễn phí đang giới hạn lượt — đang phát tạm bằng giọng máy.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final isDevice = store.provider == TtsProviderType.device;
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.85,
              ),
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg, AppSpacing.md, AppSpacing.lg, AppSpacing.lg,
                ),
                children: [
                  Row(
                    children: [
                      Icon(Icons.record_voice_over_rounded, color: palette.accent),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text('Giọng đọc', style: text.titleMedium?.copyWith(
                          color: palette.textPrimary, fontWeight: FontWeight.w700,
                        )),
                      ),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: palette.accent,
                          foregroundColor: palette.accentOnColor,
                        ),
                        onPressed: _previewing ? () async {
                          await _previewEngine?.stop();
                          setState(() => _previewing = false);
                        } : _preview,
                        icon: Icon(_previewing ? Icons.stop_rounded : Icons.play_arrow_rounded, size: 18),
                        label: Text(_previewing ? 'Dừng' : 'Nghe thử'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '“${VoicePickerSheet.sampleText}”\n→ đọc: “${BibleReferenceTtsNormalizer.normalize(VoicePickerSheet.sampleText)}”',
                    style: text.bodySmall?.copyWith(color: palette.textSecondary),
                  ),
                  if (_previewNote != null) ...[
                    const SizedBox(height: 6),
                    Text(_previewNote!, style: text.bodySmall?.copyWith(color: palette.gold, fontWeight: FontWeight.w600)),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, icon: Icon(Icons.graphic_eq_rounded), label: Text('VieNeu Miền Nam')),
                      ButtonSegment(value: true, icon: Icon(Icons.phone_android_rounded), label: Text('Giọng máy')),
                    ],
                    selected: {isDevice},
                    onSelectionChanged: (s) => store.update(
                      provider: s.first ? TtsProviderType.device : TtsProviderType.bundledOffline,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  if (!isDevice) ...[
                    Text('Giọng Miền Nam (VieNeu-TTS)', style: text.labelLarge?.copyWith(color: palette.textPrimary)),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final v in VieNeuSouthernVoices.all)
                          ChoiceChip(
                            selected: store.voiceId == v.id,
                            selectedColor: palette.accent,
                            labelStyle: TextStyle(
                              color: store.voiceId == v.id ? palette.accentOnColor : palette.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                            avatar: Icon(
                              v.gender == 'Nữ' ? Icons.face_3_rounded : Icons.face_rounded,
                              size: 16,
                              color: store.voiceId == v.id ? palette.accentOnColor : palette.accent,
                            ),
                            label: Text('${v.id} · ${v.gender}'),
                            onSelected: (_) => store.update(voiceId: v.id),
                          ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'Sách có sẵn audio nhúng sẽ phát 100% offline. Sách bạn tự nhập dùng VieNeu Cloud miễn phí '
                      '(không cần tài khoản) và lưu đệm để nghe lại không cần mạng. Nếu hết lượt miễn phí, app tự chuyển sang giọng máy.',
                      style: text.bodySmall?.copyWith(color: palette.textSecondary),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    TextField(
                      controller: _apiKeyCtrl,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Khoá API VieNeu (tuỳ chọn, bắt đầu bằng vn_)',
                        isDense: true,
                      ),
                      onSubmitted: (v) => store.update(apiKey: v),
                      onEditingComplete: () => store.update(apiKey: _apiKeyCtrl.text),
                    ),
                  ] else ...[
                    Text('Giọng tiếng Việt trên máy', style: text.labelLarge?.copyWith(color: palette.textPrimary)),
                    const SizedBox(height: 6),
                    if (_deviceVoices.isEmpty)
                      Text(
                        'Không đọc được danh sách giọng của máy. App sẽ dùng giọng vi-VN mặc định.',
                        style: text.bodySmall?.copyWith(color: palette.textSecondary),
                      )
                    else
                      for (final v in _deviceVoices)
                        RadioListTile<String>(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          value: v.name,
                          groupValue: store.deviceVoiceName.isEmpty
                              ? _deviceVoices.first.name
                              : store.deviceVoiceName,
                          title: Text(v.name, style: TextStyle(color: palette.textPrimary)),
                          subtitle: Text(
                            v.looksSouthern ? '${v.locale} · gợi ý Miền Nam' : v.locale,
                            style: TextStyle(color: palette.textSecondary),
                          ),
                          onChanged: (n) => store.update(deviceVoiceName: n ?? ''),
                        ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
