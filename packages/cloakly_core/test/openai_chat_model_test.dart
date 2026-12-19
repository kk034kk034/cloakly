import 'package:cloakly_core/core/constants.dart';
import 'package:cloakly_core/data/models/models.dart';
import 'package:cloakly_core/services/llm/llm_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('default chat model is gpt-6-luna', () {
    expect(AppSettings.defaults().chatModel, openaiChatModel);
    expect(openaiChatModel, 'gpt-6-luna');
  });

  test('retiring GPT-4o and GPT-4.1 chat IDs resolve to gpt-6-luna', () {
    for (final model in retiringOpenAiChatModels) {
      expect(resolveOpenAiChatModel(model), 'gpt-6-luna');
    }
    expect(resolveOpenAiChatModel(''), 'gpt-6-luna');
    expect(resolveOpenAiChatModel('  gpt-4.1-mini  '), 'gpt-6-luna');
  });

  test('speech models and custom chat IDs stay unchanged', () {
    expect(
      resolveOpenAiChatModel(openaiTranscribeModel),
      openaiTranscribeModel,
    );
    expect(resolveOpenAiChatModel(openaiDiarizeModel), openaiDiarizeModel);
    expect(resolveOpenAiChatModel('gpt-6-luna'), 'gpt-6-luna');
    expect(resolveOpenAiChatModel('custom-chat-model'), 'custom-chat-model');
  });

  test(
    'gpt-6-luna Chat Completions payload keeps GPT-4.x-compatible params',
    () {
      final body = openAiChatCompletionBody(
        model: 'gpt-4o-mini',
        system: 'sys',
        user: 'hello',
        temperature: 0.2,
        jsonObject: true,
        maxTokens: 500,
      );
      expect(body['model'], 'gpt-6-luna');
      expect(body['reasoning_effort'], 'none');
      expect(body['temperature'], 0.2);
      expect(body['max_completion_tokens'], 500);
      expect(body.containsKey('max_tokens'), isFalse);
      expect(body['response_format'], {'type': 'json_object'});
    },
  );
}
