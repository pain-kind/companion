import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

import 'response_parser.dart';

/// 语音合成：默认走 iOS 系统音色（离线、免费、可立即跑通）。
///
/// 想换豆包/火山引擎音色时，只需新增一个实现并在 ChatController 里替换掉
/// speak() 的落地方式，其余逻辑不用动。
class TtsService {
  TtsService() {
    _tts.setCompletionHandler(() {
      _speaking = false;
    });
    _tts.setErrorHandler((dynamic message) {
      _speaking = false;
      debugPrint('TTS 出错: $message');
    });
    _tts.setCancelHandler(() {
      _speaking = false;
    });
  }

  final FlutterTts _tts = FlutterTts();
  bool _speaking = false;
  bool _initialized = false;

  bool get isSpeaking => _speaking;

  Future<void> init({double rate = 0.5, double pitch = 1.0}) async {
    if (_initialized) {
      await configure(rate: rate, pitch: pitch);
      return;
    }
    try {
      await _tts.setLanguage('zh-CN');
    } catch (error) {
      debugPrint('设置中文语音失败: $error');
    }
    await configure(rate: rate, pitch: pitch);
    // iOS：允许在静音键打开时也能播报
    try {
      await _tts.setSharedInstance(true);
    } catch (_) {
      // 部分平台没有这个方法，忽略
    }
    _initialized = true;
  }

  Future<void> configure({required double rate, required double pitch}) async {
    try {
      await _tts.setSpeechRate(rate.clamp(0.1, 1.0));
      await _tts.setPitch(pitch.clamp(0.5, 2.0));
      await _tts.setVolume(1.0);
    } catch (error) {
      debugPrint('配置 TTS 失败: $error');
    }
  }

  /// 按情感标签调整语速与音调后播报
  Future<void> speak(
    String text, {
    String emotion = '',
    required double baseRate,
    required double basePitch,
  }) async {
    final String cleaned = text.trim();
    if (cleaned.isEmpty) return;

    final (double rateFactor, double pitchFactor) =
        ResponseParser.emotionProsody(emotion);

    await configure(
      rate: (baseRate * rateFactor).clamp(0.1, 1.0),
      pitch: (basePitch * pitchFactor).clamp(0.5, 2.0),
    );

    _speaking = true;
    try {
      await _tts.stop();
      await _tts.speak(cleaned);
    } catch (error) {
      _speaking = false;
      debugPrint('播报失败: $error');
    }
  }

  /// 用户打断：立刻停止当前播报
  Future<void> stop() async {
    _speaking = false;
    try {
      await _tts.stop();
    } catch (_) {
      // 忽略
    }
  }

  Future<void> dispose() async {
    await stop();
  }
}
