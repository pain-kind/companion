import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/hardware_command.dart';

class DeviceLogEntry {
  DeviceLogEntry(this.text, {this.outgoing = true});

  final String text;
  final bool outgoing;
  final DateTime at = DateTime.now();
}

/// 硬件连接抽象。
///
/// 现在内置的是「模拟连接」：指令只在 App 内记录，方便在没有实体设备时
/// 先把提示词、指令格式、UI 全部跑通。接入真实设备时新增一个实现即可。
///
/// 真实实现建议：
/// - 小智类 ESP32 设备：MQTT over WebSocket（包名 mqtt_client）
/// - 自研设备：BLE（flutter_blue_plus）或局域网 HTTP/WebSocket
abstract class HardwareLink {
  Stream<bool> get connectionStream;
  bool get connected;
  Future<void> connect();
  Future<void> disconnect();
  Future<void> send(HardwareCommand command);
}

class SimulatedHardwareLink implements HardwareLink {
  SimulatedHardwareLink({this.onLog});

  final void Function(DeviceLogEntry entry)? onLog;
  final StreamController<bool> _controller = StreamController<bool>.broadcast();
  bool _connected = false;

  @override
  Stream<bool> get connectionStream => _controller.stream;

  @override
  bool get connected => _connected;

  @override
  Future<void> connect() async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    _connected = true;
    _controller.add(true);
    onLog?.call(DeviceLogEntry('模拟设备已连接'));
    debugPrint('[device] connected (simulated)');
  }

  @override
  Future<void> disconnect() async {
    _connected = false;
    _controller.add(false);
    onLog?.call(DeviceLogEntry('模拟设备已断开'));
  }

  @override
  Future<void> send(HardwareCommand command) async {
    if (!_connected) {
      onLog?.call(DeviceLogEntry('未连接，丢弃指令 ${command.raw}'));
      return;
    }
    onLog?.call(DeviceLogEntry(command.raw));
    debugPrint('[device] send ${command.raw}');
  }

  void dispose() {
    _controller.close();
  }
}

/// MQTT 真实连接的骨架，等你有实体设备后在这里补协议细节
class MqttHardwareLink implements HardwareLink {
  MqttHardwareLink({required this.brokerUri, required this.topic});

  final String brokerUri;
  final String topic;

  final StreamController<bool> _controller = StreamController<bool>.broadcast();
  bool _connected = false;

  @override
  Stream<bool> get connectionStream => _controller.stream;

  @override
  bool get connected => _connected;

  @override
  Future<void> connect() async {
    // TODO: 接入 mqtt_client 后建立连接并订阅设备状态
    // final client = MqttServerClient.withPort(host, clientId, port);
    // await client.connect();
    throw UnimplementedError(
      'MQTT 通道还没有接入，等实体设备通信协议确定后再实现。',
    );
  }

  @override
  Future<void> disconnect() async {
    _connected = false;
    _controller.add(false);
  }

  @override
  Future<void> send(HardwareCommand command) async {
    if (!_connected) return;
    // TODO: publish 到 $topic/command
  }
}
