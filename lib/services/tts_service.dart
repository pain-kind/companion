import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'response_parser.dart';

/// 一次播报需要的参数
class TtsRequest {
  const TtsRequest({
    required this.text,
    required this.emotion,
    required this.engine,
    required this.baseUrl,
    required this.apiKey,
    required this.model,
    required this.voice,
    required this.rate,
    required this.pitch,
  });

  final String text;
  final String emotion;

  /// system = iOS 系统音色；cloud = OpenAI 兼容的 /audio/speech
  final String engine;
  final String baseUrl;
  final String apiKey;
  final String model;
  final String voice;
  final double rate;
  final double pitch;

  bool get isCloud => engine == 'cloud';
}

/// 语音合成：系统音色做兜底，云端音色做主力。
///
/// 云端走 OpenAI 兼容的 /audio/speech（硅基流动的 CosyVoice2 支持预设音色
/// 和自己克隆的音色），失败时自动退回系统音色，不会让对话卡住。
class TtsService {
  TtsService() {
    _tts.setCompletionHandler(() => _speaking = false);
    _tts.setErrorHandler((dynamic message) {
      _speaking = false;
      debugPrint('系统 TTS 出错: $message');
    });
    _tts.setCancelHandler(() => _speaking = false);
  }

  final FlutterTts _tts = FlutterTts();
  final AudioPlayer _player = AudioPlayer();

  bool _speaking = false;
  bool _initialized = false;
  String? _lastCloudFile;

  bool get isSpeaking => _speaking;

  Future<void> init({double rate = 0.5, double pitch = 1.0}) async {
    if (_initialized) return;
    try {
      await _tts.setLanguage('zh-CN');
    } catch (error) {
      debugPrint('设置中文语音失败: $error');
    }
    await _configureSystem(rate: rate, pitch: pitch);
    try {
      await _tts.setSharedInstance(true);
    } catch (_) {
      // 部分平台没有这个方法
    }
    _initialized = true;
  }

  Future<void> _configureSystem({
    required double rate,
    required double pitch,
  }) async {
    try {
      await _tts.setSpeechRate(rate.clamp(0.1, 1.0));
      await _tts.setPitch(pitch.clamp(0.5, 2.0));
      await _tts.setVolume(1.0);
    } catch (error) {
      debugPrint('配置系统 TTS 失败: $error');
    }
  }

  /// 播报一段话。云端失败会自动降级到系统音色。
  Future<void> speak(TtsRequest request) async {
    final String text = request.text.trim();
    if (text.isEmpty) return;

    final (double rateFactor, double pitchFactor) =
        ResponseParser.emotionProsody(request.emotion);
    final double rate = (request.rate * rateFactor).clamp(0.1, 1.0);
    final double pitch = (request.pitch * pitchFactor).clamp(0.5, 2.0);

    if (request.isCloud && request.apiKey.trim().isNotEmpty) {
      final bool ok = await _speakCloud(
        request: request,
        text: text,
        speed: (rate * 2.0).clamp(0.25, 4.0),
      );
      if (ok) return;
      debugPrint('云端音色失败，改用系统音色');
    }

    await _speakSystem(text: text, rate: rate, pitch: pitch);
  }

  Future<void> _speakSystem({
    required String text,
    required double rate,
    required double pitch,
  }) async {
    await _configureSystem(rate: rate, pitch: pitch);
    _speaking = true;
    try {
      await _tts.stop();
      await _tts.speak(text);
    } catch (error) {
      _speaking = false;
      debugPrint('系统播报失败: $error');
    }
  }

  Future<bool> _speakCloud({
    required TtsRequest request,
    required String text,
    required double speed,
  }) async {
    final String root = request.baseUrl.endsWith('/')
        ? request.baseUrl.substring(0, request.baseUrl.length - 1)
        : request.baseUrl;
    try {
      final http.Response response = await http
          .post(
            Uri.parse('$root/audio/speech'),
            headers: <String, String>{
              'Authorization': 'Bearer ${request.apiKey}',
              'Content-Type': 'application/json',
            },
            body: _speechBody(
              model: request.model,
              voice: request.voice,
              text: text,
              speed: speed,
            ),
          )
          .timeout(const Duration(seconds: 60));

      if (response.statusCode < 200 || response.statusCode >= 300) {
        debugPrint('云端 TTS 失败 ${response.statusCode}: '
            '${response.body.length > 200 ? response.body.substring(0, 200) : response.body}');
        return false;
      }
      final String contentType =
          response.headers['content-type']?.toLowerCase() ?? '';
      if (contentType.contains('json')) {
        debugPrint('云端 TTS 返回了 JSON 而不是音频: ${response.body}');
        return false;
      }

      final Directory dir = await getTemporaryDirectory();
      final String file = p.join(
        dir.path,
        'tts_${DateTime.now().millisecondsSinceEpoch}.mp3',
      );
      await File(file).writeAsBytes(response.bodyBytes);

      _speaking = true;
      await _player.stop();
      await _player.setFilePath(file);
      // 播完再返回，避免上层叠音
      await _player.play();
      _speaking = false;

      final String? previous = _lastCloudFile;
      _lastCloudFile = file;
      if (previous != null && previous != file) {
        try {
          await File(previous).delete();
        } catch (_) {
          // 忽略
        }
      }
      return true;
    } catch (error) {
      debugPrint('云端 TTS 异常: $error');
      _speaking = false;
      return false;
    }
  }

  String _speechBody({
    required String model,
    required String voice,
    required String text,
    required double speed,
  }) {
    final String escaped = text
        .replaceAll('\\', '\\\\')
        .replaceAll('"', '\\"')
        .replaceAll('\n', '\\n');
    return '{"model":"$model","voice":"$voice","input":"$escaped",'
        '"response_format":"mp3","speed":$speed}';
  }

  /// 用户打断：立刻停止
  Future<void> stop() async {
    _speaking = false;
    try {
      await _tts.stop();
    } catch (_) {
      // 忽略
    }
    try {
      await _player.stop();
    } catch (_) {
      // 忽略
    }
  }

  Future<void> dispose() async {
    await stop();
    try {
      await _player.dispose();
    } catch (_) {
      // 忽略
    }
  }
}
