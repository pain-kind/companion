import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

/// 语音识别：录音 → OpenAI Whisper 转文字。
///
/// 留好接口，后续想换讯飞/本地 Whisper 只需要替换 [_transcribe]。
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

  /// 停止录音并返回转写文本；没有录音返回 null
  Future<String?> stopAndTranscribe({required String apiKey}) async {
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
      throw Exception('语音识别需要 OpenAI API Key，去「设置 → 模型」里填一下。');
    }
    return _transcribe(filePath, apiKey: apiKey);
  }

  Future<void> cancel() async {
    _currentPath = null;
    try {
      await _recorder.cancel();
    } catch (_) {
      // 忽略
    }
  }

  Future<String> _transcribe(String filePath, {required String apiKey}) async {
    final http.MultipartRequest request = http.MultipartRequest(
      'POST',
      Uri.parse('https://api.openai.com/v1/audio/transcriptions'),
    );
    request.headers['Authorization'] = 'Bearer $apiKey';
    request.fields['model'] = 'whisper-1';
    request.fields['language'] = 'zh';
    request.files.add(await http.MultipartFile.fromPath('file', filePath));

    final http.StreamedResponse streamed =
        await request.send().timeout(const Duration(seconds: 90));
    final String body = await streamed.stream.bytesToString();
    if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
      throw Exception('语音识别失败（${streamed.statusCode}）：$body');
    }
    final Map<String, dynamic> data =
        jsonDecode(body) as Map<String, dynamic>;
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
