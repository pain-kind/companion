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

  String _keyName(LlmProvider provider) => 'llm_key_${provider.name}';

  Future<String> readApiKey(LlmProvider provider) async {
    return await _secure.read(key: _keyName(provider)) ?? '';
  }

  Future<void> writeApiKey(LlmProvider provider, String value) async {
    if (value.trim().isEmpty) {
      await _secure.delete(key: _keyName(provider));
    } else {
      await _secure.write(key: _keyName(provider), value: value.trim());
    }
  }

  /// Whisper 语音识别复用 OpenAI 的 Key
  Future<String> readAsrKey() => readApiKey(LlmProvider.openai);
}
