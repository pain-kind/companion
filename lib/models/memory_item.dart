/// 长期记忆条目
enum MemoryCategory { basic, preference, importantDate, topic, other }

extension MemoryCategoryX on MemoryCategory {
  String get label => switch (this) {
        MemoryCategory.basic => '基本信息',
        MemoryCategory.preference => '喜好禁忌',
        MemoryCategory.importantDate => '重要日期',
        MemoryCategory.topic => '心事困扰',
        MemoryCategory.other => '其他',
      };

  String get emoji => switch (this) {
        MemoryCategory.basic => '👤',
        MemoryCategory.preference => '❤️',
        MemoryCategory.importantDate => '📅',
        MemoryCategory.topic => '💭',
        MemoryCategory.other => '📌',
      };

  static MemoryCategory fromDbName(String? name) {
    for (final MemoryCategory c in MemoryCategory.values) {
      if (c.name == name) return c;
    }
    return MemoryCategory.other;
  }
}

class MemoryItem {
  const MemoryItem({
    required this.id,
    required this.category,
    required this.content,
    required this.updatedAt,
    this.archived = false,
  });

  final String id;
  final MemoryCategory category;
  final String content;
  final DateTime updatedAt;

  /// 被用户纠正过的旧记忆，只归档不参与提示词注入
  final bool archived;

  Map<String, Object?> toMap() => <String, Object?>{
        'id': id,
        'category': category.name,
        'content': content,
        'updated_at': updatedAt.millisecondsSinceEpoch,
        'archived': archived ? 1 : 0,
      };

  factory MemoryItem.fromMap(Map<String, Object?> map) => MemoryItem(
        id: (map['id'] as String?) ?? '',
        category: MemoryCategoryX.fromDbName(map['category'] as String?),
        content: (map['content'] as String?) ?? '',
        updatedAt: DateTime.fromMillisecondsSinceEpoch(
          (map['updated_at'] as int?) ?? 0,
        ),
        archived: ((map['archived'] as int?) ?? 0) == 1,
      );
}
