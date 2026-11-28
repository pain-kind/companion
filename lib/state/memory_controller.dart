import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/memory_item.dart';
import '../services/memory_service.dart';
import 'providers.dart';

class CompanionStats {
  const CompanionStats({
    required this.messages,
    required this.memories,
    required this.days,
  });

  final int messages;
  final int memories;
  final int days;
}

final FutureProvider<CompanionStats> statsProvider =
    FutureProvider<CompanionStats>((Ref ref) async {
  final MemoryService memory = ref.watch(memoryServiceProvider);
  final int messages = await memory.messageCount();
  final int days = await memory.activeDayCount();
  final List<MemoryItem> items = await memory.listMemories();
  return CompanionStats(
    messages: messages,
    memories: items.length,
    days: days,
  );
});

final FutureProvider<List<MemoryItem>> memoriesProvider =
    FutureProvider<List<MemoryItem>>((Ref ref) async {
  return ref.watch(memoryServiceProvider).listMemories();
});

/// 记忆的增删改，改完统一刷新列表
class MemoryActions {
  MemoryActions(this._ref);

  final Ref _ref;

  MemoryService get _memory => _ref.read(memoryServiceProvider);

  Future<void> add(String content, MemoryCategory category) async {
    await _memory.upsertMemory(content, category: category);
    _refresh();
  }

  Future<void> remove(String id) async {
    await _memory.deleteMemory(id);
    _refresh();
  }

  Future<void> update(MemoryItem item, String content, MemoryCategory category) async {
    await _memory.deleteMemory(item.id);
    await _memory.upsertMemory(content, category: category);
    _refresh();
  }

  void _refresh() {
    _ref.invalidate(memoriesProvider);
    _ref.invalidate(statsProvider);
  }
}

final Provider<MemoryActions> memoryActionsProvider =
    Provider<MemoryActions>((Ref ref) => MemoryActions(ref));
