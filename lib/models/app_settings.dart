import 'persona.dart';
import 'scene_mode.dart';

enum LlmProvider { deepseek, openai, claude }

extension LlmProviderX on LlmProvider {
  String get label => switch (this) {
        LlmProvider.deepseek => 'DeepSeek',
        LlmProvider.openai => 'OpenAI',
        LlmProvider.claude => 'Claude',
      };

  String get defaultModel => switch (this) {
        LlmProvider.deepseek => 'deepseek-chat',
        LlmProvider.openai => 'gpt-4o-mini',
        LlmProvider.claude => 'claude-sonnet-4-5',
      };

  /// 申请密钥的地址，设置页里给用户看
  String get consoleUrl => switch (this) {
        LlmProvider.deepseek => 'https://platform.deepseek.com/api_keys',
        LlmProvider.openai => 'https://platform.openai.com/api-keys',
        LlmProvider.claude => 'https://console.anthropic.com/settings/keys',
      };
}

/// 全局配置。所有字段都会持久化到 SharedPreferences（API Key 单独存 Keychain）
class AppSettings {
  const AppSettings({
    this.onboardingDone = false,
    this.aiName = '小暖',
    this.userName = '你',
    this.persona = const Persona(),
    this.presetId = '',
    this.provider = LlmProvider.deepseek,
    this.model = '',
    this.scene = SceneMode.chat,
    this.autoSpeak = true,
    this.ttsRate = 0.5,
    this.ttsPitch = 1.0,
    this.proactiveEnabled = true,
    this.wakeWord = '',
    this.hasRobot = false,
    this.customBasePrompt = '',
  });

  final bool onboardingDone;

  /// AI 的名字
  final String aiName;

  /// AI 对用户的称呼
  final String userName;

  final Persona persona;

  /// 当前套用的预设模板 id，手动拖过滑条后清空
  final String presetId;

  final LlmProvider provider;

  /// 空字符串表示使用该 provider 的默认模型
  final String model;

  final SceneMode scene;

  /// 是否自动语音播报
  final bool autoSpeak;

  /// TTS 语速（iOS 上 0.5 约等于正常语速）
  final double ttsRate;

  /// TTS 音调
  final double ttsPitch;

  /// 是否允许主动问候
  final bool proactiveEnabled;

  /// 唤醒词，留空表示不启用
  final String wakeWord;

  /// 是否已连接实体机器人
  final bool hasRobot;

  /// 用户自定义的基础提示词，留空则使用内置版本
  final String customBasePrompt;

  String get effectiveModel => model.trim().isEmpty ? provider.defaultModel : model;

  AppSettings copyWith({
    bool? onboardingDone,
    String? aiName,
    String? userName,
    Persona? persona,
    String? presetId,
    LlmProvider? provider,
    String? model,
    SceneMode? scene,
    bool? autoSpeak,
    double? ttsRate,
    double? ttsPitch,
    bool? proactiveEnabled,
    String? wakeWord,
    bool? hasRobot,
    String? customBasePrompt,
  }) {
    return AppSettings(
      onboardingDone: onboardingDone ?? this.onboardingDone,
      aiName: aiName ?? this.aiName,
      userName: userName ?? this.userName,
      persona: persona ?? this.persona,
      presetId: presetId ?? this.presetId,
      provider: provider ?? this.provider,
      model: model ?? this.model,
      scene: scene ?? this.scene,
      autoSpeak: autoSpeak ?? this.autoSpeak,
      ttsRate: ttsRate ?? this.ttsRate,
      ttsPitch: ttsPitch ?? this.ttsPitch,
      proactiveEnabled: proactiveEnabled ?? this.proactiveEnabled,
      wakeWord: wakeWord ?? this.wakeWord,
      hasRobot: hasRobot ?? this.hasRobot,
      customBasePrompt: customBasePrompt ?? this.customBasePrompt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'onboardingDone': onboardingDone,
        'aiName': aiName,
        'userName': userName,
        'persona': persona.toJson(),
        'presetId': presetId,
        'provider': provider.name,
        'model': model,
        'scene': scene.name,
        'autoSpeak': autoSpeak,
        'ttsRate': ttsRate,
        'ttsPitch': ttsPitch,
        'proactiveEnabled': proactiveEnabled,
        'wakeWord': wakeWord,
        'hasRobot': hasRobot,
        'customBasePrompt': customBasePrompt,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    LlmProvider provider = LlmProvider.deepseek;
    for (final LlmProvider p in LlmProvider.values) {
      if (p.name == json['provider']) provider = p;
    }
    return AppSettings(
      onboardingDone: (json['onboardingDone'] as bool?) ?? false,
      aiName: (json['aiName'] as String?) ?? '小暖',
      userName: (json['userName'] as String?) ?? '你',
      persona: Persona.fromJson(
        (json['persona'] as Map<String, dynamic>?) ?? <String, dynamic>{},
      ),
      presetId: (json['presetId'] as String?) ?? '',
      provider: provider,
      model: (json['model'] as String?) ?? '',
      scene: SceneModeX.fromDbName((json['scene'] as String?) ?? 'chat'),
      autoSpeak: (json['autoSpeak'] as bool?) ?? true,
      ttsRate: (json['ttsRate'] as num?)?.toDouble() ?? 0.5,
      ttsPitch: (json['ttsPitch'] as num?)?.toDouble() ?? 1.0,
      proactiveEnabled: (json['proactiveEnabled'] as bool?) ?? true,
      wakeWord: (json['wakeWord'] as String?) ?? '',
      hasRobot: (json['hasRobot'] as bool?) ?? false,
      customBasePrompt: (json['customBasePrompt'] as String?) ?? '',
    );
  }
}
