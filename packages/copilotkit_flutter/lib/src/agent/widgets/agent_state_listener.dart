/// @docImport 'package:copilotkit_flutter/src/agent/widgets/agent_state_builder.dart';
library;

import 'dart:async';

import 'package:copilotkit/copilotkit.dart';
import 'package:copilotkit_flutter/src/agent/widgets/copilot_agent_scope.dart';
import 'package:flutter/widgets.dart';

/// Calls [listener] when the part of the agent's state that [selector]
/// picks changes, without rebuilding [child].
///
/// Use it for what happens once per change, like showing an error or
/// moving the focus; use [AgentStateBuilder] to build from the state.
/// Reads the agent of the nearest [CopilotAgentScope]. The value the
/// selector picks when the widget mounts, when the agent changes or when
/// [selector] changes doesn't call [listener]. For example, show the error
/// of a failed run:
///
/// ```dart
/// AgentStateListener<Object?>(
///   selector: (state) => state.error,
///   listener: (context, error) {
///     if (error == null) return;
///     ScaffoldMessenger.of(context).showSnackBar(
///       SnackBar(content: Text('$error')),
///     );
///   },
///   child: const DocumentPanel(),
/// )
/// ```
class const AgentStateListener<T>({
  /// Picks the part of the state to listen to.
  required final T Function(CopilotAgentState state) selector,

  /// Called with each new value [selector] picks.
  required final void Function(BuildContext context, T value) listener,

  /// The subtree below this widget.
  required final Widget child,
  super.key,
}) extends StatefulWidget {
  /// Creates a widget that calls [listener] when the part of the agent
  /// state [selector] picks changes.
  this;

  @override
  State<AgentStateListener<T>> createState() => _AgentStateListenerState<T>();
}

class _AgentStateListenerState<T> extends State<AgentStateListener<T>> {
  CopilotAgent? _agent;
  StreamSubscription<CopilotAgentState>? _subscription;

  // The last state the stream delivered. The agent's state can already be
  // ahead of it, so a new selector picks from this one: a change still on
  // its way then calls the listener.
  late CopilotAgentState _state;
  late T _value;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final agent = CopilotAgentScope.of(context);
    if (agent == _agent) return;
    _agent = agent;
    _state = agent.state;
    _value = widget.selector(_state);
    unawaited(_subscription?.cancel());
    _subscription = agent.stream.listen(_onState);
  }

  @override
  void didUpdateWidget(AgentStateListener<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selector != oldWidget.selector) {
      _value = widget.selector(_state);
    }
  }

  void _onState(CopilotAgentState state) {
    _state = state;
    final value = widget.selector(state);
    if (value == _value) return;
    _value = value;
    widget.listener(context, value);
  }

  @override
  void dispose() {
    unawaited(_subscription?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
