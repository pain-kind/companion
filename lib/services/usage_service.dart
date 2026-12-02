import 'package:intl/intl.dart';

import 'storage_service.dart';

/// 软件内的用量统计（token 与请求次数），数据只存在本机
class UsageStats {
  const UsageStats({
    this.totalPromptTokens = 0,
    this.totalCompletionTokens = 0,
    this.totalRequests = 0,
    this.todayPromptTokens = 0,
    this.todayCompletionTokens = 0,
    this.todayRequests = 0,
  });

  final int totalPromptTokens;
  final int totalCompletionTokens;
  final int totalRequests;
  final int todayPromptTokens;
  final int todayCompletionTokens;
  final int todayRequests;

  int get totalTokens => totalPromptTokens + totalCompletionTokens;
  int get todayTokens => todayPromptTokens + todayCompletionTokens;
}

class UsageService {
  UsageService(this._storage);

  final StorageService _storage;
  static final DateFormat _day = DateFormat('yyyy-MM-dd');

  String _dayKey(String prefix) => '${prefix}_${_day.format(DateTime.now())}';

  UsageStats load() {
    final Map<String, int> raw = _storage.loadUsage();
    int read(String key) => raw[key] ?? 0;
    return UsageStats(
      totalPromptTokens: read('total_prompt'),
      totalCompletionTokens: read('total_completion'),
      totalRequests: read('total_requests'),
      todayPromptTokens: read(_dayKey('d_prompt')),
      todayCompletionTokens: read(_dayKey('d_completion')),
      todayRequests: read(_dayKey('d_requests')),
    );
  }

  Future<void> record({
    required int promptTokens,
    required int completionTokens,
  }) async {
    if (promptTokens == 0 && completionTokens == 0) return;
    final Map<String, int> raw = _storage.loadUsage();
    void bump(String key, int delta) {
      raw[key] = (raw[key] ?? 0) + delta;
    }

    bump('total_prompt', promptTokens);
    bump('total_completion', completionTokens);
    bump('total_requests', 1);
    bump(_dayKey('d_prompt'), promptTokens);
    bump(_dayKey('d_completion'), completionTokens);
    bump(_dayKey('d_requests'), 1);
    await _storage.saveUsage(raw);
  }

  Future<void> reset() async {
    await _storage.saveUsage(<String, int>{});
  }
}
