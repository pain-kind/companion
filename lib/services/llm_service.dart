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

/// 统一的大模型调用接口
abstract class LlmService {
  Future<String> complete({
    required String systemPrompt,
    required List<ChatMessage> history,
    required String userText,
    required String model,
  });
}

LlmService buildLlmService({
  required LlmProvider provider,
  required String apiKey,
}) {
  switch (provider) {
    case LlmProvider.deepseek:
      return OpenAiCompatibleService(
        baseUrl: 'https://api.deepseek.com',
        apiKey: apiKey,
      );
    case LlmProvider.openai:
      return OpenAiCompatibleService(
        baseUrl: 'https://api.openai.com/v1',
        apiKey: apiKey,
      );
    case LlmProvider.claude:
      return ClaudeService(apiKey: apiKey);
  }
}

/// DeepSeek 与 OpenAI 共用 Chat Completions 协议
class OpenAiCompatibleService implements LlmService {
  OpenAiCompatibleService({required this.baseUrl, required this.apiKey});

  final String baseUrl;
  final String apiKey;

  @override
  Future<String> complete({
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
        'temperature': 0.9,
        'max_tokens': 800,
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
    return content;
  }

  Future<http.Response> _post(
    Uri uri,
    Map<String, String> headers,
    Map<String, Object?> body,
  ) async {
    try {
      final http.Response response = await http
          .post(uri, headers: headers, body: jsonEncode(body))
          .timeout(const Duration(seconds: 60));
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
    throw LlmException(
      '请求失败（${response.statusCode}）：${_shorten(text)}',
    );
  }
}

/// Anthropic Messages API
class ClaudeService implements LlmService {
  ClaudeService({required this.apiKey});

  final String apiKey;

  static final Uri _endpoint = Uri.parse('https://api.anthropic.com/v1/messages');

  @override
  Future<String> complete({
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
              'max_tokens': 800,
              'temperature': 0.9,
              'system': systemPrompt,
              'messages': messages,
            }),
          )
          .timeout(const Duration(seconds: 60));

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
      return content;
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
