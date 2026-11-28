import 'hardware_command.dart';

enum ChatRole { user, assistant }

/// 一条对话消息（短期记忆的基本单位，同时落库用于中期记忆整理）
class ChatMessage {
  ChatMessage({
    required this.id,
    required this.role,
    required this.text,
    this.emotion = '',
    this.hardwareCommands = const <HardwareCommand>[],
    required this.createdAt,
  });

  final String id;
  final ChatRole role;

  /// 用于语音播报与展示的正文（已剥离控制标签）
  final String text;

  /// 回复的情感标签，供 TTS 匹配音色与语速
  final String emotion;
  final List<HardwareCommand> hardwareCommands;
  final DateTime createdAt;

  bool get isUser => role == ChatRole.user;

  Map<String, Object?> toMap() => <String, Object?>{
        'id': id,
        'role': role.name,
        'text': text,
        'emotion': emotion,
        'hardware': hardwareCommands.map((HardwareCommand c) => c.raw).join('\n'),
        'created_at': createdAt.millisecondsSinceEpoch,
      };

  factory ChatMessage.fromMap(Map<String, Object?> map) {
    final String roleName = (map['role'] as String?) ?? 'assistant';
    final List<HardwareCommand> cmds = <HardwareCommand>[];
    final String rawHardware = (map['hardware'] as String?) ?? '';
    for (final String line in rawHardware.split('\n')) {
      final String trimmed = line.trim();
      if (trimmed.isEmpty) continue;
      // 存储格式统一为 <hardware_cmd:type:value>
      final RegExp re = RegExp(r'^<hardware_cmd:([^:<>]*):?([^<>]*)>$');
      final RegExpMatch? m = re.firstMatch(trimmed);
      if (m != null) {
        cmds.add(HardwareCommand(
          type: (m.group(1) ?? '').trim(),
          value: (m.group(2) ?? '').trim(),
        ));
      }
    }
    return ChatMessage(
      id: (map['id'] as String?) ?? '',
      role: roleName == 'user' ? ChatRole.user : ChatRole.assistant,
      text: (map['text'] as String?) ?? '',
      emotion: (map['emotion'] as String?) ?? '',
      hardwareCommands: cmds,
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (map['created_at'] as int?) ?? 0,
      ),
    );
  }
}
