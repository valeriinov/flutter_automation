/// {@category Utils}
///
/// What makes an imported flow unavailable.
enum AutomationFlowUnavailableKind {
  /// The build has a flow of the same name.
  nameTaken,

  /// The flow names a target or a mock key that the build lacks.
  missingInBuild,

  /// The file does not read as a catalogue.
  unreadable,
}

/// {@category Utils}
///
/// Why the panel does not offer a stored flow to start: the [kind] and, for a
/// flow that needs what the build lacks, the missing [targets] and [keys].
final class AutomationFlowUnavailableReason {
  /// What makes the flow unavailable.
  final AutomationFlowUnavailableKind kind;

  /// The target ids of the flow that the build lacks, sorted.
  final List<String> targets;

  /// The scenario keys of the flow that the mock of the build lacks, sorted.
  final List<String> keys;

  const AutomationFlowUnavailableReason({
    required this.kind,
    this.targets = const [],
    this.keys = const [],
  });

  /// The missing targets and keys as one text, such as
  /// `targets: a, b; mock keys: section.key`. Empty when nothing is missing.
  String get missing {
    return [
      if (targets.isNotEmpty) 'targets: ${targets.join(', ')}',
      if (keys.isNotEmpty) 'mock keys: ${keys.join(', ')}',
    ].join('; ');
  }
}
