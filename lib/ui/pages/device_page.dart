import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/hardware_command.dart';
import '../../services/device_service.dart';
import '../../state/device_controller.dart';

class DevicePage extends ConsumerWidget {
  const DevicePage({super.key});

  static const List<List<String>> _quickCommands = <List<String>>[
    <String>['action', '点头'],
    <String>['action', '摇头'],
    <String>['action', '挥手'],
    <String>['light', '暖光呼吸'],
    <String>['light', '粉色常亮'],
    <String>['light', '关闭'],
    <String>['play', '雨声白噪音'],
    <String>['play', '停止播放'],
    <String>['display', '开心'],
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DeviceState state = ref.watch(deviceProvider);
    final DeviceController actions = ref.read(deviceProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('设备')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: <Color>[
                  Theme.of(context).colorScheme.tertiaryContainer,
                  Theme.of(context).colorScheme.surfaceContainerHigh,
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(
                      state.connected ? Icons.link : Icons.link_off,
                      size: 20,
                      color: state.connected
                          ? const Color(0xFF4B7A62)
                          : Colors.black45,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      state.connected ? '模拟设备已连接' : '未连接',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  '现在跑的是模拟通道：指令只记录在下方日志里，等你接上实体机器人再换成真实链路。',
                  style: TextStyle(fontSize: 11.5, color: Colors.black54),
                ),
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    FilledButton.tonal(
                      onPressed: state.busy
                          ? null
                          : () => state.connected
                              ? actions.disconnect()
                              : actions.connect(),
                      child: Text(state.connected ? '断开' : '连接模拟设备'),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '共 ${HardwareCommand.supportedTypes.length} 类指令',
                      style: const TextStyle(fontSize: 11, color: Colors.black38),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            '快捷指令',
            style: TextStyle(fontSize: 12.5, color: Colors.black45),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _quickCommands
                .map(
                  (List<String> pair) => ActionChip(
                    label: Text(
                      '${pair[0]}:${pair[1]}',
                      style: const TextStyle(fontSize: 12),
                    ),
                    onPressed: () => actions.send(
                      HardwareCommand(type: pair[0], value: pair[1]),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 24),
          const Text(
            '指令日志',
            style: TextStyle(fontSize: 12.5, color: Colors.black45),
          ),
          const SizedBox(height: 8),
          if (state.log.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text(
                  '还没有指令。\n等 TA 在对话里输出硬件指令，或者点上面的快捷指令试试。',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: Colors.black38),
                ),
              ),
            )
          else
            ...state.log.map(
              (DeviceLogEntry entry) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '${entry.at.hour.toString().padLeft(2, '0')}:'
                      '${entry.at.minute.toString().padLeft(2, '0')}',
                      style: const TextStyle(fontSize: 11, color: Colors.black38),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        entry.text,
                        style: TextStyle(
                          fontSize: 12,
                          fontFamily: 'monospace',
                          color: entry.outgoing
                              ? const Color(0xFF3A2E2C)
                              : const Color(0xFFB3412F),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
