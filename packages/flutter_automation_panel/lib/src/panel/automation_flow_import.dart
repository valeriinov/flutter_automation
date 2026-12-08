import 'dart:convert';

import 'package:collection/collection.dart';
import 'package:flutter_automation_mock/flutter_automation_mock.dart';
import 'package:flutter_automation_mock/mock_catalogue.dart';
import 'package:flutter_automation_panel/src/panel/automation_flow_compatibility.dart';
import 'package:flutter_automation_panel/src/panel/automation_flow_unavailable_reason.dart';
import 'package:flutter_automation_panel/src/panel/automation_stored_flow.dart';
import 'package:flutter_automation_panel/src/panel/automation_stored_imports.dart';
import 'package:flutter_automation_panel/src/panel/automation_stored_preset.dart';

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

  /// The file has a preset's name that a preset of the tester already holds.
  presetNameTaken,

  /// The flow is neither a flow with steps in each variant nor one variant
  /// without steps.
  mixedVariants,

  /// A scenario of a variant breaks the read of a section of the mock.
  brokenScenario,

  /// A step names a target, or a scenario names a mock key, that the build
  /// lacks.
  missingInBuild,
}

/// {@category Utils}
///
/// What a saved file is.
enum AutomationFlowImportKind {
  /// Each variant has steps: the file is a flow.
  flow,

  /// One variant has no steps: the file is a preset of its scenario.
  preset,
}

/// {@category Utils}
///
/// What [AutomationFlowImport.importText] did with a text.
final class AutomationFlowImportResult {
  /// Name of the flow or the preset the text saved, missing after a
  /// rejection.
  final String? name;

  /// What the text saved, missing after a rejection.
  final AutomationFlowImportKind? kind;

  /// Why the import rejected the text, missing after a save.
  final AutomationFlowImportFailure? failure;

  /// What the failure names. A broken scenario names `flow/variant`. Missing
  /// what the build lacks name the sorted target ids and the sorted mock
  /// keys, as `targets: a, b; mock keys: section.key`. The other failures
  /// name the flow or nothing.
  final String subject;

  const AutomationFlowImportResult.saved(
    String this.name,
    AutomationFlowImportKind this.kind,
  ) : failure = null,
      subject = '';

  const AutomationFlowImportResult.rejected(this.failure, [this.subject = ''])
    : name = null,
      kind = null;

  /// Whether the import saved the text.
  bool get isSaved => failure == null;
}

/// {@category Utils}
///
/// Brings a flow from a file or a text into an app.
///
/// The import checks the text and keeps one file per flow in the state store.
/// The panel starts with the stored flows added to its catalogue and reads
/// the stored files again after each import and each delete.
///
/// A file is a catalogue of version 2 with one flow. When each variant of the
/// flow has steps, the file is a flow and lands in `imported/`. When the flow
/// has one variant with no steps, the file is a preset of the scenario of that
/// variant and lands in `imported_presets/`. The import rejects a file of
/// another shape.
abstract final class AutomationFlowImport {
  /// Name of the group that holds the imported flows.
  static const groupName = 'Imported';

  static const _group = AutomationCatalogueGroup(
    name: groupName,
    title: {'en': 'Imported'},
  );

  /// Checks [text] and saves its flow as an imported flow of [store]. A flow
  /// with one variant and no steps saves its scenario as an imported preset.
  /// The new file replaces the file of the same name.
  ///
  /// A preset takes the name of its flow. A preset of the tester under that
  /// name rejects the text.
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

    final rejection = await _check(
      parsed,
      catalogue,
      store,
      sections,
      targetIds,
    );

    if (rejection != null) {
      return rejection;
    }

    final flow = parsed.flows.single;

    if (_isPresetFlow(flow)) {
      await store.saveImportedPreset(flow.name, {
        'app': ?parsed.app?.toJson(),
        'scenario': flow.variants.single.scenario,
      });
      await store.deleteImportedFlow(flow.name);

      return AutomationFlowImportResult.saved(
        flow.name,
        AutomationFlowImportKind.preset,
      );
    }

    await store.saveImportedFlow(
      flow.name,
      AutomationCatalogue(
        flows: [flow],
        dateFormats: parsed.dateFormats,
        dateValueKeys: parsed.dateValueKeys,
        app: parsed.app,
      ).toJson(),
    );
    await store.deleteImportedPreset(flow.name);

    return AutomationFlowImportResult.saved(
      flow.name,
      AutomationFlowImportKind.flow,
    );
  }

  /// Adds the `dateFormats` and `dateValueKeys` of the imported files of
  /// [store] to [catalogue].
  ///
  /// The player reads both from the catalogue of the panel definition, so a
  /// project passes the result as that catalogue. The pages read the imported
  /// flows from the controller, not from the catalogue.
  ///
  /// The result also holds the imported flows in the [groupName] group. A flow
  /// of [catalogue] wins over an imported flow of the same name. The merge
  /// drops that imported flow and each stored file that does not read. It also
  /// drops an imported flow that names a target outside [targetIds] or a key
  /// outside [sections]. The check of the targets runs only when [targetIds]
  /// is not `null`. [catalogue] wins on a shared date key. A `null` [store]
  /// gives [catalogue].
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
            _findMissing(flow, sectionsByName, targetIds) == null) {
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

  /// The imported files of [store]: the flow files and the preset files.
  ///
  /// A flow file gets an `unavailableReason` in three cases. A flow of the
  /// build has the same name. The flow names a target outside [targetIds] or a
  /// key outside [sections]. The file does not read. The check of the targets
  /// runs only when [targetIds] is not `null`.
  ///
  /// A file of `imported/` whose flow has one variant with no steps reads as a
  /// preset, with `isFlowFile` set. A `null` [store] gives no file.
  static Future<AutomationStoredImports> listStored(
    AutomationCatalogue catalogue, {
    required AutomationStateStore? store,
    required List<MockSection<Object?>> sections,
    required Set<String>? targetIds,
  }) async {
    if (store == null) {
      return const AutomationStoredImports();
    }

    final sectionsByName = AutomationFlowCompatibility.indexSections(sections);
    final flows = <AutomationStoredFlow>[];
    final presets = <AutomationStoredPreset>[];

    for (final name in await store.listImportedFlows()) {
      final stored = _tryRead(await store.readImportedFlow(name));
      final flow = stored?.flows.firstOrNull;

      if (stored != null && flow != null && _isPresetFlow(flow)) {
        presets.add(
          AutomationStoredPreset(
            name: name,
            scenario: flow.variants.single.scenario,
            app: stored.app,
            isFlowFile: true,
          ),
        );
      } else {
        flows.add(
          AutomationStoredFlow(
            name: name,
            flow: flow == null ? null : _inGroup(flow),
            app: stored?.app,
            unavailableReason: _describeUnavailable(
              flow,
              catalogue,
              sectionsByName,
              targetIds,
            ),
          ),
        );
      }
    }

    for (final name in await store.listImportedPresets()) {
      presets.add(_readPreset(name, await store.readImportedPreset(name)));
    }

    presets.sort((first, second) => first.name.compareTo(second.name));

    return AutomationStoredImports(flows: flows, presets: presets);
  }

  static Map<String, Object?> _decode(String text) {
    final json = jsonDecode(text);

    if (json is! Map<String, Object?>) {
      throw const FormatException('The text is no JSON object.');
    }

    return json;
  }

  static Future<AutomationFlowImportResult?> _check(
    AutomationCatalogue parsed,
    AutomationCatalogue catalogue,
    AutomationStateStore store,
    List<MockSection<Object?>> sections,
    Set<String>? targetIds,
  ) async {
    if (parsed.flows.length != 1) {
      return const AutomationFlowImportResult.rejected(
        AutomationFlowImportFailure.flowCount,
      );
    }

    final flow = parsed.flows.single;
    final shapeRejection = _checkShape(flow, catalogue);

    if (shapeRejection != null) {
      return shapeRejection;
    }

    if (_isPresetFlow(flow) &&
        (await store.listPresets()).contains(flow.name)) {
      return AutomationFlowImportResult.rejected(
        AutomationFlowImportFailure.presetNameTaken,
        flow.name,
      );
    }

    final missing = _findMissing(
      flow,
      AutomationFlowCompatibility.indexSections(sections),
      targetIds,
    );

    if (missing != null) {
      return AutomationFlowImportResult.rejected(
        AutomationFlowImportFailure.missingInBuild,
        missing.missing,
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

  static AutomationFlowImportResult? _checkShape(
    AutomationCatalogueFlow flow,
    AutomationCatalogue catalogue,
  ) {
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

    if (!_isStepFlow(flow) && !_isPresetFlow(flow)) {
      return AutomationFlowImportResult.rejected(
        AutomationFlowImportFailure.mixedVariants,
        flow.name,
      );
    }

    return null;
  }

  static bool _isBuildFlow(AutomationCatalogue catalogue, String name) {
    return catalogue.flows.any(
      (flow) => flow.name == name && flow.group != groupName,
    );
  }

  static AutomationFlowUnavailableReason? _describeUnavailable(
    AutomationCatalogueFlow? flow,
    AutomationCatalogue catalogue,
    Map<String, MockSection<Object?>> sectionsByName,
    Set<String>? targetIds,
  ) {
    if (flow == null) {
      return const AutomationFlowUnavailableReason(
        kind: AutomationFlowUnavailableKind.unreadable,
      );
    }

    if (_isBuildFlow(catalogue, flow.name)) {
      return const AutomationFlowUnavailableReason(
        kind: AutomationFlowUnavailableKind.nameTaken,
      );
    }

    return _findMissing(flow, sectionsByName, targetIds);
  }

  static AutomationFlowUnavailableReason? _findMissing(
    AutomationCatalogueFlow flow,
    Map<String, MockSection<Object?>> sectionsByName,
    Set<String>? targetIds,
  ) {
    final targets = targetIds == null
        ? const <String>[]
        : AutomationFlowCompatibility.findMissingTargets(flow, targetIds);
    final keys = AutomationFlowCompatibility.findMissingKeys(
      flow,
      sectionsByName,
    );

    if (targets.isEmpty && keys.isEmpty) {
      return null;
    }

    return AutomationFlowUnavailableReason(
      kind: AutomationFlowUnavailableKind.missingInBuild,
      targets: targets,
      keys: keys,
    );
  }

  static bool _isStepFlow(AutomationCatalogueFlow flow) {
    return flow.variants.isNotEmpty &&
        flow.variants.every((variant) => variant.steps.isNotEmpty);
  }

  static bool _isPresetFlow(AutomationCatalogueFlow flow) {
    return flow.variants.length == 1 && flow.variants.single.steps.isEmpty;
  }

  static AutomationStoredPreset _readPreset(
    String name,
    Map<String, Object?> json,
  ) {
    final app = json['app'];
    final scenario = json['scenario'];

    return AutomationStoredPreset(
      name: name,
      scenario: scenario is Map<String, Object?> ? scenario : const {},
      app: app is Map<String, Object?>
          ? AutomationCatalogueApp.fromJson(app)
          : null,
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
