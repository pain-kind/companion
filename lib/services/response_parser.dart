import '../models/hardware_command.dart';
import '../models/parsed_reply.dart';

/// 解析模型输出中的控制标签。
///
/// 输出协议：
/// ```
/// <emotion:温柔>
/// 正文内容（用于 TTS）
/// <memory_update:要记住的内容>
/// <memory_archive:被纠正的旧内容>
/// <hardware_cmd:light:暖光柔和>
/// ```
class ResponseParser {
  const ResponseParser._();

  static final RegExp _tag = RegExp(
    r'<(emotion|memory_update|memory_archive|hardware_cmd|sensor)\s*:\s*([^<>]*)>',
    caseSensitive: false,
  );

  static ParsedReply parse(String raw) {
    final List<String> emotions = <String>[];
    final List<String> updates = <String>[];
    final List<String> archives = <String>[];
    final List<HardwareCommand> commands = <HardwareCommand>[];

    for (final RegExpMatch match in _tag.allMatches(raw)) {
      final String type = (match.group(1) ?? '').toLowerCase();
      final String body = (match.group(2) ?? '').trim();
      if (body.isEmpty) {
        continue;
      }
      switch (type) {
        case 'emotion':
          emotions.add(body);
          break;
        case 'memory_update':
          updates.add(body);
          break;
        case 'memory_archive':
          archives.add(body);
          break;
        case 'hardware_cmd':
          commands.add(HardwareCommand.parse(body));
          break;
        case 'sensor':
          // 传感器信号是系统输入，模型不应输出，忽略
          break;
      }
    }

    String speech = raw.replaceAll(_tag, '');
    // 清理残留的方括号标签和多余空行
    speech = speech.replaceAll(RegExp(r'^\s*[【\[]\s*'), '');
    speech = speech
        .replaceAll(RegExp(r'[ \t]+\n'), '\n')
        .replaceAll(RegExp(r'\n{3,}'), '\n\n')
        .trim();
    // 去掉模型偶尔加的引号包裹
    if (speech.length > 1 &&
        ((speech.startsWith('"') && speech.endsWith('"')) ||
            (speech.startsWith('“') && speech.endsWith('”')))) {
      speech = speech.substring(1, speech.length - 1).trim();
    }

    return ParsedReply(
      emotion: emotions.isNotEmpty ? emotions.first : '平静',
      speech: speech,
      memoryUpdates: updates,
      archivedMemories: archives,
      hardwareCommands: commands,
    );
  }

  /// 把情感标签映射到 TTS 参数倍率（speechRate 倍率, pitch 倍率）
  static (double, double) emotionProsody(String emotion) {
    final String e = emotion.trim();
    if (e.contains('温柔') || e.contains('安抚') || e.contains('轻柔')) {
      return (0.92, 0.96);
    }
    if (e.contains('开心') || e.contains('兴奋') || e.contains('活泼')) {
      return (1.08, 1.06);
    }
    if (e.contains('难过') || e.contains('低落') || e.contains('心疼')) {
      return (0.88, 0.94);
    }
    if (e.contains('撒娇') || e.contains('黏')) {
      return (0.95, 1.10);
    }
    if (e.contains('严肃') || e.contains('认真')) {
      return (1.0, 0.98);
    }
    return (1.0, 1.0);
  }
}
