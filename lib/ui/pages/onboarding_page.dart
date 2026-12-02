import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/app_settings.dart';
import '../../models/persona.dart';
import '../../state/settings_controller.dart';

class OnboardingPage extends ConsumerStatefulWidget {
  const OnboardingPage({super.key});

  @override
  ConsumerState<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends ConsumerState<OnboardingPage> {
  final PageController _controller = PageController();
  final TextEditingController _aiName = TextEditingController(text: '小暖');
  final TextEditingController _userName = TextEditingController();
  final TextEditingController _apiKey = TextEditingController();

  int _page = 0;
  String _presetId = 'healing';
  bool _saving = false;

  @override
  void dispose() {
    _controller.dispose();
    _aiName.dispose();
    _userName.dispose();
    _apiKey.dispose();
    super.dispose();
  }

  void _next() {
    if (_page < 2) {
      _controller.nextPage(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOut,
      );
    } else {
      _finish();
    }
  }

  Future<void> _finish() async {
    setState(() => _saving = true);
    final SettingsController settings = ref.read(settingsProvider.notifier);
    final PersonaPreset preset = kPersonaPresets.firstWhere(
      (PersonaPreset p) => p.id == _presetId,
      orElse: () => kPersonaPresets.first,
    );

    await settings.patch(
      aiName: _aiName.text.trim().isEmpty ? '小暖' : _aiName.text.trim(),
      userName: _userName.text.trim().isEmpty ? '你' : _userName.text.trim(),
      persona: preset.persona,
      presetId: preset.id,
    );
    if (_apiKey.text.trim().isNotEmpty) {
      await settings.saveApiKey(_apiKey.text.trim());
    }
    await settings.patch(onboardingDone: true);
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final AppSettings settings = ref.watch(settingsProvider);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Expanded(
              child: PageView(
                controller: _controller,
                physics: const NeverScrollableScrollPhysics(),
                onPageChanged: (int index) => setState(() => _page = index),
                children: <Widget>[
                  _welcomePage(),
                  _personaPage(),
                  _keyPage(settings),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
              child: Row(
                children: <Widget>[
                  if (_page > 0)
                    TextButton(
                      onPressed: () => _controller.previousPage(
                        duration: const Duration(milliseconds: 260),
                        curve: Curves.easeOut,
                      ),
                      child: const Text('上一步'),
                    ),
                  const Spacer(),
                  FilledButton(
                    onPressed: _saving ? null : _next,
                    child: Text(
                      _page == 2 ? (_saving ? '准备中…' : '开始陪伴') : '下一步',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _welcomePage() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Spacer(),
          const Text('👋', style: TextStyle(fontSize: 44)),
          const SizedBox(height: 12),
          Text(
            '先认识一下吧',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Text(
            '这是一款只装在你手机里、只服务你一个人的语音陪伴。先给 TA 起个名字。',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 28),
          TextField(
            controller: _aiName,
            decoration: const InputDecoration(
              labelText: 'TA 叫什么',
              hintText: '比如：小暖、阿离、团子',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _userName,
            decoration: const InputDecoration(
              labelText: 'TA 该怎么称呼你',
              hintText: '比如：小鱼、老板、哥哥',
              border: OutlineInputBorder(),
            ),
          ),
          const Spacer(flex: 2),
        ],
      ),
    );
  }

  Widget _personaPage() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const SizedBox(height: 24),
          Text('TA 的性格', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 8),
          const Text('先选一个模板，之后在设置里可以随时微调五个维度。'),
          const SizedBox(height: 20),
          Expanded(
            child: ListView.separated(
              itemCount: kPersonaPresets.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (BuildContext context, int index) {
                final PersonaPreset preset = kPersonaPresets[index];
                final bool selected = preset.id == _presetId;
                return InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => setState(() => _presetId = preset.id),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: selected
                          ? Theme.of(context).colorScheme.primaryContainer
                          : Theme.of(context).colorScheme.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: selected
                            ? Theme.of(context).colorScheme.primary
                            : Theme.of(context).colorScheme.outlineVariant,
                        width: selected ? 1.6 : 1,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Text(
                              preset.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 16,
                              ),
                            ),
                            const SizedBox(width: 8),
                            if (selected)
                              Icon(
                                Icons.check_circle,
                                size: 16,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          preset.description,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '外向 ${preset.persona.outward} · 温柔 ${preset.persona.gentle} · '
                          '话痨 ${preset.persona.talkative} · 理性 ${preset.persona.rational} · '
                          '亲昵 ${preset.persona.intimacy}',
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: Colors.black54),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _keyPage(AppSettings settings) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const SizedBox(height: 24),
          Text('接上大脑', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text(
            '当前用 ${settings.provider.label}。Key 只存在你手机的钥匙串里，不上传任何服务器。',
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _apiKey,
            obscureText: true,
            decoration: InputDecoration(
              labelText: '${settings.provider.label} API Key',
              hintText: 'sk-...',
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            '先跳过也行，之后在「设置 → 模型」里补。没填 Key 时聊不起来。',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const Spacer(),
          Text(
            '语音播报默认使用 iPhone 系统中文音色，离线可用。'
            '想换成豆包那种音色，后续在设置里接入云端 TTS 即可。',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const Spacer(),
        ],
      ),
    );
  }
}
