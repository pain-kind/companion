import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/app_settings.dart';
import '../../models/persona.dart';
import '../../services/storage_service.dart';
import '../../services/tts_service.dart';
import '../../services/usage_service.dart';
import '../../state/memory_controller.dart';
import '../../state/providers.dart';
import '../../state/settings_controller.dart';
import '../../state/usage_controller.dart';

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  final TextEditingController _aiName = TextEditingController();
  final TextEditingController _userName = TextEditingController();
  final TextEditingController _model = TextEditingController();
  final TextEditingController _baseUrl = TextEditingController();
  final TextEditingController _llmKey = TextEditingController();
  final TextEditingController _asrKey = TextEditingController();
  final TextEditingController _ttsKey = TextEditingController();
  final TextEditingController _asrBaseUrl = TextEditingController();
  final TextEditingController _asrModel = TextEditingController();
  final TextEditingController _ttsBaseUrl = TextEditingController();
  final TextEditingController _ttsModel = TextEditingController();
  final TextEditingController _customName = TextEditingController();
  final TextEditingController _customText = TextEditingController();

  static const List<int> _accentColors = <int>[
    0xFFE4728C,
    0xFF7E93E8,
    0xFF62A98C,
    0xFFE0A458,
    0xFF9C7BE0,
    0xFF5C8FC4,
  ];

  @override
  void initState() {
    super.initState();
    final AppSettings s = ref.read(settingsProvider);
    _aiName.text = s.aiName;
    _userName.text = s.userName;
    _model.text = s.model;
    _baseUrl.text = s.baseUrl;
    _asrBaseUrl.text = s.asrBaseUrl;
    _asrModel.text = s.asrModel;
    _ttsBaseUrl.text = s.ttsBaseUrl;
    _ttsModel.text = s.ttsModel;
    _customName.text = s.customPersonaName;
    _customText.text = s.customPersonaText;
  }

  @override
  void dispose() {
    for (final TextEditingController c in <TextEditingController>[
      _aiName,
      _userName,
      _model,
      _baseUrl,
      _llmKey,
      _asrKey,
      _ttsKey,
      _asrBaseUrl,
      _asrModel,
      _ttsBaseUrl,
      _ttsModel,
      _customName,
      _customText,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppSettings settings = ref.watch(settingsProvider);
    final SettingsController actions = ref.read(settingsProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 40),
        children: <Widget>[
          _setupBanner(settings),
          _identityCard(actions),
          _appearanceCard(settings, actions),
          _personaCard(settings, actions),
          _modelCard(settings, actions),
          _voiceCard(settings, actions),
          _asrCard(settings, actions),
          _usageCard(),
          _dataCard(),
          const SizedBox(height: 20),
          const Center(
            child: Text(
              '私有陪伴 v0.2.0 · 所有数据只存在这台手机上',
              style: TextStyle(fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------- 通用组件 ----------------

  Widget _cardShell({
    required String title,
    String? subtitle,
    required List<Widget> children,
    bool expanded = false,
  }) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        initiallyExpanded: expanded,
        shape: const Border(),
        collapsedShape: const Border(),
        title: Text(title, style: const TextStyle(fontSize: 14)),
        subtitle: subtitle == null
            ? null
            : Text(subtitle, style: const TextStyle(fontSize: 11)),
        childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
        children: children,
      ),
    );
  }

  Widget _row(String label, String value) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: <Widget>[
          Text(label, style: const TextStyle(fontSize: 13)),
          const Spacer(),
          Text(
            value,
            style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  Widget _field({
    required String label,
    required TextEditingController controller,
    String? hint,
    bool obscure = false,
    ValueChanged<String>? onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: TextField(
        controller: controller,
        obscureText: obscure,
        onChanged: onChanged,
        style: const TextStyle(fontSize: 13),
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          isDense: true,
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }

  Widget _slider(
    String label,
    int value,
    String description,
    ValueChanged<int> onChanged,
  ) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Text(label, style: const TextStyle(fontSize: 13)),
            const Spacer(),
            Text(
              '$value',
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
          ],
        ),
        Slider(
          value: value.toDouble(),
          min: 0,
          max: 100,
          divisions: 100,
          onChanged: (double v) => onChanged(v.round()),
        ),
        Text(
          description,
          style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 4),
      ],
    );
  }

  Widget _keySaver({
    required TextEditingController controller,
    required String label,
    required Future<void> Function(String) onSave,
    required AsyncValue<String> state,
  }) {
    final String hint = state.maybeWhen(
      data: (String key) => key.isEmpty ? '还没填' : '已保存，重新填会覆盖',
      orElse: () => '未读取',
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _field(
          label: label,
          controller: controller,
          hint: hint,
          obscure: true,
        ),
        const SizedBox(height: 8),
        FilledButton.tonal(
          onPressed: () async {
            await onSave(controller.text);
            controller.clear();
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('已保存到钥匙串'),
                duration: Duration(seconds: 1),
              ),
            );
          },
          child: const Text('保存 Key'),
        ),
      ],
    );
  }

  // ---------------- 各个卡片 ----------------

  /// 缺 Key 时的提醒，装完第一眼就知道还要配什么
  Widget _setupBanner(AppSettings settings) {
    final String apiKey = ref.watch(apiKeyProvider).valueOrNull ?? '';
    final String asrKey = ref.watch(asrKeyProvider).valueOrNull ?? '';
    final String ttsKey = ref.watch(ttsKeyProvider).valueOrNull ?? '';

    final List<String> tips = <String>[];
    if (apiKey.isEmpty) {
      tips.add('还没填模型 API Key，现在聊不起来');
    }
    if (asrKey.isEmpty) {
      tips.add('语音识别还没配 Key，按麦克风会失败（下面是「语音识别」）');
    }
    if (settings.ttsEngine == 'cloud' && ttsKey.isEmpty) {
      tips.add('云端音色还没配 Key，会自动退回系统音色');
    }
    if (tips.isEmpty) return const SizedBox.shrink();

    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            '还差几步就能用',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: scheme.onSecondaryContainer,
            ),
          ),
          const SizedBox(height: 6),
          ...tips.map(
            (String tip) => Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                '· $tip',
                style: TextStyle(
                  fontSize: 11.5,
                  color: scheme.onSecondaryContainer,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _identityCard(SettingsController actions) {
    return _cardShell(
      title: '身份',
      subtitle: 'TA 的名字和 TA 对你的称呼',
      expanded: true,
      children: <Widget>[
        _field(
          label: 'TA 的名字',
          controller: _aiName,
          onChanged: (String v) => actions.patch(aiName: v.trim()),
        ),
        _field(
          label: 'TA 称呼你',
          controller: _userName,
          onChanged: (String v) => actions.patch(userName: v.trim()),
        ),
      ],
    );
  }

  Widget _appearanceCard(AppSettings settings, SettingsController actions) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return _cardShell(
      title: '外观',
      subtitle: '深色模式与主题色',
      children: <Widget>[
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: Text('模式', style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
        ),
        const SizedBox(height: 6),
        SegmentedButton<String>(
          segments: const <ButtonSegment<String>>[
            ButtonSegment<String>(value: 'system', label: Text('跟随系统')),
            ButtonSegment<String>(value: 'light', label: Text('浅色')),
            ButtonSegment<String>(value: 'dark', label: Text('深色')),
          ],
          selected: <String>{settings.themeMode},
          onSelectionChanged: (Set<String> value) =>
              actions.patch(themeMode: value.first),
        ),
        const SizedBox(height: 14),
        Align(
          alignment: Alignment.centerLeft,
          child: Text('主题色', style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 10,
          children: _accentColors.map((int color) {
            final bool selected = settings.accentColor == color;
            return GestureDetector(
              onTap: () => actions.patch(accentColor: color),
              child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: Color(color),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? scheme.onSurface : Colors.transparent,
                    width: 2,
                  ),
                ),
                child: selected
                    ? const Icon(Icons.check, size: 16, color: Colors.white)
                    : null,
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _personaCard(AppSettings settings, SettingsController actions) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return _cardShell(
      title: '人设',
      subtitle: settings.useCustomPersona
          ? '正在用自定义人设：${settings.customPersonaName.isEmpty ? '未命名' : settings.customPersonaName}'
          : '预设模板 + 五维微调',
      children: <Widget>[
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: kPersonaPresets
              .map(
                (PersonaPreset p) => ChoiceChip(
                  label: Text(p.name, style: const TextStyle(fontSize: 12)),
                  selected: !settings.useCustomPersona &&
                      settings.presetId == p.id,
                  onSelected: (_) => actions.applyPreset(p),
                ),
              )
              .toList(),
        ),
        const Divider(height: 24),
        _slider(
          '外向度',
          settings.persona.outward,
          settings.persona.outwardText,
          (int v) =>
              actions.updatePersona(settings.persona.copyWith(outward: v)),
        ),
        _slider(
          '温柔度',
          settings.persona.gentle,
          settings.persona.gentleText,
          (int v) =>
              actions.updatePersona(settings.persona.copyWith(gentle: v)),
        ),
        _slider(
          '话痨度',
          settings.persona.talkative,
          settings.persona.talkativeText,
          (int v) =>
              actions.updatePersona(settings.persona.copyWith(talkative: v)),
        ),
        _slider(
          '理性度',
          settings.persona.rational,
          settings.persona.rationalText,
          (int v) =>
              actions.updatePersona(settings.persona.copyWith(rational: v)),
        ),
        _slider(
          '亲昵感',
          settings.persona.intimacy,
          settings.persona.intimacyText,
          (int v) =>
              actions.updatePersona(settings.persona.copyWith(intimacy: v)),
        ),
        const Divider(height: 24),
        Row(
          children: <Widget>[
            const Text('自定义人设', style: TextStyle(fontSize: 13)),
            const Spacer(),
            TextButton(
              onPressed: () => _importCard(),
              child: const Text('导入酒馆卡', style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
        Text(
          '把你想要的性格直接写下来，优先级高于上面的滑条。',
          style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
        ),
        _field(label: '人设名（可选）', controller: _customName),
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: TextField(
            controller: _customText,
            minLines: 4,
            maxLines: 8,
            style: const TextStyle(fontSize: 13),
            decoration: const InputDecoration(
              labelText: '人设描述',
              hintText: '例如：你说话简短，习惯用反问结尾，偶尔毒舌但会默默关心人，'
                  '不用颜文字，不说肉麻话，喜欢聊电影。',
              border: OutlineInputBorder(),
              alignLabelWithHint: true,
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            FilledButton.tonal(
              onPressed: () async {
                await actions.enableCustomPersona(
                  _customName.text.trim(),
                  _customText.text.trim(),
                );
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('已启用自定义人设'),
                    duration: Duration(seconds: 1),
                  ),
                );
              },
              child: const Text('启用'),
            ),
            const SizedBox(width: 8),
            if (settings.useCustomPersona)
              TextButton(
                onPressed: actions.disableCustomPersona,
                child: const Text('关闭'),
              ),
          ],
        ),
      ],
    );
  }

  Widget _modelCard(AppSettings settings, SettingsController actions) {
    final AsyncValue<String> keyState = ref.watch(apiKeyProvider);
    return _cardShell(
      title: '模型',
      subtitle: '${settings.provider.label} · ${settings.effectiveModel}',
      children: <Widget>[
        const SizedBox(height: 6),
        DropdownButtonFormField<LlmProvider>(
          key: ValueKey<String>('provider_${settings.provider.name}'),
          initialValue: settings.provider,
          decoration: const InputDecoration(
            labelText: '服务商',
            isDense: true,
            border: OutlineInputBorder(),
          ),
          items: LlmProvider.values
              .map(
                (LlmProvider p) => DropdownMenuItem<LlmProvider>(
                  value: p,
                  child: Text(p.label, style: const TextStyle(fontSize: 13)),
                ),
              )
              .toList(),
          onChanged: (LlmProvider? value) {
            if (value == null) return;
            actions.patch(provider: value, model: '', baseUrl: '');
            _model.clear();
            _baseUrl.clear();
            ref.invalidate(apiKeyProvider);
          },
        ),
        _field(
          label: '接口地址（留空用默认）',
          controller: _baseUrl,
          hint: settings.provider.defaultBaseUrl,
          onChanged: (String v) => actions.patch(baseUrl: v.trim()),
        ),
        _field(
          label: '模型名（留空用默认）',
          controller: _model,
          hint: settings.provider.defaultModel,
          onChanged: (String v) => actions.patch(model: v.trim()),
        ),
        _keySaver(
          controller: _llmKey,
          label: '${settings.provider.label} API Key',
          state: keyState,
          onSave: actions.saveApiKey,
        ),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            '任何 OpenAI 兼容服务都能用：硅基流动、OpenRouter、Kimi、智谱都在「自定义」里填地址即可。',
            style: TextStyle(
              fontSize: 11,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }

  Widget _voiceCard(AppSettings settings, SettingsController actions) {
    final AsyncValue<String> ttsKeyState = ref.watch(ttsKeyProvider);
    final bool cloud = settings.ttsEngine == 'cloud';
    return _cardShell(
      title: '语音播报',
      subtitle: cloud ? '云端音色' : 'iOS 系统音色',
      children: <Widget>[
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: settings.autoSpeak,
          onChanged: (bool v) => actions.patch(autoSpeak: v),
          title: const Text('自动播报', style: TextStyle(fontSize: 13)),
        ),
        SegmentedButton<String>(
          segments: const <ButtonSegment<String>>[
            ButtonSegment<String>(value: 'system', label: Text('系统音色')),
            ButtonSegment<String>(value: 'cloud', label: Text('云端音色')),
          ],
          selected: <String>{settings.ttsEngine},
          onSelectionChanged: (Set<String> value) =>
              actions.patch(ttsEngine: value.first),
        ),
        if (cloud) ...<Widget>[
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            key: ValueKey<String>('tts_preset_${settings.ttsPresetId}'),
            initialValue: settings.ttsPresetId,
            decoration: const InputDecoration(
              labelText: '服务',
              isDense: true,
              border: OutlineInputBorder(),
            ),
            items: kTtsPresets
                .map(
                  (TtsPreset p) => DropdownMenuItem<String>(
                    value: p.id,
                    child: Text(p.label, style: const TextStyle(fontSize: 12)),
                  ),
                )
                .toList(),
            onChanged: (String? id) {
              if (id == null) return;
              final TtsPreset preset =
                  kTtsPresets.firstWhere((TtsPreset p) => p.id == id);
              actions.patch(
                ttsPresetId: preset.id,
                ttsBaseUrl: preset.baseUrl,
                ttsModel: preset.model,
                ttsVoice: preset.voice,
              );
              _ttsBaseUrl.text = preset.baseUrl;
              _ttsModel.text = preset.model;
            },
          ),
          if (settings.ttsPresetId == 'cosyvoice')
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: DropdownButtonFormField<String>(
                key: ValueKey<String>('tts_voice_${settings.ttsVoice}'),
                initialValue: settings.ttsVoice,
                decoration: const InputDecoration(
                  labelText: '音色',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
                items: kCosyVoiceOptions
                    .map(
                      (List<String> v) => DropdownMenuItem<String>(
                        value: v[0],
                        child: Text(
                          '${v[1]}  ${v[0].split(':').last}',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (String? value) {
                  if (value != null) actions.patch(ttsVoice: value);
                },
              ),
            ),
          _field(
            label: '接口地址',
            controller: _ttsBaseUrl,
            hint: 'https://api.siliconflow.cn/v1',
            onChanged: (String v) => actions.patch(ttsBaseUrl: v.trim()),
          ),
          _field(
            label: '模型名',
            controller: _ttsModel,
            hint: 'FunAudioLLM/CosyVoice2-0.5B',
            onChanged: (String v) => actions.patch(ttsModel: v.trim()),
          ),
          _keySaver(
            controller: _ttsKey,
            label: '语音合成 API Key',
            state: ttsKeyState,
            onSave: actions.saveTtsKey,
          ),
        ],
        const SizedBox(height: 6),
        _slider(
          '语速',
          (settings.ttsRate * 100).round(),
          '默认 50，越小越慢',
          (int v) => actions.patch(ttsRate: v / 100),
        ),
        _slider(
          '音调',
          ((settings.ttsPitch - 0.5) * 66.6).round(),
          '越高越软',
          (int v) => actions.patch(ttsPitch: 0.5 + v / 66.6),
        ),
        const SizedBox(height: 6),
        Row(
          children: <Widget>[
            OutlinedButton(
              onPressed: () async {
                final TtsService tts = ref.read(ttsProvider);
                await tts.init(
                  rate: settings.ttsRate,
                  pitch: settings.ttsPitch,
                );
                final String key =
                    await StorageService.instance.readVoiceKey();
                await tts.speak(
                  TtsRequest(
                    text: '你好呀，我是${settings.aiName}，以后就由我陪着你。',
                    emotion: '温柔',
                    engine: settings.ttsEngine,
                    baseUrl: settings.ttsBaseUrl,
                    apiKey: key,
                    model: settings.ttsModel,
                    voice: settings.ttsVoice,
                    rate: settings.ttsRate,
                    pitch: settings.ttsPitch,
                  ),
                );
                final String? error = tts.lastError;
                if (error != null && mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(error)),
                  );
                }
              },
              child: const Text('试听'),
            ),
            const SizedBox(width: 8),
            FilledButton.tonal(
              onPressed: () => _runTtsDiagnose(settings),
              child: const Text('语音诊断'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _asrCard(AppSettings settings, SettingsController actions) {
    final AsyncValue<String> asrKeyState = ref.watch(asrKeyProvider);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final AsrPreset current = kAsrPresets.firstWhere(
      (AsrPreset p) => p.id == settings.asrPresetId,
      orElse: () => kAsrPresets.last,
    );
    return _cardShell(
      title: '语音识别',
      subtitle: current.label,
      children: <Widget>[
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          key: ValueKey<String>('asr_preset_${settings.asrPresetId}'),
          initialValue: settings.asrPresetId,
          decoration: const InputDecoration(
            labelText: '服务',
            isDense: true,
            border: OutlineInputBorder(),
          ),
          items: kAsrPresets
              .map(
                (AsrPreset p) => DropdownMenuItem<String>(
                  value: p.id,
                  child: Text(p.label, style: const TextStyle(fontSize: 12)),
                ),
              )
              .toList(),
          onChanged: (String? id) {
            if (id == null) return;
            final AsrPreset preset =
                kAsrPresets.firstWhere((AsrPreset p) => p.id == id);
            actions.patch(
              asrPresetId: preset.id,
              asrBaseUrl: preset.baseUrl,
              asrModel: preset.model,
            );
            _asrBaseUrl.text = preset.baseUrl;
            _asrModel.text = preset.model;
          },
        ),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            current.hint,
            style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
          ),
        ),
        _field(
          label: '接口地址',
          controller: _asrBaseUrl,
          onChanged: (String v) => actions.patch(asrBaseUrl: v.trim()),
        ),
        _field(
          label: '模型名',
          controller: _asrModel,
          onChanged: (String v) => actions.patch(asrModel: v.trim()),
        ),
        _keySaver(
          controller: _asrKey,
          label: '语音识别 API Key',
          state: asrKeyState,
          onSave: actions.saveAsrKey,
        ),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            '不再需要 OpenAI：硅基流动有免费额度，识别和播报可以用同一个 Key。',
            style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
          ),
        ),
      ],
    );
  }

  Widget _usageCard() {
    final AsyncValue<UsageStats> usage = ref.watch(usageProvider);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return _cardShell(
      title: '用量',
      subtitle: 'token 统计，只记在本机',
      children: <Widget>[
        usage.when(
          data: (UsageStats s) => Column(
            children: <Widget>[
              _row('今天请求', '${s.todayRequests} 次'),
              _row('今天 token', '${s.todayTokens}'),
              _row('累计请求', '${s.totalRequests} 次'),
              _row('累计 token', '${s.totalTokens}'),
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '费用以服务商后台账单为准，这里只统计用量。',
                  style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
                ),
              ),
            ],
          ),
          loading: () => const Padding(
            padding: EdgeInsets.all(12),
            child: LinearProgressIndicator(),
          ),
          error: (Object e, StackTrace st) => Text('读取失败：$e'),
        ),
      ],
    );
  }

  Widget _dataCard() {
    return _cardShell(
      title: '数据',
      subtitle: '清空对话与记忆',
      children: <Widget>[
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('清空全部数据', style: TextStyle(fontSize: 13)),
          subtitle: const Text(
            '删除所有对话、记忆和设置，无法恢复',
            style: TextStyle(fontSize: 11),
          ),
          trailing: const Icon(Icons.delete_forever),
          onTap: () async {
            final bool? confirmed = await showDialog<bool>(
              context: context,
              builder: (BuildContext dialogContext) => AlertDialog(
                title: const Text('确定要清空吗？'),
                content: const Text('所有陪伴记录都会被删掉，且无法恢复。'),
                actions: <Widget>[
                  TextButton(
                    onPressed: () => Navigator.pop(dialogContext, false),
                    child: const Text('再想想'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(dialogContext, true),
                    child: const Text('确定清空'),
                  ),
                ],
              ),
            );
            if (confirmed != true) return;
            await ref.read(databaseServiceProvider).wipe();
            ref.invalidate(memoriesProvider);
            ref.invalidate(statsProvider);
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('已清空')),
            );
          },
        ),
      ],
    );
  }

  // ---------------- 导入酒馆卡 ----------------

  /// 语音诊断：把每一步的真实结果打出来，方便定位是 Key、接口还是播放的问题
  Future<void> _runTtsDiagnose(AppSettings settings) async {
    final TtsService tts = ref.read(ttsProvider);
    await tts.init(rate: settings.ttsRate, pitch: settings.ttsPitch);
    final String key = await StorageService.instance.readVoiceKey();
    if (!mounted) return;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('语音诊断'),
        content: const Row(
          children: <Widget>[
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: 12),
            Text('正在检查…', style: TextStyle(fontSize: 13)),
          ],
        ),
      ),
    );

    final List<String> lines = await tts.diagnose(
      TtsRequest(
        text: '你好，这是语音诊断。',
        emotion: '平静',
        engine: settings.ttsEngine,
        baseUrl: settings.ttsBaseUrl,
        apiKey: key,
        model: settings.ttsModel,
        voice: settings.ttsVoice,
        rate: settings.ttsRate,
        pitch: settings.ttsPitch,
      ),
    );

    if (!mounted) return;
    Navigator.of(context).pop();
    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('诊断结果'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: lines
                .map(
                  (String line) => Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: SelectableText(
                      line,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                )
                .toList(),
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('知道了'),
          ),
        ],
      ),
    );
  }

  Future<void> _importCard() async {
    final TextEditingController input = TextEditingController();
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('导入角色卡'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text(
              '把 SillyTavern 角色卡的 JSON 粘贴进来（V2/V3 都支持）',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: input,
              minLines: 5,
              maxLines: 10,
              style: const TextStyle(fontSize: 11),
              decoration: const InputDecoration(
                hintText: '{"spec":"chara_card_v2","data":{...}}',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('导入'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    try {
      final dynamic decoded = jsonDecode(input.text.trim());
      Map<String, dynamic> data;
      if (decoded is Map<String, dynamic> && decoded['data'] is Map) {
        data = decoded['data'] as Map<String, dynamic>;
      } else if (decoded is Map<String, dynamic>) {
        data = decoded;
      } else {
        throw const FormatException('不是有效的 JSON 对象');
      }

      final String name = (data['name'] as String?) ?? '';
      final List<String> parts = <String>[];
      void add(String key, String label) {
        final String value = (data[key] as String?)?.trim() ?? '';
        if (value.isNotEmpty) parts.add('$label：$value');
      }

      add('description', '外观与身份');
      add('personality', '性格');
      add('scenario', '场景');
      add('first_mes', '开场白风格');
      add('mes_example', '说话示例');

      if (parts.isEmpty) {
        throw const FormatException('这张卡里没有可用的描述字段');
      }

      _customName.text = name;
      _customText.text = parts.join('\n');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('已填入，检查一下再点「启用」'),
          duration: Duration(seconds: 2),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('导入失败：$error')),
      );
    }
  }
}
