/// 硬件指令模型。
///
/// 与提示词中的 `<hardware_cmd:类型:参数>` 规范一一对应，
/// 由程序解析后发送给实体机器人，指令本身不参与语音播报。
class HardwareCommand {
  const HardwareCommand({required this.type, required this.value});

  final String type;
  final String value;

  String get raw => '<hardware_cmd:$type:$value>';

  /// 支持的指令类型
  static const Map<String, String> supportedTypes = <String, String>{
    'action': '动作控制（点头 / 摇头 / 挥手 / 转圈）',
    'light': '灯光控制（暖光呼吸 / 粉色常亮 / 关闭）',
    'play': '播放控制（白噪音 / 停止播放）',
    'move': '移动控制（前进 / 后退，需移动底座）',
    'display': '表情显示（开心 / 困倦 / 倾听）',
    'status': '状态查询（电量 / 网络）',
  };

  /// 解析 `<hardware_cmd:类型:参数>` 指令正文（不含尖括号）
  static HardwareCommand parse(String body) {
    final int idx = body.indexOf(':');
    if (idx <= 0) {
      return HardwareCommand(type: body.trim(), value: '');
    }
    return HardwareCommand(
      type: body.substring(0, idx).trim(),
      value: body.substring(idx + 1).trim(),
    );
  }

  @override
  String toString() => raw;
}
