import 'package:flutter_automation_mock/mock_catalogue.dart';
import 'package:flutter_automation_panel/src/panel/automation_flow_unavailable_reason.dart';

/// {@category Utils}
///
/// An imported flow file of the state store, as
/// `AutomationFlowImport.listStored` reads it.
final class AutomationStoredFlow {
  /// Name of the flow file.
  final String name;

  /// The flow of the file, in the `Imported` group. Missing when the file
  /// does not read.
  final AutomationCatalogueFlow? flow;

  /// The app the file names, missing when the file names none or does not
  /// read.
  final AutomationCatalogueApp? app;

  /// Why the panel does not offer the flow to start, missing when it does.
  final AutomationFlowUnavailableReason? unavailableReason;

  const AutomationStoredFlow({
    required this.name,
    required this.flow,
    required this.app,
    required this.unavailableReason,
  });

  /// Whether the panel offers the flow to start.
  bool get isAvailable => unavailableReason == null;
}
