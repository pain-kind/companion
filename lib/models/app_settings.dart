import 'persona.dart';
import 'scene_mode.dart';

enum LlmProvider { deepseek, openai, claude, custom }

extension LlmProviderX on LlmProvider {
  String get label => switch (this) {
        LlmProvider.deepseek => 'DeepSeek',
        LlmProvider.openai => 'OpenAI',
        LlmProvider.claude => 'Claude',
        LlmProvider.custom => '自定义（OpenAI 兼容）',
      };

  String get defaultModel => switch (this) {
        LlmProvider.deepseek => 'deepseek-chat',
        LlmProvider.openai => 'gpt-4o-mini',
        LlmProvider.claude => 'claude-sonnet-4-5',
        LlmProvider.custom => 'deepseek-chat',
      };

  String get defaultBaseUrl => switch (this) {
        LlmProvider.deepseek => 'https://api.deepseek.com',
        LlmProvider.openai => 'https://api.openai.com/v1',
        LlmProvider.claude => 'https://api.anthropic.com',
        LlmProvider.custom => 'https://api.siliconflow.cn/v1',
      };

  /// 申请密钥的地址，设置页里给用户看
  String get consoleUrl => switch (this) {
        LlmProvider.deepseek => 'https://platform.deepseek.com/api_keys',
        LlmProvider.openai => 'https://platform.openai.com/api-keys',
        LlmProvider.claude => 'https://console.anthropic.com/settings/keys',
        LlmProvider.custom => 'https://cloud.siliconflow.cn/account/ak',
      };

  /// 常用国内可直连的 OpenAI 兼容服务，给设置页做快捷模板
  static const List<LlmProvider> openAiCompatible = <LlmProvider>[
    LlmProvider.deepseek,
    LlmProvider.openai,
    LlmProvider.custom,
  ];
}

/// 语音识别服务预设
class AsrPreset {
  const AsrPreset({
    required this.id,
    required this.label,
    required this.baseUrl,
    required this.model,
    required this.hint,
  });

  final String id;
  final String label;
  final String baseUrl;
  final String model;
  final String hint;
}

const List<AsrPreset> kAsrPresets = <AsrPreset>[
  AsrPreset(
    id: 'siliconflow',
    label: '硅基流动（免费额度，国内直连）',
    baseUrl: 'https://api.siliconflow.cn/v1',
    model: 'FunAudioLLM/SenseVoiceSmall',
    hint: 'cloud.siliconflow.cn 注册即送额度，SenseVoice 中文识别很准',
  ),
  AsrPreset(
    id: 'openai',
    label: 'OpenAI Whisper',
    baseUrl: 'https://api.openai.com/v1',
    model: 'whisper-1',
    hint: '需要能访问 OpenAI，按分钟计费',
  ),
  AsrPreset(
    id: 'custom',
    label: '自定义（OpenAI 兼容）',
    baseUrl: '',
    model: '',
    hint: '任何接受 /audio/transcriptions 的服务都能填这里',
  ),
];

/// 语音合成服务预设
class TtsPreset {
  const TtsPreset({
    required this.id,
    required this.label,
    required this.baseUrl,
    required this.model,
    required this.voice,
    required this.hint,
  });

  final String id;
  final String label;
  final String baseUrl;
  final String model;
  final String voice;
  final String hint;
}

const List<TtsPreset> kTtsPresets = <TtsPreset>[
  TtsPreset(
    id: 'cosyvoice',
    label: '硅基流动 CosyVoice（豆包级音色 + 可克隆）',
    baseUrl: 'https://api.siliconflow.cn/v1',
    model: 'FunAudioLLM/CosyVoice2-0.5B',
    voice: 'FunAudioLLM/CosyVoice2-0.5B:alex',
    hint: '支持系统预设音色和你自己上传的克隆音色，与语音识别共用一个 Key',
  ),
  TtsPreset(
    id: 'openai',
    label: 'OpenAI TTS',
    baseUrl: 'https://api.openai.com/v1',
    model: 'tts-1',
    voice: 'nova',
    hint: '需要能访问 OpenAI',
  ),
  TtsPreset(
    id: 'custom',
    label: '自定义（OpenAI 兼容）',
    baseUrl: '',
    model: '',
    voice: '',
    hint: '任何接受 /audio/speech 的服务，例如自建的 Edge-TTS 代理',
  ),
];

/// CosyVoice 常用系统音色（硅基流动）
const List<List<String>> kCosyVoiceOptions = <List<String>>[
  <String>['FunAudioLLM/CosyVoice2-0.5B:alex', '沉稳中性'],
  <String>['FunAudioLLM/CosyVoice2-0.5B:anna', '温柔女声'],
  <String>['FunAudioLLM/CosyVoice2-0.5B:bella', '甜美女声'],
  <String>['FunAudioLLM/CosyVoice2-0.5B:benjamin', '低音男声'],
  <String>['FunAudioLLM/CosyVoice2-0.5B:charles', '磁性男声'],
  <String>['FunAudioLLM/CosyVoice2-0.5B:claire', '知性女声'],
  <String>['FunAudioLLM/CosyVoice2-0.5B:david', '清朗男声'],
  <String>['FunAudioLLM/CosyVoice2-0.5B:diana', '轻快女声'],
];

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
    this.baseUrl = '',
    this.scene = SceneMode.chat,
    this.autoSpeak = true,
    this.ttsRate = 0.5,
    this.ttsPitch = 1.0,
    this.proactiveEnabled = true,
    this.wakeWord = '',
    this.hasRobot = false,
    this.customBasePrompt = '',
    this.themeMode = 'system',
    this.accentColor = 0xFFE4728C,
    this.asrPresetId = 'siliconflow',
    this.asrBaseUrl = 'https://api.siliconflow.cn/v1',
    this.asrModel = 'FunAudioLLM/SenseVoiceSmall',
    this.ttsEngine = 'system',
    this.ttsPresetId = 'cosyvoice',
    this.ttsBaseUrl = 'https://api.siliconflow.cn/v1',
    this.ttsModel = 'FunAudioLLM/CosyVoice2-0.5B',
    this.ttsVoice = 'FunAudioLLM/CosyVoice2-0.5B:alex',
    this.customPersonaName = '',
    this.customPersonaText = '',
    this.useCustomPersona = false,
    this.webSearchEnabled = false,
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

  /// 空字符串表示使用该 provider 的默认地址
  final String baseUrl;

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

  /// system / light / dark
  final String themeMode;

  /// 主题色
  final int accentColor;

  // ---- 语音识别 ----
  final String asrPresetId;
  final String asrBaseUrl;
  final String asrModel;

  // ---- 语音合成 ----
  /// system 用 iOS 系统音色；cloud 走 OpenAI 兼容的 /audio/speech
  final String ttsEngine;
  final String ttsPresetId;
  final String ttsBaseUrl;
  final String ttsModel;
  final String ttsVoice;

  // ---- 自定义人设 ----
  /// 用户自己写的人设名字与内容，useCustomPersona 为 true 时优先生效
  final String customPersonaName;
  final String customPersonaText;
  final bool useCustomPersona;

  /// 是否让模型自己判断需要联网（配合后续检索服务）
  final bool webSearchEnabled;

  String get effectiveModel => model.trim().isEmpty ? provider.defaultModel : model;

  String get effectiveBaseUrl =>
      baseUrl.trim().isEmpty ? provider.defaultBaseUrl : baseUrl.trim();

  bool get isDark => themeMode == 'dark';

  AppSettings copyWith({
    bool? onboardingDone,
    String? aiName,
    String? userName,
    Persona? persona,
    String? presetId,
    LlmProvider? provider,
    String? model,
    String? baseUrl,
    SceneMode? scene,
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
    return AppSettings(
      onboardingDone: onboardingDone ?? this.onboardingDone,
      aiName: aiName ?? this.aiName,
      userName: userName ?? this.userName,
      persona: persona ?? this.persona,
      presetId: presetId ?? this.presetId,
      provider: provider ?? this.provider,
      model: model ?? this.model,
      baseUrl: baseUrl ?? this.baseUrl,
      scene: scene ?? this.scene,
      autoSpeak: autoSpeak ?? this.autoSpeak,
      ttsRate: ttsRate ?? this.ttsRate,
      ttsPitch: ttsPitch ?? this.ttsPitch,
      proactiveEnabled: proactiveEnabled ?? this.proactiveEnabled,
      wakeWord: wakeWord ?? this.wakeWord,
      hasRobot: hasRobot ?? this.hasRobot,
      customBasePrompt: customBasePrompt ?? this.customBasePrompt,
      themeMode: themeMode ?? this.themeMode,
      accentColor: accentColor ?? this.accentColor,
      asrPresetId: asrPresetId ?? this.asrPresetId,
      asrBaseUrl: asrBaseUrl ?? this.asrBaseUrl,
      asrModel: asrModel ?? this.asrModel,
      ttsEngine: ttsEngine ?? this.ttsEngine,
      ttsPresetId: ttsPresetId ?? this.ttsPresetId,
      ttsBaseUrl: ttsBaseUrl ?? this.ttsBaseUrl,
      ttsModel: ttsModel ?? this.ttsModel,
      ttsVoice: ttsVoice ?? this.ttsVoice,
      customPersonaName: customPersonaName ?? this.customPersonaName,
      customPersonaText: customPersonaText ?? this.customPersonaText,
      useCustomPersona: useCustomPersona ?? this.useCustomPersona,
      webSearchEnabled: webSearchEnabled ?? this.webSearchEnabled,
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
        'baseUrl': baseUrl,
        'scene': scene.name,
        'autoSpeak': autoSpeak,
        'ttsRate': ttsRate,
        'ttsPitch': ttsPitch,
        'proactiveEnabled': proactiveEnabled,
        'wakeWord': wakeWord,
        'hasRobot': hasRobot,
        'customBasePrompt': customBasePrompt,
        'themeMode': themeMode,
        'accentColor': accentColor,
        'asrPresetId': asrPresetId,
        'asrBaseUrl': asrBaseUrl,
        'asrModel': asrModel,
        'ttsEngine': ttsEngine,
        'ttsPresetId': ttsPresetId,
        'ttsBaseUrl': ttsBaseUrl,
        'ttsModel': ttsModel,
        'ttsVoice': ttsVoice,
        'customPersonaName': customPersonaName,
        'customPersonaText': customPersonaText,
        'useCustomPersona': useCustomPersona,
        'webSearchEnabled': webSearchEnabled,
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
      baseUrl: (json['baseUrl'] as String?) ?? '',
      scene: SceneModeX.fromDbName((json['scene'] as String?) ?? 'chat'),
      autoSpeak: (json['autoSpeak'] as bool?) ?? true,
      ttsRate: (json['ttsRate'] as num?)?.toDouble() ?? 0.5,
      ttsPitch: (json['ttsPitch'] as num?)?.toDouble() ?? 1.0,
      proactiveEnabled: (json['proactiveEnabled'] as bool?) ?? true,
      wakeWord: (json['wakeWord'] as String?) ?? '',
      hasRobot: (json['hasRobot'] as bool?) ?? false,
      customBasePrompt: (json['customBasePrompt'] as String?) ?? '',
      themeMode: (json['themeMode'] as String?) ?? 'system',
      accentColor: (json['accentColor'] as int?) ?? 0xFFE4728C,
      asrPresetId: (json['asrPresetId'] as String?) ?? 'siliconflow',
      asrBaseUrl:
          (json['asrBaseUrl'] as String?) ?? 'https://api.siliconflow.cn/v1',
      asrModel:
          (json['asrModel'] as String?) ?? 'FunAudioLLM/SenseVoiceSmall',
      ttsEngine: (json['ttsEngine'] as String?) ?? 'system',
      ttsPresetId: (json['ttsPresetId'] as String?) ?? 'cosyvoice',
      ttsBaseUrl:
          (json['ttsBaseUrl'] as String?) ?? 'https://api.siliconflow.cn/v1',
      ttsModel:
          (json['ttsModel'] as String?) ?? 'FunAudioLLM/CosyVoice2-0.5B',
      ttsVoice: (json['ttsVoice'] as String?) ??
          'FunAudioLLM/CosyVoice2-0.5B:alex',
      customPersonaName: (json['customPersonaName'] as String?) ?? '',
      customPersonaText: (json['customPersonaText'] as String?) ?? '',
      useCustomPersona: (json['useCustomPersona'] as bool?) ?? false,
      webSearchEnabled: (json['webSearchEnabled'] as bool?) ?? false,
    );
  }
}
