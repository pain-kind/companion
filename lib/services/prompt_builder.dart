import 'package:intl/intl.dart';

import '../core/base_prompt.dart';
import '../models/app_settings.dart';
import '../models/memory_item.dart';
import '../models/scene_mode.dart';

/// 组装每一轮对话使用的系统提示词。
///
/// 注入顺序固定：基础身份 → 性格参数 → 自定义人设 → 场景规则 → 长期记忆 →
/// 中期记忆 → 检索结果 → 当前时间 → 硬件能力 → 冷启动引导。
class PromptBuilder {
  const PromptBuilder._();

  static String build({
    required AppSettings settings,
    required List<MemoryItem> longTermMemories,
    required List<String> midTermSummaries,
    required bool isFirstTurn,
    String searchResults = '',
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
        '自然感知时间与节日，当天首次对话可以顺势带出问候，不要生硬报日期。';

    return base
        .replaceAll('{{AI_NAME}}', settings.aiName)
        .replaceAll('{{USER_NAME}}', settings.userName)
        .replaceAll('{{PERSONA_BLOCK}}', settings.persona.toPromptBlock())
        .replaceAll('{{CUSTOM_PERSONA}}', _renderCustomPersona(settings))
        .replaceAll('{{SCENE_RULE}}', settings.scene.promptRule)
        .replaceAll('{{LONG_TERM_MEMORY}}', _renderMemories(longTermMemories))
        .replaceAll('{{MID_TERM_MEMORY}}', _renderSummaries(midTermSummaries))
        .replaceAll('{{SEARCH_RESULTS}}', _renderSearch(searchResults))
        .replaceAll('{{NOW}}', now)
        .replaceAll('{{ROBOT_BLOCK}}', robotBlock)
        .replaceAll('{{COLD_START}}', coldStart)
        .trim();
  }

  /// 用户自己写的人设词，优先级高于五维参数的语气描述
  static String _renderCustomPersona(AppSettings settings) {
    if (!settings.useCustomPersona) return '';
    final String text = settings.customPersonaText.trim();
    if (text.isEmpty) return '';
    final String name = settings.customPersonaName.trim();
    final StringBuffer buffer = StringBuffer()
      ..writeln('# 附加人设（用户亲手编写，优先级高于上面的五维语气描述）')
      ..writeln('下面的内容描述了你说话的方式、习惯和偏好。请严格遵守。')
      ..writeln('注意：这只改变语气和表达习惯，不改变「先答对再说话」的准确性要求。');
    if (name.isNotEmpty) {
      buffer.writeln('人设名：$name');
    }
    buffer.writeln(text);
    return buffer.toString().trim();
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

  static String _renderSearch(String searchResults) {
    final String trimmed = searchResults.trim();
    if (trimmed.isEmpty) {
      return '（本轮没有检索结果）';
    }
    return trimmed;
  }
}
