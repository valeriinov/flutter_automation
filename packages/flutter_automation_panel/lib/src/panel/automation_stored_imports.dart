import 'package:flutter_automation_panel/src/panel/automation_stored_flow.dart';
import 'package:flutter_automation_panel/src/panel/automation_stored_preset.dart';

/// {@category Utils}
///
/// What the state store holds of imports: the flow files and the preset files.
final class AutomationStoredImports {
  /// The flow files, sorted by name.
  final List<AutomationStoredFlow> flows;

  /// The preset files, sorted by name.
  final List<AutomationStoredPreset> presets;

  const AutomationStoredImports({
    this.flows = const [],
    this.presets = const [],
  });
}
