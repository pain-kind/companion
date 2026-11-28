import 'hardware_command.dart';

/// 模型原始输出被解析后的结构
class ParsedReply {
  const ParsedReply({
    required this.emotion,
    required this.speech,
    this.memoryUpdates = const <String>[],
    this.archivedMemories = const <String>[],
    this.hardwareCommands = const <HardwareCommand>[],
  });

  /// 情感标签，用于 TTS 选配音色与语速
  final String emotion;

  /// 用于语音播报的正文
  final String speech;

  /// 需要写入长期记忆的内容
  final List<String> memoryUpdates;

  /// 被用户纠正、需要归档的旧记忆
  final List<String> archivedMemories;

  /// 需要下发给实体机器人的指令
  final List<HardwareCommand> hardwareCommands;

  bool get isEmpty => speech.trim().isEmpty;
}
