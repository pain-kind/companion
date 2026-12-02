import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_settings.dart';

/// 普通配置走 SharedPreferences，API Key 走系统钥匙串（iOS Keychain）
class StorageService {
  StorageService._();

  static final StorageService instance = StorageService._();

  static const String _settingsKey = 'app_settings_v1';
  static const FlutterSecureStorage _secure = FlutterSecureStorage(
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
  );

  late SharedPreferences _prefs;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
  }

  AppSettings loadSettings() {
    final String? raw = _prefs.getString(_settingsKey);
    if (raw == null || raw.isEmpty) {
      return const AppSettings();
    }
    try {
      return AppSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const AppSettings();
    }
  }

  Future<void> saveSettings(AppSettings settings) async {
    await _prefs.setString(_settingsKey, jsonEncode(settings.toJson()));
  }

  Future<void> clearAll() async {
    await _prefs.remove(_settingsKey);
    await _secure.deleteAll();
  }

  // ---------------- 密钥 ----------------

  String _keyName(LlmProvider provider) => 'llm_key_${provider.name}';

  Future<String> readApiKey(LlmProvider provider) async {
    return await _secure.read(key: _keyName(provider)) ?? '';
  }

  Future<void> writeApiKey(LlmProvider provider, String value) async {
    await writeKey(_keyName(provider), value);
  }

  /// 语音识别用的 Key（硅基流动 / OpenAI / 自建）
  Future<String> readAsrKey() => readKey('asr_key');

  Future<void> writeAsrKey(String value) => writeKey('asr_key', value);

  /// 云端语音合成用的 Key
  Future<String> readTtsKey() => readKey('tts_key');

  Future<void> writeTtsKey(String value) => writeKey('tts_key', value);

  /// 语音链路共用 Key：识别和播报通常都填硅基流动的同一个 Key，
  /// 用户只填了其中一个时也能正常用，避免「填错格子」导致静默失败。
  Future<String> readVoiceKey() async {
    final String tts = await readKey('tts_key');
    if (tts.isNotEmpty) return tts;
    return readKey('asr_key');
  }

  Future<String> readKey(String name) async {
    return await _secure.read(key: name) ?? '';
  }

  Future<void> writeKey(String name, String value) async {
    if (value.trim().isEmpty) {
      await _secure.delete(key: name);
    } else {
      await _secure.write(key: name, value: value.trim());
    }
  }

  // ---------------- 用量统计 ----------------

  static const String _usageKey = 'usage_stats_v1';

  Map<String, int> loadUsage() {
    final String? raw = _prefs.getString(_usageKey);
    if (raw == null || raw.isEmpty) return <String, int>{};
    try {
      final Map<String, dynamic> decoded =
          jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map(
        (String k, dynamic v) => MapEntry<String, int>(k, (v as num).toInt()),
      );
    } catch (_) {
      return <String, int>{};
    }
  }

  Future<void> saveUsage(Map<String, int> usage) async {
    await _prefs.setString(_usageKey, jsonEncode(usage));
  }
}
