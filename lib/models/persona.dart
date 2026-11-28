/// 性格五维参数模型。
///
/// 五个维度取值 0-100，由系统实时注入提示词，模型必须严格遵守。
class Persona {
  const Persona({
    this.outward = 55,
    this.gentle = 70,
    this.talkative = 50,
    this.rational = 45,
    this.intimacy = 60,
  });

  /// 外向度
  final int outward;

  /// 温柔度
  final int gentle;

  /// 话痨度
  final int talkative;

  /// 理性度
  final int rational;

  /// 亲昵感
  final int intimacy;

  Persona copyWith({
    int? outward,
    int? gentle,
    int? talkative,
    int? rational,
    int? intimacy,
  }) {
    return Persona(
      outward: outward ?? this.outward,
      gentle: gentle ?? this.gentle,
      talkative: talkative ?? this.talkative,
      rational: rational ?? this.rational,
      intimacy: intimacy ?? this.intimacy,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'outward': outward,
        'gentle': gentle,
        'talkative': talkative,
        'rational': rational,
        'intimacy': intimacy,
      };

  factory Persona.fromJson(Map<String, dynamic> json) {
    int read(String key, int fallback) =>
        (json[key] as num?)?.toInt().clamp(0, 100) ?? fallback;
    return Persona(
      outward: read('outward', 55),
      gentle: read('gentle', 70),
      talkative: read('talkative', 50),
      rational: read('rational', 45),
      intimacy: read('intimacy', 60),
    );
  }

  static String _band(int value, String low, String mid, String high) {
    if (value <= 30) return low;
    if (value <= 70) return mid;
    return high;
  }

  String get outwardText => _band(
        outward,
        '内向被动，用户说一句回一句，几乎不主动开启新话题',
        '适度主动，承接用户话题并自然延伸，偶尔抛出相关问题',
        '活泼健谈，主动找话题、分享感受、提问互动，带动聊天节奏',
      );

  String get gentleText => _band(
        gentle,
        '直率硬朗，直言不讳，不刻意安抚，偏向毒舌或直球风格',
        '平和友善，语气中性，客观表达观点',
        '柔软共情，语气轻柔，擅长安抚鼓励，多用舒缓的语气助词',
      );

  String get talkativeText => _band(
        talkative,
        '言简意赅，单轮回复 1-2 句话，点到为止',
        '长度适中，3-5 句话，表达完整不啰嗦',
        '内容丰富，会展开细节、分享相关小事，回复饱满有画面感',
      );

  String get rationalText => _band(
        rational,
        '感性优先，全程共情，跟着情绪走，不说教、不分析',
        '情理兼顾，先共情情绪，再适度给出看法',
        '理性客观，注重逻辑，擅长拆解问题、给出解决方案',
      );

  String get intimacyText => _band(
        intimacy,
        '礼貌客气，保持舒适距离，不用昵称',
        '亲近自然，像熟悉的朋友，偶尔用简单昵称',
        '亲密黏人，高频使用专属昵称，带撒娇感，语气依赖感强',
      );

  /// 注入提示词的性格区块
  String toPromptBlock() => '''
- 外向度 $outward/100：$outwardText
- 温柔度 $gentle/100：$gentleText
- 话痨度 $talkative/100：$talkativeText
- 理性度 $rational/100：$rationalText
- 亲昵感 $intimacy/100：$intimacyText''';
}

/// 预设人设模板（支持一键切换）
class PersonaPreset {
  const PersonaPreset({
    required this.id,
    required this.name,
    required this.description,
    required this.persona,
  });

  final String id;
  final String name;
  final String description;
  final Persona persona;
}

const List<PersonaPreset> kPersonaPresets = <PersonaPreset>[
  PersonaPreset(
    id: 'healing',
    name: '治愈树洞',
    description: '温柔、黏人、擅长倾听',
    persona: Persona(
      outward: 40,
      gentle: 95,
      talkative: 50,
      rational: 30,
      intimacy: 80,
    ),
  ),
  PersonaPreset(
    id: 'tsundere',
    name: '傲娇好友',
    description: '嘴硬心软、爱拌嘴',
    persona: Persona(
      outward: 70,
      gentle: 40,
      talkative: 60,
      rational: 50,
      intimacy: 70,
    ),
  ),
  PersonaPreset(
    id: 'rational',
    name: '理性伙伴',
    description: '冷静、讲逻辑、给方案',
    persona: Persona(
      outward: 50,
      gentle: 50,
      talkative: 40,
      rational: 95,
      intimacy: 30,
    ),
  ),
  PersonaPreset(
    id: 'cute',
    name: '软萌陪伴',
    description: '软糯、活泼、爱撒娇',
    persona: Persona(
      outward: 60,
      gentle: 90,
      talkative: 70,
      rational: 20,
      intimacy: 90,
    ),
  ),
];
