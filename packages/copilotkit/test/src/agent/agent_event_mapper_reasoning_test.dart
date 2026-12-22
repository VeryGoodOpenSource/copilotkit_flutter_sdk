import 'package:ag_ui/ag_ui.dart' as ag_ui;
import 'package:copilotkit/src/agent/agent.dart';
import 'package:copilotkit/src/agent/agent_event_mapper.dart';
import 'package:copilotkit/src/messages/messages.dart';
import 'package:copilotkit/src/run/run_input_builder.dart';
import 'package:test/test.dart';

import '../../helpers/agent.dart';

/// The event that sets [value] on the tool call or message [entityId].
ag_ui.ReasoningEncryptedValueEvent _encrypted(
  ag_ui.ReasoningEncryptedValueSubtype subtype,
  String entityId, [
  String value = 'signature',
]) => ag_ui.ReasoningEncryptedValueEvent(
  subtype: subtype,
  entityId: entityId,
  encryptedValue: value,
);

const ag_ui.ReasoningEncryptedValueSubtype _toolCall =
    ag_ui.ReasoningEncryptedValueSubtype.toolCall;
const ag_ui.ReasoningEncryptedValueSubtype _message =
    ag_ui.ReasoningEncryptedValueSubtype.message;

/// A state holding [messages].
CopilotAgentState _with(List<Message> messages) =>
    agentState.copyWith(messages: messages);

void main() {
  group('$AgentEventMapper maps encrypted reasoning values', () {
    test('a tool-call value goes on the call of its assistant message', () {
      final result = mapEvents([
        const ag_ui.ToolCallStartEvent(
          toolCallId: 'c1',
          toolCallName: 'searchPlaces',
          parentMessageId: 'm1',
        ),
        const ag_ui.ToolCallStartEvent(
          toolCallId: 'c2',
          toolCallName: 'searchPlaces',
          parentMessageId: 'm1',
        ),
        _encrypted(_toolCall, 'c2'),
      ]);

      final message = result.state.messages.single as AssistantMessage;
      expect(message.toolCalls.map((call) => call.encryptedValue), [
        null,
        'signature',
      ]);
      expect(message.toolCalls.last.name, 'searchPlaces');
    });

    test('a tool-call value keeps the arguments streamed so far', () {
      final result = mapEvents([
        const ag_ui.ToolCallStartEvent(toolCallId: 'c1', toolCallName: 'tool'),
        const ag_ui.ToolCallArgsEvent(toolCallId: 'c1', delta: '{"a": 1}'),
        _encrypted(_toolCall, 'c1'),
      ]);

      final call =
          (result.state.messages.single as AssistantMessage).toolCalls.single;
      expect(call.arguments, '{"a": 1}');
      expect(call.encryptedValue, 'signature');
    });

    test('a message value goes on each kind of message', () {
      final result = mapEvents(
        [
          for (final id in ['u', 'a', 's', 'd', 't']) _encrypted(_message, id),
        ],
        from: _with(const [
          UserMessage(id: 'u', content: 'Hi', name: 'Ada'),
          AssistantMessage(
            id: 'a',
            content: 'Hello',
            toolCalls: [ToolCall(id: 'c1', name: 'tool', arguments: '{}')],
            name: 'Dash',
          ),
          SystemMessage(id: 's', content: 'Be brief', name: 'sys'),
          DeveloperMessage(id: 'd', content: 'Use tools', name: 'dev'),
          ToolMessage(id: 't', content: 'ok', toolCallId: 'c1', error: 'none'),
        ]),
      );

      expect(result.state.messages, const [
        UserMessage(
          id: 'u',
          content: 'Hi',
          name: 'Ada',
          encryptedValue: 'signature',
        ),
        AssistantMessage(
          id: 'a',
          content: 'Hello',
          toolCalls: [ToolCall(id: 'c1', name: 'tool', arguments: '{}')],
          name: 'Dash',
          encryptedValue: 'signature',
        ),
        SystemMessage(
          id: 's',
          content: 'Be brief',
          name: 'sys',
          encryptedValue: 'signature',
        ),
        DeveloperMessage(
          id: 'd',
          content: 'Use tools',
          name: 'dev',
          encryptedValue: 'signature',
        ),
        ToolMessage(
          id: 't',
          content: 'ok',
          toolCallId: 'c1',
          error: 'none',
          encryptedValue: 'signature',
        ),
      ]);
    });

    test('a message value goes into the JSON of a reasoning message', () {
      final reasoning = const ag_ui.ReasoningMessage(
        id: 'r1',
        content: 'Thinking',
      ).toJson();
      final result = mapEvents([
        _encrypted(_message, 'r1'),
      ], from: _with([UnsupportedMessage(id: 'r1', data: reasoning)]));

      final message = result.state.messages.single as UnsupportedMessage;
      expect(message.data, {...reasoning, 'encryptedValue': 'signature'});
      expect(() => message.data['id'] = 'r2', throwsUnsupportedError);
    });

    test('an id that names nothing leaves the state alone', () {
      final from = _with(const [
        UserMessage(id: 'u', content: 'Hi'),
        AssistantMessage(
          id: 'a',
          toolCalls: [ToolCall(id: 'c1', name: 'tool', arguments: '{}')],
        ),
      ]);

      final result = mapEvents([
        _encrypted(_toolCall, 'missing'),
        _encrypted(_toolCall, 'u'),
        _encrypted(_message, 'missing'),
        _encrypted(_message, 'c1'),
      ], from: from);

      expect(result.states, isEmpty);
      expect(result.state, same(from));
    });

    test('the same value again leaves the state alone', () {
      final result = mapEvents([
        const ag_ui.ToolCallStartEvent(toolCallId: 'c1', toolCallName: 'tool'),
        _encrypted(_toolCall, 'c1'),
        _encrypted(_toolCall, 'c1'),
      ]);

      expect(result.states, hasLength(2));
    });

    test('the next run sends the value back', () {
      final result = mapEvents([
        const ag_ui.ToolCallStartEvent(
          toolCallId: 'c1',
          toolCallName: 'searchPlaces',
          parentMessageId: 'm1',
        ),
        const ag_ui.ToolCallArgsEvent(toolCallId: 'c1', delta: '{}'),
        const ag_ui.ToolCallEndEvent(toolCallId: 'c1'),
        _encrypted(_toolCall, 'c1'),
      ]);

      final input = const RunInputBuilder().call(
        agent: result.state,
        tools: const [],
        context: const [],
      );

      final message = input.messages.single as ag_ui.AssistantMessage;
      expect(message.toolCalls!.single.encryptedValue, 'signature');
    });
  });
}
