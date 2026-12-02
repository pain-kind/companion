import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

/// 语音识别：录音 → 任意 OpenAI 兼容的 /audio/transcriptions 服务。
///
/// 默认走硅基流动的 SenseVoice（国内直连、有免费额度），也支持 OpenAI Whisper
/// 或任何自建服务，不再强制绑定 OpenAI。
class AsrService {
  final AudioRecorder _recorder = AudioRecorder();
  String? _currentPath;

  bool get isRecording => _currentPath != null;

  Future<bool> ensurePermission() async {
    try {
      return await _recorder.hasPermission();
    } catch (error) {
      debugPrint('麦克风权限检查失败: $error');
      return false;
    }
  }

  Future<String?> start() async {
    if (!await ensurePermission()) {
      throw Exception('没有麦克风权限，去 iPhone 的「设置 → App」里打开。');
    }
    final Directory dir = await getTemporaryDirectory();
    final String path = p.join(
      dir.path,
      'rec_${DateTime.now().millisecondsSinceEpoch}.wav',
    );
    await _recorder.start(
      const RecordConfig(
        encoder: AudioEncoder.wav,
        sampleRate: 16000,
        numChannels: 1,
      ),
      path: path,
    );
    _currentPath = path;
    return path;
  }

  /// 停止录音并转写；没有录音返回 null
  Future<String?> stopAndTranscribe({
    required String apiKey,
    required String baseUrl,
    required String model,
  }) async {
    final String? path = _currentPath;
    _currentPath = null;
    if (path == null) return null;

    String? recorded;
    try {
      recorded = await _recorder.stop();
    } catch (error) {
      debugPrint('停止录音失败: $error');
      return null;
    }
    final String filePath = recorded ?? path;
    if (!File(filePath).existsSync()) return null;

    if (apiKey.trim().isEmpty) {
      throw Exception('语音识别需要一个 API Key，去「设置 → 语音识别」里填一下。');
    }
    return transcribeFile(filePath, apiKey: apiKey, baseUrl: baseUrl, model: model);
  }

  Future<void> cancel() async {
    _currentPath = null;
    try {
      await _recorder.cancel();
    } catch (_) {
      // 忽略
    }
  }

  Future<String> transcribeFile(
    String filePath, {
    required String apiKey,
    required String baseUrl,
    required String model,
  }) async {
    final String root = baseUrl.endsWith('/')
        ? baseUrl.substring(0, baseUrl.length - 1)
        : baseUrl;

    final http.MultipartRequest request = http.MultipartRequest(
      'POST',
      Uri.parse('$root/audio/transcriptions'),
    );
    request.headers['Authorization'] = 'Bearer $apiKey';
    request.fields['model'] = model;
    request.fields['language'] = 'zh';
    request.files.add(await http.MultipartFile.fromPath('file', filePath));

    final http.StreamedResponse streamed =
        await request.send().timeout(const Duration(seconds: 90));
    final String body = await streamed.stream.bytesToString();

    if (streamed.statusCode == 401 || streamed.statusCode == 403) {
      throw Exception('语音识别 Key 无效或没有权限（${streamed.statusCode}）。');
    }
    if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
      throw Exception('语音识别失败（${streamed.statusCode}）：$body');
    }
    final Map<String, dynamic> data = jsonDecode(body) as Map<String, dynamic>;
    return (data['text'] as String? ?? '').trim();
  }

  Future<void> dispose() async {
    try {
      await _recorder.dispose();
    } catch (_) {
      // 忽略
    }
  }
}
