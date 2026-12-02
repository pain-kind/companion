import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/app_settings.dart';
import '../models/persona.dart';
import '../models/scene_mode.dart';
import '../services/storage_service.dart';
import 'usage_controller.dart';

class SettingsController extends StateNotifier<AppSettings> {
  SettingsController(this._ref) : super(StorageService.instance.loadSettings());

  final Ref _ref;

  Future<void> update(AppSettings next) async {
    state = next;
    await StorageService.instance.saveSettings(next);
  }

  Future<void> patch({
    bool? onboardingDone,
    String? aiName,
    String? userName,
    Persona? persona,
    String? presetId,
    LlmProvider? provider,
    String? model,
    String? baseUrl,
    bool? autoSpeak,
    double? ttsRate,
    double? ttsPitch,
    bool? proactiveEnabled,
    String? wakeWord,
    bool? hasRobot,
    String? customBasePrompt,
    String? themeMode,
    int? accentColor,
    String? asrPresetId,
    String? asrBaseUrl,
    String? asrModel,
    String? ttsEngine,
    String? ttsPresetId,
    String? ttsBaseUrl,
    String? ttsModel,
    String? ttsVoice,
    String? customPersonaName,
    String? customPersonaText,
    bool? useCustomPersona,
    bool? webSearchEnabled,
  }) {
    return update(
      state.copyWith(
        onboardingDone: onboardingDone,
        aiName: aiName,
        userName: userName,
        persona: persona,
        presetId: presetId,
        provider: provider,
        model: model,
        baseUrl: baseUrl,
        autoSpeak: autoSpeak,
        ttsRate: ttsRate,
        ttsPitch: ttsPitch,
        proactiveEnabled: proactiveEnabled,
        wakeWord: wakeWord,
        hasRobot: hasRobot,
        customBasePrompt: customBasePrompt,
        themeMode: themeMode,
        accentColor: accentColor,
        asrPresetId: asrPresetId,
        asrBaseUrl: asrBaseUrl,
        asrModel: asrModel,
        ttsEngine: ttsEngine,
        ttsPresetId: ttsPresetId,
        ttsBaseUrl: ttsBaseUrl,
        ttsModel: ttsModel,
        ttsVoice: ttsVoice,
        customPersonaName: customPersonaName,
        customPersonaText: customPersonaText,
        useCustomPersona: useCustomPersona,
        webSearchEnabled: webSearchEnabled,
      ),
    );
  }

  /// 手动拖动滑条后不再属于任何预设模板
  Future<void> updatePersona(Persona persona) {
    return update(state.copyWith(persona: persona, presetId: ''));
  }

  Future<void> applyPreset(PersonaPreset preset) {
    return update(
      state.copyWith(
        persona: preset.persona,
        presetId: preset.id,
        useCustomPersona: false,
      ),
    );
  }

  /// 切换到用户自己写的人设
  Future<void> enableCustomPersona(String name, String text) {
    return update(
      state.copyWith(
        customPersonaName: name,
        customPersonaText: text,
        useCustomPersona: true,
        presetId: '',
      ),
    );
  }

  Future<void> disableCustomPersona() {
    return update(state.copyWith(useCustomPersona: false));
  }

  Future<void> switchScene(SceneMode scene) {
    return update(state.copyWith(scene: scene));
  }

  Future<void> saveApiKey(String value) async {
    await StorageService.instance.writeApiKey(state.provider, value);
    _ref.invalidate(apiKeyProvider);
  }

  Future<void> saveAsrKey(String value) async {
    await StorageService.instance.writeAsrKey(value);
    _ref.invalidate(asrKeyProvider);
  }

  Future<void> saveTtsKey(String value) async {
    await StorageService.instance.writeTtsKey(value);
    _ref.invalidate(ttsKeyProvider);
  }
}

final StateNotifierProvider<SettingsController, AppSettings> settingsProvider =
    StateNotifierProvider<SettingsController, AppSettings>(
  (Ref ref) => SettingsController(ref),
);

/// 当前 provider 对应的 Key 是否已保存（用于设置页提示）
final AutoDisposeFutureProvider<String> apiKeyProvider =
    FutureProvider.autoDispose<String>((Ref ref) async {
  final LlmProvider provider =
      ref.watch(settingsProvider.select((AppSettings s) => s.provider));
  return StorageService.instance.readApiKey(provider);
});
