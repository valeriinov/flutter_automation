import 'package:flutter_automation_mock/mock_catalogue.dart';

/// {@category Utils}
///
/// An imported flow file of the state store, as
/// `AutomationFlowImport.listStored` reads it.
final class AutomationStoredFlow {
  /// Name of the flow file.
  final String name;

  /// Whether `AutomationFlowImport.merge` leaves the flow out of the
  /// catalogue.
  final bool isSkipped;

  /// The app the file names, missing when the file names none or does not
  /// read.
  final AutomationCatalogueApp? app;

  /// Whether the file reads as a catalogue.
  final bool isReadable;

  const AutomationStoredFlow({
    required this.name,
    required this.isSkipped,
    required this.app,
    required this.isReadable,
  });
}
