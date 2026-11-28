import 'package:intl/intl.dart';

import '../core/base_prompt.dart';
import '../models/app_settings.dart';
import '../models/memory_item.dart';
import '../models/scene_mode.dart';

/// 组装每一轮对话使用的系统提示词。
///
/// 注入顺序固定：基础身份 → 性格参数 → 场景规则 → 长期记忆 → 中期记忆 →
/// 当前时间 → 硬件能力 → 冷启动引导。
class PromptBuilder {
  const PromptBuilder._();

  static String build({
    required AppSettings settings,
    required List<MemoryItem> longTermMemories,
    required List<String> midTermSummaries,
    required bool isFirstTurn,
  }) {
    final String base = settings.customBasePrompt.trim().isEmpty
        ? kBasePrompt
        : settings.customBasePrompt;

    final String robotBlock = settings.hasRobot
        ? '当前已连接实体机器人，可以正常输出硬件指令。'
        : '当前没有连接实体机器人，不要输出硬件指令。';

    final String coldStart = isFirstTurn ? kColdStartBlock : '';

    final String now =
        '现在是 ${DateFormat('yyyy年M月d日 EEEE HH:mm', 'zh').format(DateTime.now())}。'
        '请自然感知时间与节日，在当天首次对话时可以顺势带出问候，不要生硬地报日期。';

    return base
        .replaceAll('{{AI_NAME}}', settings.aiName)
        .replaceAll('{{USER_NAME}}', settings.userName)
        .replaceAll('{{PERSONA_BLOCK}}', settings.persona.toPromptBlock())
        .replaceAll('{{SCENE_RULE}}', settings.scene.promptRule)
        .replaceAll('{{LONG_TERM_MEMORY}}', _renderMemories(longTermMemories))
        .replaceAll('{{MID_TERM_MEMORY}}', _renderSummaries(midTermSummaries))
        .replaceAll('{{NOW}}', now)
        .replaceAll('{{ROBOT_BLOCK}}', robotBlock)
        .replaceAll('{{COLD_START}}', coldStart)
        .trim();
  }

  static String _renderMemories(List<MemoryItem> items) {
    if (items.isEmpty) {
      return '（暂时还没有长期记忆，随着聊天会逐步积累。不要编造。）';
    }
    final StringBuffer buffer = StringBuffer();
    for (final MemoryItem item in items) {
      buffer.writeln('- [${item.category.label}] ${item.content}');
    }
    return buffer.toString().trim();
  }

  static String _renderSummaries(List<String> summaries) {
    if (summaries.isEmpty) {
      return '（暂无中期记忆摘要）';
    }
    return summaries.map((String s) => '- $s').join('\n');
  }
}
