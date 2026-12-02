import 'package:intl/intl.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../models/chat_message.dart';
import '../models/memory_item.dart';
import 'database_service.dart';
import 'llm_service.dart';

/// 三级记忆的实现：
/// - 短期：内存中的会话上下文（由 ChatController 持有）
/// - 中期：summaries 表里近 7 天的摘要
/// - 长期：memories 表里的用户画像条目
class MemoryService {
  MemoryService(this._dbService);

  final DatabaseService _dbService;

  static const Uuid _uuid = Uuid();
  static final DateFormat _dayFormat = DateFormat('yyyy-MM-dd');

  String dayKey(DateTime time) => _dayFormat.format(time);

  // ---------------- 短期 / 消息 ----------------

  Future<void> saveMessage(ChatMessage message) async {
    final Database db = await _dbService.db;
    await db.insert(
      'messages',
      message.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<ChatMessage>> recentMessages({int limit = 24}) async {
    final Database db = await _dbService.db;
    final List<Map<String, Object?>> rows = await db.query(
      'messages',
      orderBy: 'created_at DESC',
      limit: limit,
    );
    return rows
        .map(ChatMessage.fromMap)
        .toList()
        .reversed
        .toList(growable: false);
  }

  Future<int> messageCount() async {
    final Database db = await _dbService.db;
    final List<Map<String, Object?>> rows =
        await db.rawQuery('SELECT COUNT(*) AS c FROM messages');
    return (rows.first['c'] as int?) ?? 0;
  }

  /// 有对话的天数，用于「陪伴天数」统计
  Future<int> activeDayCount() async {
    final Database db = await _dbService.db;
    final List<Map<String, Object?>> rows = await db.rawQuery(
      "SELECT COUNT(DISTINCT strftime('%Y-%m-%d', created_at / 1000, 'unixepoch', 'localtime')) AS c FROM messages",
    );
    return (rows.first['c'] as int?) ?? 0;
  }

  // ---------------- 长期记忆 ----------------

  Future<List<MemoryItem>> listMemories({
    bool includeArchived = false,
    int limit = 200,
  }) async {
    final Database db = await _dbService.db;
    final List<Map<String, Object?>> rows = await db.query(
      'memories',
      where: includeArchived ? null : 'archived = 0',
      orderBy: 'updated_at DESC',
      limit: limit,
    );
    return rows.map(MemoryItem.fromMap).toList(growable: false);
  }

  /// 新增记忆；内容重复则跳过，返回是否真的写入
  Future<bool> upsertMemory(
    String content, {
    MemoryCategory? category,
  }) async {
    final String trimmed = content.trim();
    if (trimmed.isEmpty) return false;

    final Database db = await _dbService.db;
    final String normalized = _normalize(trimmed);

    final List<Map<String, Object?>> existing = await db.query(
      'memories',
      columns: <String>['id', 'content', 'category'],
      where: 'archived = 0',
      limit: 500,
    );
    for (final Map<String, Object?> row in existing) {
      final String oldContent = (row['content'] as String?) ?? '';
      if (_normalize(oldContent) == normalized) {
        return false;
      }
    }

    await db.insert('memories', <String, Object?>{
      'id': _uuid.v4(),
      'category': (category ?? MemoryHeuristics.guess(trimmed)).name,
      'content': trimmed,
      'updated_at': DateTime.now().millisecondsSinceEpoch,
      'archived': 0,
    });
    return true;
  }

  /// 用户纠正时把旧记忆归档（不删除，便于回溯）
  Future<void> archiveMemory(String content) async {
    final Database db = await _dbService.db;
    final String normalized = _normalize(content);
    final List<Map<String, Object?>> rows = await db.query(
      'memories',
      where: 'archived = 0',
    );
    for (final Map<String, Object?> row in rows) {
      final String oldContent = (row['content'] as String?) ?? '';
      final bool same = _normalize(oldContent) == normalized;
      final bool overlapping = normalized.length > 3 &&
          oldContent.isNotEmpty &&
          (normalized.contains(_normalize(oldContent)) ||
              _normalize(oldContent).contains(normalized));
      if (same || overlapping) {
        await db.update(
          'memories',
          <String, Object?>{'archived': 1},
          where: 'id = ?',
          whereArgs: <Object?>[row['id']],
        );
      }
    }
  }

  Future<void> deleteMemory(String id) async {
    final Database db = await _dbService.db;
    await db.delete('memories', where: 'id = ?', whereArgs: <Object?>[id]);
  }

  // ---------------- 中期记忆（摘要） ----------------

  Future<List<String>> recentSummaries({int days = 7}) async {
    final Database db = await _dbService.db;
    final String since = _dayFormat.format(
      DateTime.now().subtract(Duration(days: days)),
    );
    final List<Map<String, Object?>> rows = await db.query(
      'summaries',
      where: 'day >= ?',
      whereArgs: <Object?>[since],
      orderBy: 'day ASC',
    );
    return rows
        .map((Map<String, Object?> r) => (r['text'] as String?) ?? '')
        .where((String s) => s.isNotEmpty)
        .toList(growable: false);
  }

  Future<void> saveSummary(String dayKeyValue, String text) async {
    final Database db = await _dbService.db;
    await db.insert(
      'summaries',
      <String, Object?>{'day': dayKeyValue, 'text': text},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// 找出有对话但还没生成摘要的历史日期（不含今天）
  Future<List<String>> daysMissingSummary({int maxDays = 3}) async {
    final Database db = await _dbService.db;
    final String today = _dayFormat.format(DateTime.now());
    final List<Map<String, Object?>> rows = await db.rawQuery(
      "SELECT d FROM ("
      "  SELECT DISTINCT strftime('%Y-%m-%d', created_at / 1000, 'unixepoch', 'localtime') AS d"
      '  FROM messages'
      ') WHERE d IS NOT NULL AND d < ? ORDER BY d DESC LIMIT ?',
      <Object?>[today, maxDays],
    );
    final List<String> result = <String>[];
    for (final Map<String, Object?> row in rows) {
      final String? day = row['d'] as String?;
      if (day == null) continue;
      final List<Map<String, Object?>> exists = await db.query(
        'summaries',
        where: 'day = ?',
        whereArgs: <Object?>[day],
        limit: 1,
      );
      if (exists.isEmpty) result.add(day);
    }
    return result;
  }

  Future<List<ChatMessage>> messagesOfDay(String dayKeyValue) async {
    final Database db = await _dbService.db;
    final List<Map<String, Object?>> rows = await db.rawQuery(
      "SELECT * FROM messages "
      "WHERE strftime('%Y-%m-%d', created_at / 1000, 'unixepoch', 'localtime') = ? "
      'ORDER BY created_at ASC',
      <Object?>[dayKeyValue],
    );
    return rows.map(ChatMessage.fromMap).toList(growable: false);
  }

  /// 用 LLM 把某一天压缩成一句摘要，写入中期记忆
  Future<String?> summarizeDay(
    String dayKeyValue, {
    required LlmService llm,
    required String model,
  }) async {
    final List<ChatMessage> messages = await messagesOfDay(dayKeyValue);
    if (messages.length < 4) return null;

    final StringBuffer transcript = StringBuffer();
    for (final ChatMessage m in messages) {
      transcript.writeln('${m.isUser ? '用户' : 'AI'}：${m.text}');
    }

    final LlmResult result = await llm.complete(
      systemPrompt: '你是对话摘要助手。把一天的聊天压缩成不超过 120 字的摘要，'
          '保留用户提到的事实、情绪和待办，不要评论，不要输出标签。只输出摘要正文。',
      history: const <ChatMessage>[],
      userText: transcript.toString(),
      model: model,
    );
    final String summary = result.text.trim();
    if (summary.isEmpty) return null;
    await saveSummary(dayKeyValue, summary);
    return summary;
  }

  static String _normalize(String value) =>
      value.replaceAll(RegExp(r'[\s，。、,.!！?？;；:：]'), '').toLowerCase();
}

/// 根据内容猜一个记忆分类，避免所有记忆都堆在「其他」
class MemoryHeuristics {
  const MemoryHeuristics._();

  static MemoryCategory guess(String content) {
    bool has(List<String> keys) => keys.any(content.contains);

    if (has(<String>['生日', '纪念日', '周年', '结婚', '考试', '面试', '医院', '约好'])) {
      return MemoryCategory.importantDate;
    }
    if (has(<String>['喜欢', '爱吃', '讨厌', '不吃', '过敏', '爱好', '最爱', '害怕', '忌讳'])) {
      return MemoryCategory.preference;
    }
    if (has(<String>['烦', '难过', '压力', '焦虑', '失眠', '担心', '哭', '心结', '吵架'])) {
      return MemoryCategory.topic;
    }
    if (has(<String>['叫', '名字', '职业', '上班', '上学', '住', '岁', '家里', '同事', '朋友'])) {
      return MemoryCategory.basic;
    }
    return MemoryCategory.other;
  }
}
