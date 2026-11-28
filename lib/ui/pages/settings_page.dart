import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/app_settings.dart';
import '../../models/persona.dart';
import '../../services/tts_service.dart';
import '../../state/memory_controller.dart';
import '../../state/providers.dart';
import '../../state/settings_controller.dart';

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  late final TextEditingController _aiName;
  late final TextEditingController _userName;
  late final TextEditingController _model;
  final TextEditingController _apiKey = TextEditingController();

  @override
  void initState() {
    super.initState();
    final AppSettings s = ref.read(settingsProvider);
    _aiName = TextEditingController(text: s.aiName);
    _userName = TextEditingController(text: s.userName);
    _model = TextEditingController(text: s.model);
  }

  @override
  void dispose() {
    _aiName.dispose();
    _userName.dispose();
    _model.dispose();
    _apiKey.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppSettings settings = ref.watch(settingsProvider);
    final SettingsController actions = ref.read(settingsProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: <Widget>[
          _section('身份'),
          _card(<Widget>[
            _textRow(
              label: 'TA 的名字',
              controller: _aiName,
              onChanged: (String v) => actions.patch(aiName: v.trim()),
            ),
            const Divider(height: 1),
            _textRow(
              label: 'TA 称呼你',
              controller: _userName,
              onChanged: (String v) => actions.patch(userName: v.trim()),
            ),
          ]),

          _section('性格'),
          _personaCard(settings, actions),

          _section('模型'),
          _modelCard(settings, actions),

          _section('语音'),
          _voiceCard(settings, actions),

          _section('陪伴'),
          _card(<Widget>[
            SwitchListTile(
              value: settings.proactiveEnabled,
              onChanged: (bool v) => actions.patch(proactiveEnabled: v),
              title: const Text('允许 TA 主动开口'),
              subtitle: const Text('早 7-9 点、晚 22-24 点，或长时间没聊天时主动问候'),
            ),
          ]),

          _section('数据'),
          _dataCard(),

          const SizedBox(height: 24),
          const Center(
            child: Text(
              '私有陪伴 v0.1.0\n所有对话与记忆只存在这台手机上',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, color: Colors.black38),
            ),
          ),
        ],
      ),
    );
  }

  Widget _section(String title) => Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 8, left: 4),
        child: Text(
          title,
          style: const TextStyle(fontSize: 12.5, color: Colors.black45),
        ),
      );

  Widget _card(List<Widget> children) => Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFF1E6E4)),
        ),
        child: Column(children: children),
      );

  Widget _textRow({
    required String label,
    required TextEditingController controller,
    required ValueChanged<String> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        children: <Widget>[
          SizedBox(width: 88, child: Text(label, style: const TextStyle(fontSize: 14))),
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              textAlign: TextAlign.right,
              decoration: const InputDecoration(
                border: InputBorder.none,
                isDense: true,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _personaCard(AppSettings settings, SettingsController actions) {
    return _card(<Widget>[
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: Wrap(
          spacing: 8,
          runSpacing: 4,
          children: kPersonaPresets
              .map(
                (PersonaPreset p) => ChoiceChip(
                  label: Text(p.name, style: const TextStyle(fontSize: 12)),
                  selected: settings.presetId == p.id,
                  onSelected: (_) => actions.applyPreset(p),
                ),
              )
              .toList(),
        ),
      ),
      _slider(
        '外向度',
        settings.persona.outward,
        settings.persona.outwardText,
        (int v) => actions.updatePersona(settings.persona.copyWith(outward: v)),
      ),
      _slider(
        '温柔度',
        settings.persona.gentle,
        settings.persona.gentleText,
        (int v) => actions.updatePersona(settings.persona.copyWith(gentle: v)),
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
        (int v) => actions.updatePersona(settings.persona.copyWith(rational: v)),
      ),
      _slider(
        '亲昵感',
        settings.persona.intimacy,
        settings.persona.intimacyText,
        (int v) => actions.updatePersona(settings.persona.copyWith(intimacy: v)),
      ),
      const SizedBox(height: 8),
    ]);
  }

  Widget _slider(
    String label,
    int value,
    String description,
    ValueChanged<int> onChanged,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(label, style: const TextStyle(fontSize: 14)),
              const Spacer(),
              Text(
                '$value',
                style: const TextStyle(fontSize: 12, color: Colors.black54),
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
            style: const TextStyle(fontSize: 11, color: Colors.black45),
          ),
          const SizedBox(height: 4),
        ],
      ),
    );
  }

  Widget _modelCard(AppSettings settings, SettingsController actions) {
    final AsyncValue<String> keyState = ref.watch(apiKeyProvider);

    return _card(<Widget>[
      ListTile(
        title: const Text('模型服务商'),
        trailing: DropdownButton<LlmProvider>(
          value: settings.provider,
          underline: const SizedBox.shrink(),
          items: LlmProvider.values
              .map(
                (LlmProvider p) => DropdownMenuItem<LlmProvider>(
                  value: p,
                  child: Text(p.label, style: const TextStyle(fontSize: 13)),
                ),
              )
              .toList(),
          onChanged: (LlmProvider? value) {
            if (value != null) {
              actions.patch(provider: value, model: '');
              _model.clear();
              ref.invalidate(apiKeyProvider);
            }
          },
        ),
      ),
      const Divider(height: 1),
      _textRow(
        label: '模型名',
        controller: _model,
        onChanged: (String v) => actions.patch(model: v.trim()),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
        child: Text(
          '留空则用默认：${settings.provider.defaultModel}',
          style: const TextStyle(fontSize: 11, color: Colors.black38),
        ),
      ),
      const Divider(height: 1),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            TextField(
              controller: _apiKey,
              obscureText: true,
              decoration: InputDecoration(
                labelText: '${settings.provider.label} API Key',
                hintText: keyState.maybeWhen(
                  data: (String key) => key.isEmpty ? '还没有填写' : '已保存，重新填会覆盖',
                  orElse: () => 'sk-...',
                ),
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                FilledButton.tonal(
                  onPressed: () async {
                    await actions.saveApiKey(_apiKey.text);
                    _apiKey.clear();
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('已保存到钥匙串')),
                    );
                  },
                  child: const Text('保存 Key'),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Key 存在 iOS 钥匙串，不经过任何中间服务器。',
                    style: const TextStyle(fontSize: 11, color: Colors.black38),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ]);
  }

  Widget _voiceCard(AppSettings settings, SettingsController actions) {
    return _card(<Widget>[
      SwitchListTile(
        value: settings.autoSpeak,
        onChanged: (bool v) => actions.patch(autoSpeak: v),
        title: const Text('自动语音播报'),
      ),
      const Divider(height: 1),
      _slider(
        '语速',
        (settings.ttsRate * 100).round(),
        '默认 50，越小越慢',
        (int v) => actions.patch(ttsRate: v / 100),
      ),
      _slider(
        '音调',
        ((settings.ttsPitch - 0.5) * 66.6).round(),
        '默认偏中间，越高越软',
        (int v) => actions.patch(ttsPitch: 0.5 + v / 66.6),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Row(
          children: <Widget>[
            OutlinedButton(
              onPressed: () async {
                final TtsService tts = ref.read(ttsProvider);
                await tts.init(
                  rate: settings.ttsRate,
                  pitch: settings.ttsPitch,
                );
                await tts.speak(
                  '你好呀，我是${settings.aiName}，以后就由我陪着你。',
                  emotion: '温柔',
                  baseRate: settings.ttsRate,
                  basePitch: settings.ttsPitch,
                );
              },
              child: const Text('试听'),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                '当前使用 iPhone 系统中文音色。',
                style: const TextStyle(fontSize: 11, color: Colors.black38),
              ),
            ),
          ],
        ),
      ),
    ]);
  }

  Widget _dataCard() {
    return _card(<Widget>[
      ListTile(
        title: const Text('清空全部数据'),
        subtitle: const Text('删除所有对话、记忆和设置，无法恢复'),
        trailing: const Icon(Icons.delete_forever, color: Color(0xFFB3412F)),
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
    ]);
  }
}
