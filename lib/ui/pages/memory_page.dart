import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/memory_item.dart';
import '../../state/memory_controller.dart';

class MemoryPage extends ConsumerStatefulWidget {
  const MemoryPage({super.key});

  @override
  ConsumerState<MemoryPage> createState() => _MemoryPageState();
}

class _MemoryPageState extends ConsumerState<MemoryPage> {
  MemoryCategory? _filter;

  @override
  Widget build(BuildContext context) {
    final AsyncValue<List<MemoryItem>> asyncMemories =
        ref.watch(memoriesProvider);
    final AsyncValue<CompanionStats> asyncStats = ref.watch(statsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('记忆')),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showEditor(),
        child: const Icon(Icons.add),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(memoriesProvider);
          ref.invalidate(statsProvider);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
          children: <Widget>[
            asyncStats.when(
              data: (CompanionStats stats) => _statsCard(stats),
              loading: () => const SizedBox(height: 84),
              error: (Object error, StackTrace stack) =>
                  Text('统计读取失败：$error'),
            ),
            const SizedBox(height: 16),
            _filterRow(),
            const SizedBox(height: 8),
            asyncMemories.when(
              data: (List<MemoryItem> items) {
                final List<MemoryItem> filtered = _filter == null
                    ? items
                    : items
                        .where((MemoryItem i) => i.category == _filter)
                        .toList();
                if (filtered.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.only(top: 48),
                    child: Center(
                      child: Text(
                        '这里还是空的。\n聊着聊着，TA 会自己记住你说过的事。',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  );
                }
                return Column(
                  children: filtered
                      .map((MemoryItem item) => _memoryCard(item))
                      .toList(),
                );
              },
              loading: () => const Padding(
                padding: EdgeInsets.only(top: 48),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (Object error, StackTrace stack) => Text('读取失败：$error'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statsCard(CompanionStats stats) {
    Widget cell(String value, String label) {
      return Expanded(
        child: Column(
          children: <Widget>[
            Text(
              value,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 2),
            Text(label, style: const TextStyle(fontSize: 11.5)),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: <Color>[
            Theme.of(context).colorScheme.primaryContainer,
            Theme.of(context).colorScheme.secondaryContainer,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: <Widget>[
          cell('${stats.days}', '陪伴天数'),
          cell('${stats.messages}', '聊过的话'),
          cell('${stats.memories}', '记住的事'),
        ],
      ),
    );
  }

  Widget _filterRow() {
    return SizedBox(
      height: 36,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: <Widget>[
          _chip('全部', _filter == null, () => setState(() => _filter = null)),
          ...MemoryCategory.values.map(
            (MemoryCategory c) => _chip(
              '${c.emoji} ${c.label}',
              _filter == c,
              () => setState(() => _filter = c),
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label, style: const TextStyle(fontSize: 12.5)),
        selected: selected,
        onSelected: (_) => onTap(),
      ),
    );
  }

  Widget _memoryCard(MemoryItem item) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        leading: Text(item.category.emoji, style: const TextStyle(fontSize: 18)),
        title: Text(item.content, style: const TextStyle(fontSize: 14)),
        subtitle: Text(
          item.category.label,
          style: const TextStyle(fontSize: 11),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            IconButton(
              icon: const Icon(Icons.edit_outlined, size: 18),
              onPressed: () => _showEditor(item: item),
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline, size: 18),
              onPressed: () async {
                await ref
                    .read(memoryActionsProvider)
                    .remove(item.id);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showEditor({MemoryItem? item}) async {
    final TextEditingController controller =
        TextEditingController(text: item?.content ?? '');
    MemoryCategory category = item?.category ?? MemoryCategory.basic;

    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setDialogState) {
            return AlertDialog(
              title: Text(item == null ? '新增记忆' : '修改记忆'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  TextField(
                    controller: controller,
                    autofocus: true,
                    maxLines: 3,
                    minLines: 1,
                    decoration: const InputDecoration(
                      hintText: '比如：喜欢下雨天，讨厌香菜',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<MemoryCategory>(
                    initialValue: category,
                    decoration: const InputDecoration(
                      labelText: '分类',
                      border: OutlineInputBorder(),
                    ),
                    items: MemoryCategory.values
                        .map(
                          (MemoryCategory c) => DropdownMenuItem<MemoryCategory>(
                            value: c,
                            child: Text('${c.emoji} ${c.label}'),
                          ),
                        )
                        .toList(),
                    onChanged: (MemoryCategory? value) {
                      if (value != null) {
                        setDialogState(() => category = value);
                      }
                    },
                  ),
                ],
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('取消'),
                ),
                FilledButton(
                  onPressed: () async {
                    final String content = controller.text.trim();
                    if (content.isEmpty) return;
                    final MemoryActions actions =
                        ref.read(memoryActionsProvider);
                    if (item == null) {
                      await actions.add(content, category);
                    } else {
                      await actions.update(item, content, category);
                    }
                    if (dialogContext.mounted) Navigator.pop(dialogContext);
                  },
                  child: const Text('保存'),
                ),
              ],
            );
          },
        );
      },
    );
    controller.dispose();
  }
}
