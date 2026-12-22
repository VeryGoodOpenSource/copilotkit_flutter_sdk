import 'package:copilotkit_flutter/copilotkit_flutter.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group(AgentStateListener, () {
    late CopilotKitClient client;
    late List<Object?> heard;

    setUp(() {
      client = CopilotKitClient(
        runtimeUrl: Uri.parse('http://runtime.test/api/copilotkit'),
      );
      addTearDown(client.close);
      heard = [];
    });

    Widget build({
      String agentId = 'ops',
      Object? Function(CopilotAgentState state)? selector,
    }) => CopilotKit.value(
      client: client,
      child: CopilotAgentScope(
        agentId: agentId,
        child: AgentStateListener<Object?>(
          selector: selector ?? (state) => state.sharedState?.toJson(),
          listener: (context, value) => heard.add(value),
          child: const Text('child', textDirection: TextDirection.ltr),
        ),
      ),
    );

    testWidgets('builds its child', (tester) async {
      await tester.pumpWidget(build());

      expect(find.text('child'), findsOneWidget);
    });

    testWidgets('calls the listener once per change of the selected part', (
      tester,
    ) async {
      await tester.pumpWidget(build());

      client.agent('ops').setSharedState(const SharedState({'count': 1}));
      await tester.pumpAndSettle();

      expect(heard, [
        {'count': 1},
      ]);
    });

    testWidgets('ignores changes outside the selected part', (tester) async {
      await tester.pumpWidget(build());

      client
          .agent('ops')
          .addMessage(const UserMessage(id: 'u1', content: 'Hi'));
      await tester.pumpAndSettle();

      expect(heard, isEmpty);
    });

    testWidgets('follows a new agent without calling the listener', (
      tester,
    ) async {
      client.agent('chat').setSharedState(const SharedState({'chat': true}));
      await tester.pumpWidget(build());
      await tester.pumpWidget(build(agentId: 'chat'));

      expect(heard, isEmpty);

      client.agent('ops').setSharedState(const SharedState({'ops': true}));
      client.agent('chat').setSharedState(const SharedState({'chat': false}));
      await tester.pumpAndSettle();

      expect(heard, [
        {'chat': false},
      ]);
    });

    testWidgets('selects again when the selector changes', (tester) async {
      await tester.pumpWidget(build());
      await tester.pumpWidget(build(selector: (state) => state.agentId));

      client
          .agent('ops')
          .addMessage(const UserMessage(id: 'u1', content: 'Hi'));
      await tester.pumpAndSettle();

      expect(heard, isEmpty);
    });

    testWidgets('keeps a change not yet heard across a new selector', (
      tester,
    ) async {
      // A parent that builds a new selector each time, and here changes
      // the state while building, before the stream delivers the change.
      Widget parent({required bool change}) => Builder(
        builder: (context) {
          if (change) {
            client.agent('ops').setSharedState(const SharedState({'count': 1}));
          }
          return build(selector: (state) => state.sharedState);
        },
      );
      await tester.pumpWidget(parent(change: false));
      await tester.pumpWidget(parent(change: true));
      await tester.pumpAndSettle();

      expect(heard, [
        const SharedState({'count': 1}),
      ]);
    });

    testWidgets('stops listening when removed', (tester) async {
      await tester.pumpWidget(build());
      await tester.pumpWidget(const SizedBox());

      client.agent('ops').setSharedState(const SharedState({'count': 1}));
      await tester.pumpAndSettle();

      expect(heard, isEmpty);
    });
  });
}
