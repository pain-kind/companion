import 'package:companion/services/response_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ResponseParser', () {
    test('解析完整回复', () {
      const String raw = '<emotion:温柔>\n今天辛苦啦，先喝口水吧。\n'
          '<memory_update:用户今天加班到晚上9点，说肩膀有点酸>\n'
          '<hardware_cmd:light:暖光柔和>';

      final reply = ResponseParser.parse(raw);

      expect(reply.emotion, '温柔');
      expect(reply.speech, '今天辛苦啦，先喝口水吧。');
      expect(reply.memoryUpdates, hasLength(1));
      expect(reply.hardwareCommands, hasLength(1));
      expect(reply.hardwareCommands.first.type, 'light');
      expect(reply.hardwareCommands.first.value, '暖光柔和');
    });

    test('没有标签时原样返回正文', () {
      final reply = ResponseParser.parse('嗯，我在呢。');
      expect(reply.emotion, '平静');
      expect(reply.speech, '嗯，我在呢。');
      expect(reply.memoryUpdates, isEmpty);
      expect(reply.hardwareCommands, isEmpty);
    });

    test('多行记忆更新与归档', () {
      const String raw = '<emotion:开心>\n好呀。\n'
          '<memory_archive:用户住在杭州>\n'
          '<memory_update:用户搬到了上海>';

      final reply = ResponseParser.parse(raw);

      expect(reply.archivedMemories, hasLength(1));
      expect(reply.memoryUpdates, hasLength(1));
      expect(reply.memoryUpdates.first, '用户搬到了上海');
    });

    test('情感映射到语速音调', () {
      final (double rate, double pitch) =
          ResponseParser.emotionProsody('温柔');
      expect(rate, lessThan(1.0));
      expect(pitch, lessThan(1.0));

      final (double rate2, double pitch2) =
          ResponseParser.emotionProsody('开心');
      expect(rate2, greaterThan(1.0));
      expect(pitch2, greaterThan(1.0));
    });
  });
}
