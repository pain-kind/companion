import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/app_settings.dart';
import '../../models/chat_message.dart';
import '../../models/scene_mode.dart';
import '../../state/chat_controller.dart';
import '../../state/settings_controller.dart';
import '../widgets/message_bubble.dart';

class ChatPage extends ConsumerStatefulWidget {
  const ChatPage({super.key});

  @override
  ConsumerState<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends ConsumerState<ChatPage> {
  final TextEditingController _text = TextEditingController();
  final ScrollController _scroll = ScrollController();

  @override
  void dispose() {
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent + 120,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _send() async {
    final String text = _text.text.trim();
    if (text.isEmpty) return;
    _text.clear();
    await ref.read(chatProvider.notifier).sendText(text);
    _scrollToBottom();
  }

  @override
  Widget build(BuildContext context) {
    final ChatState state = ref.watch(chatProvider);
    final AppSettings settings = ref.watch(settingsProvider);
    final ColorScheme scheme = Theme.of(context).colorScheme;

    ref.listen<ChatState>(chatProvider, (ChatState? prev, ChatState next) {
      if (prev == null) return;
      if (prev.messages.length != next.messages.length) {
        _scrollToBottom();
      }
    });

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(settings.aiName, style: const TextStyle(fontSize: 17)),
            Text(
              '${settings.scene.emoji} ${settings.scene.label}',
              style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
            ),
          ],
        ),
        actions: <Widget>[
          PopupMenuButton<SceneMode>(
            icon: const Icon(Icons.tune),
            tooltip: '切换场景',
            onSelected: (SceneMode scene) =>
                ref.read(settingsProvider.notifier).switchScene(scene),
            itemBuilder: (BuildContext context) => <PopupMenuEntry<SceneMode>>[
              ...SceneMode.values.map(
                (SceneMode s) => PopupMenuItem<SceneMode>(
                  value: s,
                  child: Text('${s.emoji}  ${s.label}'),
                ),
              ),
            ],
          ),
          IconButton(
            tooltip: '让 TA 先说一句',
            icon: const Icon(Icons.waving_hand_outlined),
            onPressed: () =>
                ref.read(chatProvider.notifier).triggerProactiveGreeting(),
          ),
          IconButton(
            tooltip: '停止播报',
            icon: const Icon(Icons.volume_off),
            onPressed: () => ref.read(chatProvider.notifier).stopSpeaking(),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: <Widget>[
            if (state.error != null) _errorBanner(state.error!),
            Expanded(
              child: state.messages.isEmpty
                  ? _emptyState(settings)
                  : ListView.builder(
                      controller: _scroll,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      itemCount: state.messages.length,
                      itemBuilder: (BuildContext context, int index) {
                        final ChatMessage message = state.messages[index];
                        return MessageBubble(
                          message: message,
                          onLongPress: () {
                            Clipboard.setData(
                              ClipboardData(text: message.text),
                            );
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('已复制这句话'),
                                duration: Duration(seconds: 1),
                              ),
                            );
                          },
                        );
                      },
                    ),
            ),
            if (state.recording) _recordingBanner(),
            if (state.busy) const LinearProgressIndicator(minHeight: 2),
            _composer(state),
          ],
        ),
      ),
    );
  }

  Widget _emptyState(AppSettings settings) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Text('🌤', style: TextStyle(fontSize: 40)),
            const SizedBox(height: 12),
            Text(
              '和 ${settings.aiName} 说点什么吧',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              '按下面的麦克风说话，或者直接打字。\n问知识、问怎么做、让 TA 帮忙都可以。',
              style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _errorBanner(String message) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      color: scheme.errorContainer,
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
      child: Row(
        children: <Widget>[
          Icon(Icons.error_outline, size: 18, color: scheme.onErrorContainer),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(fontSize: 12.5, color: scheme.onErrorContainer),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close, size: 16),
            onPressed: () => ref.read(chatProvider.notifier).clearError(),
          ),
        ],
      ),
    );
  }

  Widget _recordingBanner() {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      color: scheme.primaryContainer,
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Icon(Icons.mic, size: 16, color: scheme.onPrimaryContainer),
          const SizedBox(width: 6),
          Text(
            '正在听… 再点一次麦克风发送',
            style: TextStyle(fontSize: 12.5, color: scheme.onPrimaryContainer),
          ),
        ],
      ),
    );
  }

  Widget _composer(ChatState state) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      child: Row(
        children: <Widget>[
          IconButton.filledTonal(
            iconSize: 26,
            onPressed: state.busy
                ? null
                : () {
                    if (state.recording) {
                      ref.read(chatProvider.notifier).stopRecordingAndSend();
                    } else {
                      ref.read(chatProvider.notifier).startRecording();
                    }
                  },
            icon: Icon(state.recording ? Icons.stop : Icons.mic),
            style: IconButton.styleFrom(
              backgroundColor:
                  state.recording ? scheme.error : scheme.secondaryContainer,
              foregroundColor: state.recording
                  ? scheme.onError
                  : scheme.onSecondaryContainer,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _text,
              minLines: 1,
              maxLines: 4,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _send(),
              decoration: InputDecoration(
                hintText: '说点什么…',
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                filled: true,
                fillColor: scheme.surfaceContainerHigh,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(22),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filled(
            onPressed: state.busy ? null : _send,
            icon: const Icon(Icons.send_rounded),
          ),
        ],
      ),
    );
  }
}
