import 'dart:convert';

import 'package:collection/collection.dart';
import 'package:flutter_automation_mock/flutter_automation_mock.dart';
import 'package:flutter_automation_mock/mock_catalogue.dart';

/// {@category Utils}
///
/// Why [AutomationFlowImport.importText] rejects a text.
enum AutomationFlowImportFailure {
  /// The text is no JSON object.
  notJson,

  /// The catalogue has no `version` or one this build does not read.
  otherVersion,

  /// The catalogue holds no flow or more than one.
  flowCount,

  /// The flow has a name that cannot name a file.
  invalidName,

  /// The flow has the name of a flow of this build.
  nameTaken,

  /// A scenario of a variant breaks the read of a section of the mock.
  brokenScenario,
}

/// {@category Utils}
///
/// What [AutomationFlowImport.importText] did with a text.
final class AutomationFlowImportResult {
  /// Name of the flow the text saved, missing after a rejection.
  final String? name;

  /// Why the import rejected the text, missing after a save.
  final AutomationFlowImportFailure? failure;

  /// What the failure names: the flow, `flow/variant` for a broken scenario,
  /// empty for the other failures.
  final String subject;

  const AutomationFlowImportResult.saved(String this.name)
    : failure = null,
      subject = '';

  const AutomationFlowImportResult.rejected(this.failure, [this.subject = ''])
    : name = null;

  /// Whether the import saved the text.
  bool get isSaved => failure == null;
}

/// {@category Utils}
///
/// Brings a flow from a file or a text into an app.
///
/// The import checks the text and keeps one file per flow in the state store.
/// The panel starts with the stored flows added to its catalogue.
///
/// A flow file is a catalogue of version 2 with one flow.
abstract final class AutomationFlowImport {
  /// Name of the group that holds the imported flows.
  static const groupName = 'Imported';

  static const _group = AutomationCatalogueGroup(
    name: groupName,
    title: {'en': 'Imported'},
  );

  /// Checks [text] and saves its flow as an imported flow of [store].
  /// The new file replaces the file of the flow of the same name.
  ///
  /// The [catalogue] parameter is the catalogue of the build. A flow of it
  /// outside the [groupName] group keeps its name. The [sections] parameter
  /// lists the sections of the mock. Each scenario of the text must read
  /// through them. A rejected text saves no file.
  static Future<AutomationFlowImportResult> importText(
    String text, {
    required AutomationStateStore store,
    required AutomationCatalogue catalogue,
    required List<MockSection<Object?>> sections,
  }) async {
    final AutomationCatalogue parsed;

    try {
      parsed = AutomationCatalogue.fromJson(_decode(text));
    } on FormatException {
      return const AutomationFlowImportResult.rejected(
        AutomationFlowImportFailure.notJson,
      );
    } on AutomationCatalogueVersionException {
      return const AutomationFlowImportResult.rejected(
        AutomationFlowImportFailure.otherVersion,
      );
    }

    final rejection = _check(parsed, catalogue, sections);

    if (rejection != null) {
      return rejection;
    }

    final flow = parsed.flows.single;

    await store.saveImportedFlow(
      flow.name,
      AutomationCatalogue(
        flows: [flow],
        dateFormats: parsed.dateFormats,
        dateValueKeys: parsed.dateValueKeys,
      ).toJson(),
    );

    return AutomationFlowImportResult.saved(flow.name);
  }

  /// Adds the imported flows of [store] to [catalogue] in the [groupName]
  /// group.
  ///
  /// A flow of [catalogue] wins over an imported flow of the same name.
  /// The merge drops that imported flow and each stored file that does not
  /// read.
  /// The date formats of the imported files join those of [catalogue], which
  /// wins on a shared key. A `null` [store] gives [catalogue].
  static Future<AutomationCatalogue> merge(
    AutomationCatalogue catalogue, {
    required AutomationStateStore? store,
  }) async {
    if (store == null) {
      return catalogue;
    }

    final flows = [...catalogue.flows];
    final added = <AutomationCatalogueFlow>[];
    final dateFormats = <String, String>{};
    final dateValueKeys = <String, String>{};

    for (final name in await store.listImportedFlows()) {
      final stored = _tryRead(await store.readImportedFlow(name));

      for (final flow in stored?.flows ?? const <AutomationCatalogueFlow>[]) {
        if (!flows.any((other) => other.name == flow.name)) {
          flows.add(flow);
          added.add(_inGroup(flow));
          dateFormats.addAll(stored?.dateFormats ?? const {});
          dateValueKeys.addAll(stored?.dateValueKeys ?? const {});
        }
      }
    }

    if (added.isEmpty) {
      return catalogue;
    }

    return AutomationCatalogue(
      areas: catalogue.areas,
      groups: [
        ...catalogue.groups,
        if (!catalogue.groups.any((group) => group.name == groupName)) _group,
      ],
      flows: [...catalogue.flows, ...added],
      dateFormats: {...dateFormats, ...catalogue.dateFormats},
      dateValueKeys: {...dateValueKeys, ...catalogue.dateValueKeys},
    );
  }

  /// Names of the imported flows of [store] that the [merge] result [merged]
  /// does not hold. A flow of the build has the same name, or the file does
  /// not read. A `null` [store] gives no name.
  static Future<List<String>> listSkipped(
    AutomationCatalogue merged, {
    required AutomationStateStore? store,
  }) async {
    if (store == null) {
      return const [];
    }

    final skipped = <String>[];

    for (final name in await store.listImportedFlows()) {
      final stored = _tryRead(await store.readImportedFlow(name));

      if (stored == null || _isBuildFlow(merged, name)) {
        skipped.add(name);
      }
    }

    return skipped;
  }

  static Map<String, Object?> _decode(String text) {
    final json = jsonDecode(text);

    if (json is! Map<String, Object?>) {
      throw const FormatException('The text is no JSON object.');
    }

    return json;
  }

  static AutomationFlowImportResult? _check(
    AutomationCatalogue parsed,
    AutomationCatalogue catalogue,
    List<MockSection<Object?>> sections,
  ) {
    if (parsed.flows.length != 1) {
      return const AutomationFlowImportResult.rejected(
        AutomationFlowImportFailure.flowCount,
      );
    }

    final flow = parsed.flows.single;

    if (!AutomationStateStore.isPlainFileName(flow.name)) {
      return AutomationFlowImportResult.rejected(
        AutomationFlowImportFailure.invalidName,
        flow.name,
      );
    }

    if (_isBuildFlow(catalogue, flow.name)) {
      return AutomationFlowImportResult.rejected(
        AutomationFlowImportFailure.nameTaken,
        flow.name,
      );
    }

    final broken = _findBrokenVariant(flow, sections);

    if (broken != null) {
      return AutomationFlowImportResult.rejected(
        AutomationFlowImportFailure.brokenScenario,
        '${flow.name}/$broken',
      );
    }

    return null;
  }

  static bool _isBuildFlow(AutomationCatalogue catalogue, String name) {
    return catalogue.flows.any(
      (flow) => flow.name == name && flow.group != groupName,
    );
  }

  static String? _findBrokenVariant(
    AutomationCatalogueFlow flow,
    List<MockSection<Object?>> sections,
  ) {
    return flow.variants
        .firstWhereOrNull((variant) => _isBroken(variant, sections))
        ?.name;
  }

  static bool _isBroken(
    AutomationCatalogueVariant variant,
    List<MockSection<Object?>> sections,
  ) {
    try {
      for (final section in sections) {
        section.read(variant.scenario);
      }

      return false;
    } on Object {
      return true;
    }
  }

  static AutomationCatalogue? _tryRead(Map<String, Object?> json) {
    try {
      return AutomationCatalogue.fromJson(json);
    } on AutomationCatalogueVersionException {
      return null;
    }
  }

  static AutomationCatalogueFlow _inGroup(AutomationCatalogueFlow flow) {
    return AutomationCatalogueFlow(
      name: flow.name,
      group: groupName,
      title: flow.title,
      subtitle: flow.subtitle,
      defaultVariant: flow.defaultVariant,
      variants: flow.variants,
      fork: flow.fork,
    );
  }
}
