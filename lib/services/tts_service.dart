import 'dart:async';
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
/// 云端走 OpenAI 兼容的 /audio/speech（硅基流动 CosyVoice2 支持 8 个预设音色
/// 和自己克隆的音色）。任何一步失败都会记在 [lastError] 里，让界面能显示出来，
/// 而不是悄悄退回系统音色。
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

  /// 最近一次云端播报失败的原因，成功时为 null
  String? lastError;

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

  /// 播报一段话。云端失败会自动降级到系统音色，并把原因写进 [lastError]。
  Future<void> speak(TtsRequest request) async {
    final String text = request.text.trim();
    if (text.isEmpty) return;
    lastError = null;

    final (double rateFactor, double pitchFactor) =
        ResponseParser.emotionProsody(request.emotion);
    final double rate = (request.rate * rateFactor).clamp(0.1, 1.0);
    final double pitch = (request.pitch * pitchFactor).clamp(0.5, 2.0);

    if (request.isCloud) {
      if (request.apiKey.trim().isEmpty) {
        lastError = '云端音色没有 Key，已用系统音色。去「设置 → 语音播报」填 Key。';
      } else {
        final String? error = await _speakCloud(
          request: request,
          text: text,
          speed: (rate * 2.0).clamp(0.25, 4.0),
        );
        if (error == null) return;
        lastError = '$error 已退回系统音色。';
      }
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

  /// 返回 null 表示成功，否则返回失败原因
  Future<String?> _speakCloud({
    required TtsRequest request,
    required String text,
    required double speed,
  }) async {
    final String root = _root(request.baseUrl);
    try {
      final http.Response response = await http
          .post(
            Uri.parse('$root/audio/speech'),
            headers: <String, String>{
              'Authorization': 'Bearer ${request.apiKey.trim()}',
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
        final String detail = _short(response.statusCode, response.bodyBytes);
        debugPrint('云端 TTS 失败 $detail');
        return '云端音色请求失败（$detail）';
      }
      final String contentType =
          response.headers['content-type']?.toLowerCase() ?? '';
      if (contentType.contains('json')) {
        final String detail = _short(response.statusCode, response.bodyBytes);
        debugPrint('云端 TTS 返回 JSON: $detail');
        return '云端音色返回的不是音频（$detail）';
      }
      if (response.bodyBytes.length < 512) {
        return '云端音色返回的音频太小（${response.bodyBytes.length} 字节）';
      }

      // 先停掉系统播报，避免两路音频抢占 AVAudioSession
      try {
        await _tts.stop();
      } catch (_) {
        // 忽略
      }

      final Directory dir = await getTemporaryDirectory();
      final String file = p.join(
        dir.path,
        'tts_${DateTime.now().millisecondsSinceEpoch}.mp3',
      );
      await File(file).writeAsBytes(response.bodyBytes);

      _speaking = true;
      try {
        await _player.stop();
        await _player.setFilePath(file);
        await _player.play();
      } catch (error) {
        _speaking = false;
        debugPrint('云端音频播放失败: $error');
        return '云端音色下载成功但播放失败（$error）';
      }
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
      return null;
    } catch (error) {
      debugPrint('云端 TTS 异常: $error');
      _speaking = false;
      return '云端音色请求异常（$error）';
    }
  }

  /// 设置页的「语音诊断」：逐步跑一遍，把每一步的真实结果返回到界面上
  Future<List<String>> diagnose(TtsRequest request) async {
    final List<String> lines = <String>[];
    lines.add('引擎：${request.isCloud ? '云端音色' : '系统音色'}');
    lines.add('接口：${_root(request.baseUrl)}/audio/speech');
    lines.add('模型：${request.model}');
    lines.add('音色：${request.voice}');
    lines.add('Key：${request.apiKey.trim().isEmpty ? '未填写' : '已填写（${request.apiKey.trim().length} 位）'}');

    if (!request.isCloud) {
      lines.add('当前是系统音色，改音色需要先切到「云端音色」。');
      await _speakSystem(text: request.text, rate: request.rate, pitch: request.pitch);
      lines.add('系统音色已播报（能听到声音就说明 TTS 正常）');
      return lines;
    }
    if (request.apiKey.trim().isEmpty) {
      lines.add('❌ 没有 Key，无法请求云端音色');
      return lines;
    }

    final String root = _root(request.baseUrl);
    try {
      final http.Response response = await http
          .post(
            Uri.parse('$root/audio/speech'),
            headers: <String, String>{
              'Authorization': 'Bearer ${request.apiKey.trim()}',
              'Content-Type': 'application/json',
            },
            body: _speechBody(
              model: request.model,
              voice: request.voice,
              text: request.text,
              speed: 1.0,
            ),
          )
          .timeout(const Duration(seconds: 60));

      lines.add('HTTP ${response.statusCode}');
      lines.add('Content-Type：${response.headers['content-type'] ?? '无'}');
      lines.add('返回字节数：${response.bodyBytes.length}');
      if (response.statusCode < 200 || response.statusCode >= 300) {
        lines.add('❌ 服务端拒绝：${_short(response.statusCode, response.bodyBytes)}');
        return lines;
      }
      if ((response.headers['content-type'] ?? '').contains('json')) {
        lines.add('❌ 返回的是 JSON 不是音频：${_short(response.statusCode, response.bodyBytes)}');
        return lines;
      }

      final Directory dir = await getTemporaryDirectory();
      final String file = p.join(dir.path, 'tts_diag.mp3');
      await File(file).writeAsBytes(response.bodyBytes);
      lines.add('✅ 音频已保存：${(await File(file).length())} 字节');

      try {
        await _tts.stop();
      } catch (_) {
        // 忽略
      }
      await _player.stop();
      await _player.setFilePath(file);
      lines.add('✅ 播放器加载成功，时长 ${_player.duration?.inMilliseconds ?? 0} ms');
      unawaited(
        _player.play().catchError((Object error) {
          debugPrint('诊断播放失败: $error');
        }),
      );
      lines.add('正在播放，听到声音就说明云端音色可用');
      return lines;
    } catch (error) {
      lines.add('❌ 请求异常：$error');
      return lines;
    }
  }

  String _root(String baseUrl) {
    final String trimmed = baseUrl.trim();
    if (trimmed.isEmpty) return 'https://api.siliconflow.cn/v1';
    return trimmed.endsWith('/')
        ? trimmed.substring(0, trimmed.length - 1)
        : trimmed;
  }

  String _short(int status, List<int> bytes) {
    String body;
    try {
      body = String.fromCharCodes(bytes);
    } catch (_) {
      body = '';
    }
    body = body.replaceAll('\n', ' ').trim();
    if (body.length > 160) body = body.substring(0, 160);
    return '$status $body';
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
