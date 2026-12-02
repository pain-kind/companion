import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../models/app_settings.dart';
import '../models/chat_message.dart';
import '../models/hardware_command.dart';
import '../models/memory_item.dart';
import '../models/parsed_reply.dart';
import '../models/scene_mode.dart';
import '../services/asr_service.dart';
import '../services/llm_service.dart';
import '../services/memory_service.dart';
import '../services/prompt_builder.dart';
import '../services/response_parser.dart';
import '../services/storage_service.dart';
import '../services/tts_service.dart';
import 'device_controller.dart';
import 'providers.dart';
import 'settings_controller.dart';
import 'usage_controller.dart';

class ChatState {
  const ChatState({
    this.messages = const <ChatMessage>[],
    this.busy = false,
    this.recording = false,
    this.ready = false,
    this.error,
  });

  final List<ChatMessage> messages;
  final bool busy;
  final bool recording;
  final bool ready;
  final String? error;

  ChatState copyWith({
    List<ChatMessage>? messages,
    bool? busy,
    bool? recording,
    bool? ready,
    String? error,
    bool clearError = false,
  }) {
    return ChatState(
      messages: messages ?? this.messages,
      busy: busy ?? this.busy,
      recording: recording ?? this.recording,
      ready: ready ?? this.ready,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class ChatController extends StateNotifier<ChatState> {
  ChatController(this._ref) : super(const ChatState()) {
    _boot();
  }

  static const Uuid _uuid = Uuid();

  final Ref _ref;
  Timer? _proactiveTimer;
  String? _lastGreetingDay;

  MemoryService get _memory => _ref.read(memoryServiceProvider);
  TtsService get _tts => _ref.read(ttsProvider);
  AsrService get _asr => _ref.read(asrProvider);

  Future<void> _boot() async {
    try {
      await _ref.read(databaseServiceProvider).init();
      final List<ChatMessage> history = await _memory.recentMessages(limit: 24);
      if (!mounted) return;
      state = state.copyWith(messages: history, ready: true);
      await _tts.init(
        rate: _ref.read(settingsProvider).ttsRate,
        pitch: _ref.read(settingsProvider).ttsPitch,
      );
      _startProactiveLoop();
      unawaited(_rollupSummaries());
    } catch (error) {
      if (!mounted) return;
      state = state.copyWith(ready: true, error: '初始化失败：$error');
    }
  }

  // ---------------- 主动问候 ----------------

  void _startProactiveLoop() {
    _proactiveTimer?.cancel();
    _proactiveTimer = Timer.periodic(
      const Duration(minutes: 5),
      (_) => unawaited(_maybeGreet()),
    );
  }

  Future<void> _maybeGreet() async {
    final AppSettings settings = _ref.read(settingsProvider);
    if (!settings.proactiveEnabled || state.busy || !state.ready) return;

    final DateTime now = DateTime.now();
    final String today = todayKeyOf(now);
    if (_lastGreetingDay == today) return;

    final int hour = now.hour;
    final bool morning = hour >= 7 && hour < 9;
    final bool night = hour >= 22 && hour < 24;
    if (!morning && !night) return;

    final DateTime last = state.messages.isEmpty
        ? DateTime.now().subtract(const Duration(days: 1))
        : state.messages.last.createdAt;
    if (now.difference(last) < const Duration(hours: 2)) return;

    _lastGreetingDay = today;
    await triggerProactiveGreeting(
      hint: morning
          ? '（系统提示：现在是早上，请主动对用户说一句早安问候，可以结合最近的聊天内容，两句话以内，不要提到这是系统提示。）'
          : '（系统提示：现在是晚上，请主动对用户说一句温柔的晚安问候，语气放轻，两句话以内，不要提到这是系统提示。）',
    );
  }

  /// 手动触发一次「让 TA 先说一句」
  Future<void> triggerProactiveGreeting({String? hint}) async {
    if (state.busy) return;
    final int hour = DateTime.now().hour;
    await _generate(
      userText: hint ??
          '（系统提示：现在是 $hour 点，请你主动对用户说一句自然的话，贴合当前场景和人设，两句话以内，不要提到这是系统提示。）',
      showUserMessage: false,
    );
  }

  // ---------------- 发送 ----------------

  Future<void> sendText(String text) async {
    final String trimmed = text.trim();
    if (trimmed.isEmpty || state.busy) return;

    // 用户一开始说话，就打断当前播报
    await _tts.stop();

    final SceneMode? scene = detectSceneCommand(trimmed);
    if (scene != null) {
      await _ref.read(settingsProvider.notifier).switchScene(scene);
    }

    await _generate(userText: trimmed, showUserMessage: true);
  }

  Future<void> _generate({
    required String userText,
    required bool showUserMessage,
  }) async {
    final AppSettings settings = _ref.read(settingsProvider);
    final StorageService storage = StorageService.instance;

    final List<ChatMessage> history = List<ChatMessage>.from(state.messages);
    final bool isFirstTurn = !history.any((ChatMessage m) => m.isUser);

    // 1. 先落用户消息
    if (showUserMessage) {
      final ChatMessage userMessage = ChatMessage(
        id: _uuid.v4(),
        role: ChatRole.user,
        text: userText,
        createdAt: DateTime.now(),
      );
      state = state.copyWith(
        messages: <ChatMessage>[...state.messages, userMessage],
        busy: true,
        clearError: true,
      );
      await _memory.saveMessage(userMessage);
    } else {
      state = state.copyWith(busy: true, clearError: true);
    }

    try {
      // 2. 组装提示词
      // 长期记忆只取最近的 40 条：全量塞进提示词会让模型抓不住重点，还会挤占上下文
      final List<MemoryItem> memories = await _memory.listMemories(limit: 40);
      final List<String> summaries = await _memory.recentSummaries();
      final String systemPrompt = PromptBuilder.build(
        settings: settings,
        longTermMemories: memories,
        midTermSummaries: summaries,
        isFirstTurn: isFirstTurn,
      );

      // 3. 调模型
      final String apiKey = await storage.readApiKey(settings.provider);
      final LlmService llm = buildLlmService(
        provider: settings.provider,
        apiKey: apiKey,
        baseUrl: settings.effectiveBaseUrl,
      );
      final List<ChatMessage> recentHistory =
          history.length > 20 ? history.sublist(history.length - 20) : history;
      final LlmResult result = await llm.complete(
        systemPrompt: systemPrompt,
        history: recentHistory,
        userText: userText,
        model: settings.effectiveModel,
      );

      // 4. 记用量
      unawaited(
        _ref.read(usageServiceProvider).record(
              promptTokens: result.promptTokens,
              completionTokens: result.completionTokens,
            ),
      );

      // 5. 解析控制标签
      final ParsedReply reply = ResponseParser.parse(result.text);

      // 6. 更新记忆：先归档被纠正的旧内容，再写入新内容
      for (final String archived in reply.archivedMemories) {
        await _memory.archiveMemory(archived);
      }
      for (final String added in reply.memoryUpdates) {
        await _memory.upsertMemory(added);
      }

      // 7. 下发硬件指令（未连接设备时静默丢弃）
      if (settings.hasRobot && reply.hardwareCommands.isNotEmpty) {
        for (final HardwareCommand command in reply.hardwareCommands) {
          await _ref.read(deviceProvider.notifier).send(command);
        }
      }

      // 8. 落 AI 消息
      final String speech = reply.speech.trim().isEmpty ? '嗯……' : reply.speech;
      final ChatMessage assistantMessage = ChatMessage(
        id: _uuid.v4(),
        role: ChatRole.assistant,
        text: speech,
        emotion: reply.emotion,
        hardwareCommands: reply.hardwareCommands,
        createdAt: DateTime.now(),
      );
      if (!mounted) return;
      state = state.copyWith(
        messages: <ChatMessage>[...state.messages, assistantMessage],
        busy: false,
      );
      await _memory.saveMessage(assistantMessage);
      _ref.invalidate(usageProvider);

      // 9. 语音播报
      if (settings.autoSpeak) {
        // 识别和播报通常用同一个 Key，任意一个填了都能工作
        final String ttsKey = await StorageService.instance.readVoiceKey();
        await _tts.speak(
          TtsRequest(
            text: speech,
            emotion: reply.emotion,
            engine: settings.ttsEngine,
            baseUrl: settings.ttsBaseUrl,
            apiKey: ttsKey,
            model: settings.ttsModel,
            voice: settings.ttsVoice,
            rate: settings.ttsRate,
            pitch: settings.ttsPitch,
          ),
        );
        // 云端音色失败时不要静默降级，直接告诉用户原因
        final String? ttsError = _tts.lastError;
        if (ttsError != null && mounted) {
          state = state.copyWith(error: ttsError);
        }
      }
    } catch (error) {
      if (!mounted) return;
      state = state.copyWith(
        busy: false,
        error: error is LlmException ? error.message : '出错了：$error',
      );
    }
  }

  // ---------------- 录音 ----------------

  Future<void> startRecording() async {
    if (state.busy || state.recording) return;
    await _tts.stop();
    try {
      await _asr.start();
      state = state.copyWith(recording: true, clearError: true);
    } catch (error) {
      state = state.copyWith(recording: false, error: '$error');
    }
  }

  Future<void> stopRecordingAndSend() async {
    if (!state.recording) return;
    state = state.copyWith(recording: false, busy: true);
    try {
      final AppSettings settings = _ref.read(settingsProvider);
      final String apiKey = await StorageService.instance.readAsrKey();
      final String? text = await _asr.stopAndTranscribe(
        apiKey: apiKey,
        baseUrl: settings.asrBaseUrl,
        model: settings.asrModel,
      );
      if (!mounted) return;
      state = state.copyWith(busy: false);
      if (text != null && text.trim().isNotEmpty) {
        await _generate(userText: text.trim(), showUserMessage: true);
      } else if (text != null) {
        state = state.copyWith(error: '没听清，再说一次吧。');
      }
    } catch (error) {
      if (!mounted) return;
      state = state.copyWith(busy: false, error: '$error');
    }
  }

  Future<void> cancelRecording() async {
    if (!state.recording) return;
    await _asr.cancel();
    state = state.copyWith(recording: false);
  }

  Future<void> stopSpeaking() => _tts.stop();

  void clearError() {
    if (state.error != null) state = state.copyWith(clearError: true);
  }

  // ---------------- 中期记忆整理 ----------------

  Future<void> _rollupSummaries() async {
    try {
      final AppSettings settings = _ref.read(settingsProvider);
      final String apiKey = await StorageService.instance.readApiKey(
        settings.provider,
      );
      if (apiKey.isEmpty) return;
      final LlmService llm = buildLlmService(
        provider: settings.provider,
        apiKey: apiKey,
        baseUrl: settings.effectiveBaseUrl,
      );
      final List<String> pending = await _memory.daysMissingSummary();
      for (final String day in pending) {
        await _memory.summarizeDay(
          day,
          llm: llm,
          model: settings.effectiveModel,
        );
      }
    } catch (_) {
      // 摘要整理失败不影响正常聊天
    }
  }

  /// 进入某个场景模式的语音指令识别
  static SceneMode? detectSceneCommand(String text) {
    final String t = text.replaceAll(' ', '');
    if (t.contains('树洞模式') || t.contains('进入树洞')) return SceneMode.heart;
    if (t.contains('睡前模式') || t.contains('睡前陪伴')) return SceneMode.sleep;
    if (t.contains('陪读模式') || t.contains('专注模式') || t.contains('工作模式')) {
      return SceneMode.study;
    }
    if (t.contains('闲聊模式') || t.contains('退出模式') || t.contains('正常模式')) {
      return SceneMode.chat;
    }
    return null;
  }

  static String todayKeyOf(DateTime time) =>
      '${time.year}-${time.month.toString().padLeft(2, '0')}-${time.day.toString().padLeft(2, '0')}';

  @override
  void dispose() {
    _proactiveTimer?.cancel();
    super.dispose();
  }
}

final StateNotifierProvider<ChatController, ChatState> chatProvider =
    StateNotifierProvider<ChatController, ChatState>(
  (Ref ref) => ChatController(ref),
);
