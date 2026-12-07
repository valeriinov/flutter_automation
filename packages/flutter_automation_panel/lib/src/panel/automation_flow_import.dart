import 'dart:convert';

import 'package:collection/collection.dart';
import 'package:flutter_automation_mock/flutter_automation_mock.dart';
import 'package:flutter_automation_mock/mock_catalogue.dart';
import 'package:flutter_automation_panel/src/panel/automation_flow_compatibility.dart';
import 'package:flutter_automation_panel/src/panel/automation_stored_flow.dart';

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

  /// A step names a target, or a scenario names a mock key, that the build
  /// lacks.
  missingInBuild,
}

/// {@category Utils}
///
/// What [AutomationFlowImport.importText] did with a text.
final class AutomationFlowImportResult {
  /// Name of the flow the text saved, missing after a rejection.
  final String? name;

  /// Why the import rejected the text, missing after a save.
  final AutomationFlowImportFailure? failure;

  /// What the failure names. A broken scenario names `flow/variant`. Missing
  /// what the build lacks name the sorted target ids and the sorted mock
  /// keys, as `targets a, b; mock keys section.key`. The other failures name
  /// the flow or nothing.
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
  /// lists the sections of the mock. Each scenario of the text must name only
  /// their sections and settings, and must read through them. The [targetIds]
  /// parameter lists the target ids of the build. Each target id of a step
  /// must be one of them or continue one after a dot. The check of the
  /// targets runs only when [targetIds] is not `null`. A rejected text saves
  /// no file.
  static Future<AutomationFlowImportResult> importText(
    String text, {
    required AutomationStateStore store,
    required AutomationCatalogue catalogue,
    required List<MockSection<Object?>> sections,
    required Set<String>? targetIds,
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

    final rejection = _check(parsed, catalogue, sections, targetIds);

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
        app: parsed.app,
      ).toJson(),
    );

    return AutomationFlowImportResult.saved(flow.name);
  }

  /// Adds the imported flows of [store] to [catalogue] in the [groupName]
  /// group.
  ///
  /// A flow of [catalogue] wins over an imported flow of the same name.
  /// The merge drops that imported flow and each stored file that does not
  /// read. It also drops an imported flow that names a target outside
  /// [targetIds] or a key outside [sections]. The check of the targets runs
  /// only when [targetIds] is not `null`.
  /// The date formats of the imported files join those of [catalogue], which
  /// wins on a shared key. A `null` [store] gives [catalogue].
  static Future<AutomationCatalogue> merge(
    AutomationCatalogue catalogue, {
    required AutomationStateStore? store,
    required List<MockSection<Object?>> sections,
    required Set<String>? targetIds,
  }) async {
    if (store == null) {
      return catalogue;
    }

    final sectionsByName = AutomationFlowCompatibility.indexSections(sections);
    final flows = [...catalogue.flows];
    final added = <AutomationCatalogueFlow>[];
    final dateFormats = <String, String>{};
    final dateValueKeys = <String, String>{};

    for (final name in await store.listImportedFlows()) {
      final stored = _tryRead(await store.readImportedFlow(name));

      for (final flow in stored?.flows ?? const <AutomationCatalogueFlow>[]) {
        if (!flows.any((other) => other.name == flow.name) &&
            _isCompatible(flow, sectionsByName, targetIds)) {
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

  /// The imported files of [store], each with its name, whether [merge]
  /// leaves it out of [catalogue], and the app it names.
  ///
  /// [merge] leaves a flow out in three cases. A flow of the build has the
  /// same name. The flow names a target outside [targetIds] or a key outside
  /// [sections]. The file does not read. A `null` [store] gives no file.
  static Future<List<AutomationStoredFlow>> listStored(
    AutomationCatalogue catalogue, {
    required AutomationStateStore? store,
    required List<MockSection<Object?>> sections,
    required Set<String>? targetIds,
  }) async {
    if (store == null) {
      return const [];
    }

    final sectionsByName = AutomationFlowCompatibility.indexSections(sections);
    final files = <AutomationStoredFlow>[];

    for (final name in await store.listImportedFlows()) {
      final stored = _tryRead(await store.readImportedFlow(name));

      files.add(
        AutomationStoredFlow(
          name: name,
          isSkipped: _isSkipped(
            stored,
            name,
            catalogue,
            sectionsByName,
            targetIds,
          ),
          app: stored?.app,
          isReadable: stored != null,
        ),
      );
    }

    return files;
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
    Set<String>? targetIds,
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

    final missing = _describeMissing(flow, sections, targetIds);

    if (missing.isNotEmpty) {
      return AutomationFlowImportResult.rejected(
        AutomationFlowImportFailure.missingInBuild,
        missing,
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

  static String _describeMissing(
    AutomationCatalogueFlow flow,
    List<MockSection<Object?>> sections,
    Set<String>? targetIds,
  ) {
    final targets = targetIds == null
        ? const <String>[]
        : AutomationFlowCompatibility.findMissingTargets(flow, targetIds);
    final keys = AutomationFlowCompatibility.findMissingKeys(
      flow,
      AutomationFlowCompatibility.indexSections(sections),
    );

    return [
      if (targets.isNotEmpty) 'targets ${targets.join(', ')}',
      if (keys.isNotEmpty) 'mock keys ${keys.join(', ')}',
    ].join('; ');
  }

  static bool _isBuildFlow(AutomationCatalogue catalogue, String name) {
    return catalogue.flows.any(
      (flow) => flow.name == name && flow.group != groupName,
    );
  }

  static bool _isSkipped(
    AutomationCatalogue? stored,
    String name,
    AutomationCatalogue catalogue,
    Map<String, MockSection<Object?>> sectionsByName,
    Set<String>? targetIds,
  ) {
    return stored == null ||
        _isBuildFlow(catalogue, name) ||
        !stored.flows.every(
          (flow) => _isCompatible(flow, sectionsByName, targetIds),
        );
  }

  static bool _isCompatible(
    AutomationCatalogueFlow flow,
    Map<String, MockSection<Object?>> sectionsByName,
    Set<String>? targetIds,
  ) {
    final hasMissingTargets =
        targetIds != null &&
        AutomationFlowCompatibility.findMissingTargets(
          flow,
          targetIds,
        ).isNotEmpty;

    return !hasMissingTargets &&
        AutomationFlowCompatibility.findMissingKeys(
          flow,
          sectionsByName,
        ).isEmpty;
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
