import 'package:flutter_automation_mock/mock_catalogue.dart';

/// {@category Utils}
///
/// An imported preset of the state store, as `AutomationFlowImport.listStored`
/// reads it.
final class AutomationStoredPreset {
  /// Name of the preset file.
  final String name;

  /// The scenario JSON the preset applies.
  final Map<String, Object?> scenario;

  /// The app the file names, missing when the file names none.
  final AutomationCatalogueApp? app;

  /// Whether the preset comes from a file of `imported/`, where a file with
  /// no steps reads as a preset, and not from `imported_presets/`.
  final bool isFlowFile;

  const AutomationStoredPreset({
    required this.name,
    required this.scenario,
    required this.app,
    this.isFlowFile = false,
  });
}
