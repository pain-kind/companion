import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/app_settings.dart';
import '../models/chat_message.dart';

class LlmException implements Exception {
  LlmException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 一次模型调用的结果，带 token 用量（用于软件内用量统计）
class LlmResult {
  const LlmResult({
    required this.text,
    this.promptTokens = 0,
    this.completionTokens = 0,
  });

  final String text;
  final int promptTokens;
  final int completionTokens;

  int get totalTokens => promptTokens + completionTokens;
}

/// 统一的大模型调用接口
abstract class LlmService {
  Future<LlmResult> complete({
    required String systemPrompt,
    required List<ChatMessage> history,
    required String userText,
    required String model,
  });
}

LlmService buildLlmService({
  required LlmProvider provider,
  required String apiKey,
  String baseUrl = '',
}) {
  switch (provider) {
    case LlmProvider.claude:
      return ClaudeService(apiKey: apiKey);
    case LlmProvider.deepseek:
    case LlmProvider.openai:
    case LlmProvider.custom:
      final String url =
          baseUrl.trim().isEmpty ? provider.defaultBaseUrl : baseUrl.trim();
      return OpenAiCompatibleService(
        baseUrl: _stripTrailingSlash(url),
        apiKey: apiKey,
      );
  }
}

String _stripTrailingSlash(String value) =>
    value.endsWith('/') ? value.substring(0, value.length - 1) : value;

/// DeepSeek / OpenAI / 硅基流动 / OpenRouter 等 OpenAI 兼容服务共用
class OpenAiCompatibleService implements LlmService {
  OpenAiCompatibleService({required this.baseUrl, required this.apiKey});

  final String baseUrl;
  final String apiKey;

  @override
  Future<LlmResult> complete({
    required String systemPrompt,
    required List<ChatMessage> history,
    required String userText,
    required String model,
  }) async {
    if (apiKey.trim().isEmpty) {
      throw LlmException('还没有填写 API Key，去「设置 → 模型」里填一下。');
    }

    final List<Map<String, String>> messages = <Map<String, String>>[
      <String, String>{'role': 'system', 'content': systemPrompt},
    ];
    for (final ChatMessage m in history) {
      messages.add(<String, String>{
        'role': m.isUser ? 'user' : 'assistant',
        'content': m.text,
      });
    }
    messages.add(<String, String>{'role': 'user', 'content': userText});

    final http.Response response = await _post(
      Uri.parse('$baseUrl/chat/completions'),
      <String, String>{
        'Authorization': 'Bearer $apiKey',
        'Content-Type': 'application/json',
      },
      <String, Object?>{
        'model': model,
        'messages': messages,
        // 陪伴场景需要一点温度，但不能高到胡说
        'temperature': 0.7,
        'max_tokens': 1500,
        'stream': false,
      },
    );

    final Map<String, dynamic> data =
        jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    final List<dynamic>? choices = data['choices'] as List<dynamic>?;
    if (choices == null || choices.isEmpty) {
      throw LlmException('模型没有返回内容，稍后再试一次。');
    }
    final Map<String, dynamic> first = choices.first as Map<String, dynamic>;
    final Map<String, dynamic> message =
        (first['message'] as Map<String, dynamic>?) ?? <String, dynamic>{};
    final String content = (message['content'] as String?)?.trim() ?? '';
    if (content.isEmpty) {
      throw LlmException('模型返回了空内容，稍后再试一次。');
    }

    final Map<String, dynamic> usage =
        (data['usage'] as Map<String, dynamic>?) ?? <String, dynamic>{};
    return LlmResult(
      text: content,
      promptTokens: (usage['prompt_tokens'] as num?)?.toInt() ?? 0,
      completionTokens: (usage['completion_tokens'] as num?)?.toInt() ?? 0,
    );
  }

  Future<http.Response> _post(
    Uri uri,
    Map<String, String> headers,
    Map<String, Object?> body,
  ) async {
    try {
      final http.Response response = await http
          .post(uri, headers: headers, body: jsonEncode(body))
          .timeout(const Duration(seconds: 90));
      return _ensureOk(response);
    } on LlmException {
      rethrow;
    } catch (error) {
      throw LlmException('网络请求失败：$error');
    }
  }

  http.Response _ensureOk(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return response;
    }
    final String text = utf8.decode(response.bodyBytes);
    throw LlmException('请求失败（${response.statusCode}）：${_shorten(text)}');
  }
}

/// Anthropic Messages API
class ClaudeService implements LlmService {
  ClaudeService({required this.apiKey});

  final String apiKey;

  static final Uri _endpoint =
      Uri.parse('https://api.anthropic.com/v1/messages');

  @override
  Future<LlmResult> complete({
    required String systemPrompt,
    required List<ChatMessage> history,
    required String userText,
    required String model,
  }) async {
    if (apiKey.trim().isEmpty) {
      throw LlmException('还没有填写 Claude API Key，去「设置 → 模型」里填一下。');
    }

    final List<Map<String, String>> messages = <Map<String, String>>[];
    for (final ChatMessage m in history) {
      messages.add(<String, String>{
        'role': m.isUser ? 'user' : 'assistant',
        'content': m.text,
      });
    }
    messages.add(<String, String>{'role': 'user', 'content': userText});

    try {
      final http.Response response = await http
          .post(
            _endpoint,
            headers: <String, String>{
              'x-api-key': apiKey,
              'anthropic-version': '2023-06-01',
              'content-type': 'application/json',
            },
            body: jsonEncode(<String, Object?>{
              'model': model,
              'max_tokens': 1500,
              'temperature': 0.7,
              'system': systemPrompt,
              'messages': messages,
            }),
          )
          .timeout(const Duration(seconds: 90));

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw LlmException(
          '请求失败（${response.statusCode}）：${_shorten(utf8.decode(response.bodyBytes))}',
        );
      }

      final Map<String, dynamic> data =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      final List<dynamic>? blocks = data['content'] as List<dynamic>?;
      if (blocks == null || blocks.isEmpty) {
        throw LlmException('模型没有返回内容，稍后再试一次。');
      }
      final StringBuffer buffer = StringBuffer();
      for (final dynamic block in blocks) {
        final Map<String, dynamic> map = block as Map<String, dynamic>;
        if (map['type'] == 'text') {
          buffer.write(map['text'] as String? ?? '');
        }
      }
      final String content = buffer.toString().trim();
      if (content.isEmpty) {
        throw LlmException('模型返回了空内容，稍后再试一次。');
      }

      final Map<String, dynamic> usage =
          (data['usage'] as Map<String, dynamic>?) ?? <String, dynamic>{};
      return LlmResult(
        text: content,
        promptTokens: (usage['input_tokens'] as num?)?.toInt() ?? 0,
        completionTokens: (usage['output_tokens'] as num?)?.toInt() ?? 0,
      );
    } on LlmException {
      rethrow;
    } catch (error) {
      throw LlmException('网络请求失败：$error');
    }
  }
}

String _shorten(String text) {
  final String single = text.replaceAll('\n', ' ').trim();
  if (single.length <= 180) return single;
  return '${single.substring(0, 180)}…';
}
