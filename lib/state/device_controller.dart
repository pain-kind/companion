import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/hardware_command.dart';
import '../services/device_service.dart';
import 'settings_controller.dart';

class DeviceState {
  const DeviceState({
    this.connected = false,
    this.busy = false,
    this.log = const <DeviceLogEntry>[],
  });

  final bool connected;
  final bool busy;
  final List<DeviceLogEntry> log;

  DeviceState copyWith({
    bool? connected,
    bool? busy,
    List<DeviceLogEntry>? log,
  }) {
    return DeviceState(
      connected: connected ?? this.connected,
      busy: busy ?? this.busy,
      log: log ?? this.log,
    );
  }
}

class DeviceController extends StateNotifier<DeviceState> {
  DeviceController(this._ref) : super(const DeviceState()) {
    _link = SimulatedHardwareLink(onLog: _appendLog);
    _subscription = _link.connectionStream.listen((bool connected) {
      state = state.copyWith(connected: connected);
    });
  }

  final Ref _ref;
  late final SimulatedHardwareLink _link;
  late final StreamSubscription<bool> _subscription;

  void _appendLog(DeviceLogEntry entry) {
    state = state.copyWith(
      log: <DeviceLogEntry>[entry, ...state.log].take(60).toList(),
    );
  }

  Future<void> connect() async {
    state = state.copyWith(busy: true);
    try {
      await _link.connect();
      await _ref.read(settingsProvider.notifier).patch(hasRobot: true);
    } catch (error) {
      _appendLog(DeviceLogEntry('连接失败：$error', outgoing: false));
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  Future<void> disconnect() async {
    await _link.disconnect();
    await _ref.read(settingsProvider.notifier).patch(hasRobot: false);
  }

  Future<void> send(HardwareCommand command) async {
    if (!_link.connected) {
      _appendLog(DeviceLogEntry('还没连接设备，先点上面的连接', outgoing: false));
      return;
    }
    await _link.send(command);
  }

  @override
  void dispose() {
    _subscription.cancel();
    _link.dispose();
    super.dispose();
  }
}

final StateNotifierProvider<DeviceController, DeviceState> deviceProvider =
    StateNotifierProvider<DeviceController, DeviceState>(
  (Ref ref) => DeviceController(ref),
);
