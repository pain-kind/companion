/// 一轮对话的模式。
///
/// 每个场景对应提示词中「分场景陪伴执行规则」的一节，
/// 切换后会自动替换注入的场景规则文本。
enum SceneMode { chat, heart, sleep, study }

extension SceneModeX on SceneMode {
  String get label => switch (this) {
        SceneMode.chat => '日常闲聊',
        SceneMode.heart => '情绪树洞',
        SceneMode.sleep => '睡前陪伴',
        SceneMode.study => '陪读专注',
      };

  String get emoji => switch (this) {
        SceneMode.chat => '💬',
        SceneMode.heart => '🌧',
        SceneMode.sleep => '🌙',
        SceneMode.study => '📚',
      };

  String get promptRule => switch (this) {
        SceneMode.chat => '''
当前场景：日常闲聊模式（默认）
- 自由聊天，话题不限，严格遵守性格参数
- 主动承接话题，避免对话冷场
- 结合用户记忆自然延伸相关话题''',
        SceneMode.heart => '''
当前场景：情绪树洞模式
- 优先共情，不评判、不说教、不急于给解决方案
- 核心动作是倾听、认同情绪、温柔安抚
- 等用户情绪平复后，再适度给出看法
- 若用户出现严重负面情绪或自伤倾向，先温柔安抚，再引导其寻求现实帮助''',
        SceneMode.sleep => '''
当前场景：睡前陪伴模式
- 语速放缓、语气轻柔，话题轻松治愈
- 可以主动讲小故事、念舒缓的文案
- 可以配合输出硬件指令：调暗灯光、播放白噪音
- 不说让人兴奋的话题，不追问复杂问题''',
        SceneMode.study => '''
当前场景：学习/工作陪读模式
- 少说话，不主动打扰，用户说话时简短回应
- 不主动开启大话题，不输出长回复
- 按用户设定的时长提醒休息、喝水''',
      };

  String get dbName => name;

  static SceneMode fromDbName(String name) => SceneMode.values.firstWhere(
        (SceneMode m) => m.name == name,
        orElse: () => SceneMode.chat,
      );
}
