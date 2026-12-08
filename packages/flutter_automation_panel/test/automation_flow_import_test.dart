import 'dart:convert';
import 'dart:io';

import 'package:flutter_automation_mock/flutter_automation_mock.dart';
import 'package:flutter_automation_mock/mock_catalogue.dart';
import 'package:flutter_automation_panel/flutter_automation_panel.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_utils/sample_panel.dart';

const _fixturePath = 'test/fixtures/exported_flow.json';
const _fixtureFlowName = 'exportedLogin';

final class _Count {
  final int count;

  const _Count(this.count);

  Map<String, Object?> toJson() => {'count': count};
}

final class _Note {
  final String? note;

  const _Note(this.note);

  Map<String, Object?> toJson() => {if (note != null) 'note': note};
}

final _noteSection = MockSection<_Note>(
  name: 'notes',
  title: const AutomationLocalizedText({'en': 'Notes'}),
  fromJson: (json) => _Note(json['note'] as String?),
);

final _countSection = MockSection<_Count>(
  name: 'items',
  title: const AutomationLocalizedText({'en': 'Items'}),
  fromJson: (json) => _Count(json['count'] as int? ?? 0),
);

late Directory _directory;
late AutomationStateStore _store;

void main() {
  group('Automation Flow Import Tests', () {
    setUp(() {
      _directory = Directory.systemTemp.createTempSync('flow_import');
      _store = AutomationStateStore(_directory.path);
    });
    tearDown(() => _directory.deleteSync(recursive: true));
    _importText_should_acceptTheExportedFlowFixture();
    _importText_should_rejectATextThatIsNoJson();
    _importText_should_rejectAnotherVersion();
    _importText_should_rejectACatalogueWithNoFlow();
    _importText_should_rejectAFlowNamedLikeABuildFlow();
    _importText_should_rejectAScenarioThatBreaksASection();
    _importText_should_rejectAnInvalidFlowName();
    _importText_should_replaceTheFlowOfTheSameName();
    _importText_should_rejectAFileOfSeveralFlows();
    _merge_should_addTheImportedFlowsInTheirGroup();
    _merge_should_skipAnImportedFlowOfABuildName();
    _merge_should_workOverAnEmptyCatalogue();
    _merge_should_leaveOutAFileThatDoesNotRead();
    _merge_should_joinTheDateFormatsOfTheImportedFiles();
    _merge_should_giveTheCatalogueWithoutAStore();
    _listStored_should_nameAFileThatDoesNotRead();
    _importText_should_rejectAMissingTarget();
    _importText_should_acceptATargetWithADataTail();
    _importText_should_acceptTargetsInsideDescendantAndAncestor();
    _importText_should_rejectAMissingTargetInsideDescendant();
    _importText_should_skipAValueKeyOfAnotherForm();
    _importText_should_notCheckTargetsWithoutTargetIds();
    _importText_should_rejectAnUnknownSection();
    _importText_should_acceptTheTransportKeys();
    _importText_should_rejectAnUnknownSetting();
    _merge_should_skipAStoredFlowWhoseTargetVanished();
    _merge_should_skipAStoredFlowWhoseSettingVanished();
    _listStored_should_giveTheAppOfEachReadableFile();
    _importText_should_listMissingTargetsAndKeysTogether();
    _importText_should_acceptANullableSettingThatNoProfileWrites();
    _importText_should_rejectAValueKeyPastTheDotBoundary();
    _importText_should_saveAFlowWithoutStepsAsAPreset();
    _importText_should_rejectMixedVariants();
    _importText_should_rejectAPresetNameOfATesterPreset();
    _importText_should_rejectAPresetNameOfABuildFlow();
    _importText_should_replaceTheImportedPresetOfTheSameName();
    _importText_should_rejectAPresetWithAMissingKey();
    _listStored_should_readAFileWithoutStepsOfImportedAsAPreset();
    _listStored_should_giveTheReasonOfAnUnavailableFlow();
    _importText_should_replaceAFileWithoutStepsOfTheName();
    _importText_should_replaceAFlowByAPresetOfTheName();
    _importText_should_replaceAPresetByAFlowOfTheName();
  });
}

String _fixtureText() => File(_fixturePath).readAsStringSync();

String _catalogueText(List<AutomationCatalogueFlow> flows, {int? version}) {
  final json = AutomationCatalogue(flows: flows).toJson();

  return jsonEncode({...json, 'version': ?version});
}

AutomationCatalogueFlow _flow(
  String name, {
  Map<String, Object?> scenario = const {},
}) {
  return AutomationCatalogueFlow(
    name: name,
    variants: [
      AutomationCatalogueVariant(
        name: 'main',
        scenario: scenario,
        steps: const [AutomationCatalogueStep(label: 'Open', action: 'tap')],
      ),
    ],
  );
}

AutomationCatalogueFlow _presetFlow(
  String name, {
  Map<String, Object?> scenario = const {},
}) {
  return AutomationCatalogueFlow(
    name: name,
    variants: [AutomationCatalogueVariant(name: 'main', scenario: scenario)],
  );
}

final _sections = [authSection, _countSection, _noteSection];

Future<AutomationFlowImportResult> _import(
  String text, {
  AutomationCatalogue catalogue = const AutomationCatalogue(),
  Set<String>? targetIds,
}) {
  return AutomationFlowImport.importText(
    text,
    store: _store,
    catalogue: catalogue,
    sections: _sections,
    targetIds: targetIds,
  );
}

AutomationCatalogueFlow _flowWithFinders(
  String name,
  List<Map<String, Object?>> finders, {
  Map<String, Object?> scenario = const {},
}) {
  return AutomationCatalogueFlow(
    name: name,
    variants: [
      AutomationCatalogueVariant(
        name: 'main',
        scenario: scenario,
        steps: [
          for (final finder in finders)
            AutomationCatalogueStep(
              label: 'step',
              action: 'tap',
              finder: finder,
            ),
        ],
      ),
    ],
  );
}

Map<String, Object?> _byKey(String key) => {'by': 'valueKey', 'value': key};

void _importText_should_acceptTheExportedFlowFixture() {
  test('importText should accept the exported flow fixture', () async {
    final result = await _import(_fixtureText());

    expect(result.isSaved, isTrue);
    expect(result.name, _fixtureFlowName);
    expect(await _store.listImportedFlows(), [_fixtureFlowName]);
  });
}

void _importText_should_rejectATextThatIsNoJson() {
  test('importText should reject a text that is no JSON', () async {
    final text = await _import('not json');
    final list = await _import('[1, 2]');

    expect(text.failure, AutomationFlowImportFailure.notJson);
    expect(list.failure, AutomationFlowImportFailure.notJson);
    expect(await _store.listImportedFlows(), isEmpty);
  });
}

void _importText_should_rejectAnotherVersion() {
  test('importText should reject another version', () async {
    final result = await _import(_catalogueText([_flow('a')], version: 1));

    expect(result.failure, AutomationFlowImportFailure.otherVersion);
    expect(await _store.listImportedFlows(), isEmpty);
  });
}

void _importText_should_rejectACatalogueWithNoFlow() {
  test('importText should reject a catalogue with no flow', () async {
    final result = await _import(_catalogueText(const []));

    expect(result.failure, AutomationFlowImportFailure.flowCount);
  });
}

void _importText_should_rejectAFlowNamedLikeABuildFlow() {
  test('importText should reject a flow named like a build flow', () async {
    final result = await _import(
      _catalogueText([_flow('login')]),
      catalogue: sampleCatalogue,
    );

    expect(result.failure, AutomationFlowImportFailure.nameTaken);
    expect(result.subject, 'login');
    expect(await _store.listImportedFlows(), isEmpty);
  });
}

void _importText_should_rejectAScenarioThatBreaksASection() {
  test('importText should reject a scenario that breaks a section', () async {
    final result = await _import(
      _catalogueText([
        _flow(
          'b',
          scenario: const {
            'items': {'count': 'many'},
          },
        ),
      ]),
    );

    expect(result.failure, AutomationFlowImportFailure.brokenScenario);
    expect(result.subject, 'b/main');
    expect(await _store.listImportedFlows(), isEmpty);
  });
}

void _importText_should_rejectAnInvalidFlowName() {
  test('importText should reject an invalid flow name', () async {
    final result = await _import(_catalogueText([_flow('a/b')]));

    expect(result.failure, AutomationFlowImportFailure.invalidName);
    expect(await _store.listImportedFlows(), isEmpty);
  });
}

void _importText_should_replaceTheFlowOfTheSameName() {
  test('importText should replace the flow of the same name', () async {
    await _import(
      _catalogueText([
        _flow(
          'a',
          scenario: const {
            'items': {'count': 1},
          },
        ),
      ]),
    );

    final result = await _import(
      _catalogueText([
        _flow(
          'a',
          scenario: const {
            'items': {'count': 2},
          },
        ),
      ]),
      catalogue: await AutomationFlowImport.merge(
        const AutomationCatalogue(),
        store: _store,
        sections: _sections,
        targetIds: null,
      ),
    );

    final stored = AutomationCatalogue.fromJson(
      await _store.readImportedFlow('a'),
    );

    expect(result.isSaved, isTrue);
    expect(await _store.listImportedFlows(), ['a']);
    expect(stored.flows.single.variants.single.scenario, {
      'items': {'count': 2},
    });
  });
}

void _importText_should_rejectAFileOfSeveralFlows() {
  test('importText should reject a file of several flows', () async {
    final result = await _import(_catalogueText([_flow('b'), _flow('a')]));

    expect(result.failure, AutomationFlowImportFailure.flowCount);
    expect(await _store.listImportedFlows(), isEmpty);
  });
}

void _merge_should_addTheImportedFlowsInTheirGroup() {
  test('merge should add the imported flows in their group', () async {
    await _import(_fixtureText());

    final merged = await AutomationFlowImport.merge(
      sampleCatalogue,
      store: _store,
      sections: _sections,
      targetIds: null,
    );

    final imported = merged.flows.firstWhere(
      (flow) => flow.name == _fixtureFlowName,
    );

    expect(merged.flows.length, sampleCatalogue.flows.length + 1);
    expect(imported.group, AutomationFlowImport.groupName);
    expect(imported.variants.length, 2);
    expect(imported.fork?.branches.length, 2);
    expect(merged.groups.map((group) => group.name), [
      ...sampleCatalogue.groups.map((group) => group.name),
      'Imported',
    ]);
    expect(await _listSkipped(merged, store: _store, targetIds: null), isEmpty);
  });
}

void _merge_should_skipAnImportedFlowOfABuildName() {
  test('merge should skip an imported flow of a build name', () async {
    await _import(_fixtureText());

    final upgraded = AutomationCatalogue(
      groups: sampleCatalogue.groups,
      flows: [
        ...sampleCatalogue.flows,
        AutomationCatalogueFlow(
          name: _fixtureFlowName,
          group: 'account',
          variants: [AutomationCatalogueVariant(name: 'build')],
        ),
      ],
    );

    final merged = await AutomationFlowImport.merge(
      upgraded,
      store: _store,
      sections: _sections,
      targetIds: null,
    );

    final named = merged.flows.where((flow) => flow.name == _fixtureFlowName);

    expect(named.length, 1);
    expect(named.single.variants.single.name, 'build');
    expect(
      merged.groups.map((group) => group.name),
      isNot(contains('Imported')),
    );
    expect(await _listSkipped(merged, store: _store, targetIds: null), [
      _fixtureFlowName,
    ]);
  });
}

void _merge_should_workOverAnEmptyCatalogue() {
  test('merge should work over an empty catalogue', () async {
    final empty = await AutomationFlowImport.merge(
      const AutomationCatalogue(),
      store: _store,
      sections: _sections,
      targetIds: null,
    );

    await _import(_fixtureText());

    final merged = await AutomationFlowImport.merge(
      const AutomationCatalogue(),
      store: _store,
      sections: _sections,
      targetIds: null,
    );

    expect(empty.flows, isEmpty);
    expect(merged.flows.map((flow) => flow.name), [_fixtureFlowName]);
    expect(merged.groups.map((group) => group.name), ['Imported']);
  });
}

void _merge_should_leaveOutAFileThatDoesNotRead() {
  test('merge should leave out a file that does not read', () async {
    await _store.saveImportedFlow('broken', const {'version': 1});

    final merged = await AutomationFlowImport.merge(
      const AutomationCatalogue(),
      store: _store,
      sections: _sections,
      targetIds: null,
    );

    expect(merged.flows, isEmpty);
  });
}

void _merge_should_joinTheDateFormatsOfTheImportedFiles() {
  test('merge should join the date formats of the imported files', () async {
    await _store.saveImportedFlow(
      'dated',
      AutomationCatalogue(
        flows: [_flow('dated')],
        dateFormats: const {'short': 'dd.MM', 'long': 'yyyy'},
        dateValueKeys: const {'birth': 'short', 'since': 'long'},
      ).toJson(),
    );

    final merged = await AutomationFlowImport.merge(
      const AutomationCatalogue(
        dateFormats: {'long': 'build'},
        dateValueKeys: {'since': 'build'},
      ),
      store: _store,
      sections: _sections,
      targetIds: null,
    );

    expect(merged.dateFormats, {'short': 'dd.MM', 'long': 'build'});
    expect(merged.dateValueKeys, {'birth': 'short', 'since': 'build'});
  });
}

void _merge_should_giveTheCatalogueWithoutAStore() {
  test('merge should give the catalogue without a store', () async {
    final merged = await AutomationFlowImport.merge(
      sampleCatalogue,
      store: null,
      sections: _sections,
      targetIds: null,
    );
    final skipped = await _listSkipped(
      sampleCatalogue,
      store: null,
      targetIds: null,
    );

    expect(merged, same(sampleCatalogue));
    expect(skipped, isEmpty);
  });
}

void _listStored_should_nameAFileThatDoesNotRead() {
  test('listStored should name a file that does not read', () async {
    await _import(_fixtureText());
    await _store.saveImportedFlow('broken', const {'version': 1});

    final merged = await AutomationFlowImport.merge(
      const AutomationCatalogue(),
      store: _store,
      sections: _sections,
      targetIds: null,
    );

    expect(await _listSkipped(merged, store: _store, targetIds: null), [
      'broken',
    ]);
  });
}

Future<List<String>> _listSkipped(
  AutomationCatalogue catalogue, {
  required AutomationStateStore? store,
  required Set<String>? targetIds,
}) async {
  final stored = await AutomationFlowImport.listStored(
    catalogue,
    store: store,
    sections: _sections,
    targetIds: targetIds,
  );

  return [
    for (final flow in stored.flows)
      if (!flow.isAvailable) flow.name,
  ];
}

const _targetIds = {'login.button.signIn', 'parcels.tile.parcel'};

Future<AutomationFlowImportResult> _importFlow(AutomationCatalogueFlow flow) {
  return _import(_catalogueText([flow]), targetIds: _targetIds);
}

void _importText_should_rejectAMissingTarget() {
  test('importText should reject a missing target', () async {
    final result = await _importFlow(
      _flowWithFinders('a', [
        _byKey('login.button.signIn'),
        _byKey('login.button.gone'),
        _byKey('login.field.alsoGone'),
      ]),
    );

    expect(result.failure, AutomationFlowImportFailure.missingInBuild);
    expect(result.subject, 'targets: login.button.gone, login.field.alsoGone');
    expect(await _store.listImportedFlows(), isEmpty);
  });
}

void _importText_should_acceptATargetWithADataTail() {
  test('importText should accept a target with a data tail', () async {
    final result = await _importFlow(
      _flowWithFinders('a', [_byKey('parcels.tile.parcel.303')]),
    );

    expect(result.isSaved, isTrue);
  });
}

void _importText_should_acceptTargetsInsideDescendantAndAncestor() {
  test('importText should accept known targets inside relations', () async {
    final result = await _importFlow(
      _flowWithFinders('a', [
        {
          'by': 'descendant',
          'of': _byKey('parcels.tile.parcel.1'),
          'matching': _byKey('login.button.signIn'),
        },
      ]),
    );

    expect(result.isSaved, isTrue);
  });
}

void _importText_should_rejectAMissingTargetInsideDescendant() {
  test('importText should reject a missing target inside a relation', () async {
    final descendant = await _importFlow(
      _flowWithFinders('a', [
        {
          'by': 'descendant',
          'of': _byKey('parcels.tile.parcel.1'),
          'matching': _byKey('login.button.gone'),
        },
      ]),
    );
    final ancestor = await _importFlow(
      _flowWithFinders('b', [
        {
          'by': 'ancestor',
          'of': _byKey('login.field.gone'),
          'matching': _byKey('parcels.tile.parcel.1'),
        },
      ]),
    );

    expect(descendant.failure, AutomationFlowImportFailure.missingInBuild);
    expect(descendant.subject, 'targets: login.button.gone');
    expect(ancestor.failure, AutomationFlowImportFailure.missingInBuild);
    expect(ancestor.subject, 'targets: login.field.gone');
  });
}

void _importText_should_skipAValueKeyOfAnotherForm() {
  test('importText should skip a value key of another form', () async {
    final result = await _importFlow(
      _flowWithFinders('a', [
        _byKey('messaging:mock-order-9001'),
        _byKey('login.phone'),
      ]),
    );

    expect(result.isSaved, isTrue);
  });
}

void _importText_should_notCheckTargetsWithoutTargetIds() {
  test('importText should not check targets without target ids', () async {
    final result = await _import(
      _catalogueText([
        _flowWithFinders('a', [_byKey('login.button.gone')]),
      ]),
    );

    expect(result.isSaved, isTrue);
  });
}

void _importText_should_rejectAnUnknownSection() {
  test('importText should reject an unknown section', () async {
    final result = await _import(
      _catalogueText([
        _flow(
          'a',
          scenario: const {
            'wallet': {'count': 1},
            'zeta': 1,
          },
        ),
      ]),
    );

    expect(result.failure, AutomationFlowImportFailure.missingInBuild);
    expect(result.subject, 'mock keys: wallet, zeta');
    expect(await _store.listImportedFlows(), isEmpty);
  });
}

void _importText_should_acceptTheTransportKeys() {
  test('importText should accept the transport keys', () async {
    final result = await _import(
      _catalogueText([
        _flow(
          'a',
          scenario: const {
            'latency': 'slow',
            'latencySeed': 1,
            'failures': <Object?>[],
            'latencies': <String, Object?>{},
          },
        ),
      ]),
    );

    expect(result.isSaved, isTrue);
  });
}

void _importText_should_rejectAnUnknownSetting() {
  test('importText should reject an unknown setting', () async {
    final result = await _import(
      _catalogueText([
        _flow(
          'a',
          scenario: const {
            'items': {'count': 1, 'gone': true},
          },
        ),
      ]),
    );

    expect(result.failure, AutomationFlowImportFailure.missingInBuild);
    expect(result.subject, 'mock keys: items.gone');
  });
}

Future<AutomationCatalogue> _mergeStored(
  AutomationCatalogueFlow flow, {
  required Set<String>? targetIds,
}) async {
  await _store.saveImportedFlow(
    flow.name,
    AutomationCatalogue(flows: [flow]).toJson(),
  );

  return AutomationFlowImport.merge(
    const AutomationCatalogue(),
    store: _store,
    sections: _sections,
    targetIds: targetIds,
  );
}

void _merge_should_skipAStoredFlowWhoseTargetVanished() {
  test('merge should skip a stored flow whose target vanished', () async {
    final flow = _flowWithFinders('a', [_byKey('login.button.gone')]);

    final merged = await _mergeStored(flow, targetIds: _targetIds);
    final unchecked = await _mergeStored(flow, targetIds: null);

    expect(merged.flows, isEmpty);
    expect(await _listSkipped(merged, store: _store, targetIds: _targetIds), [
      'a',
    ]);
    expect(unchecked.flows.map((flow) => flow.name), ['a']);
  });
}

void _merge_should_skipAStoredFlowWhoseSettingVanished() {
  test('merge should skip a stored flow whose setting vanished', () async {
    final merged = await _mergeStored(
      _flow(
        'a',
        scenario: const {
          'items': {'gone': true},
        },
      ),
      targetIds: null,
    );

    expect(merged.flows, isEmpty);
    expect(await _listSkipped(merged, store: _store, targetIds: null), ['a']);
  });
}

void _listStored_should_giveTheAppOfEachReadableFile() {
  test('listStored should give the app of each readable file', () async {
    await _store.saveImportedFlow(
      'recorded',
      AutomationCatalogue(
        flows: [_flow('recorded')],
        app: const AutomationCatalogueApp(version: '0.5.49', build: '254'),
      ).toJson(),
    );
    await _store.saveImportedFlow(
      'unknown',
      AutomationCatalogue(flows: [_flow('unknown')]).toJson(),
    );
    await _store.saveImportedFlow('broken', const {'version': 1});

    final stored = await AutomationFlowImport.listStored(
      const AutomationCatalogue(),
      store: _store,
      sections: _sections,
      targetIds: null,
    );

    final apps = {for (final flow in stored.flows) flow.name: flow.app};

    expect(apps.keys, unorderedEquals(['recorded', 'unknown', 'broken']));
    expect(apps['recorded']?.label, '0.5.49+254');
    expect(apps['unknown'], isNull);
    expect(apps['broken'], isNull);
  });
}

void _importText_should_listMissingTargetsAndKeysTogether() {
  test('importText should list missing targets and keys together', () async {
    final result = await _import(
      _catalogueText([
        _flowWithFinders(
          'a',
          [_byKey('login.button.gone'), _byKey('login.field.alsoGone')],
          scenario: const {
            'items': {'count': 1, 'gone': true},
            'zeta': 1,
          },
        ),
      ]),
      targetIds: _targetIds,
    );

    expect(result.failure, AutomationFlowImportFailure.missingInBuild);
    expect(
      result.subject,
      'targets: login.button.gone, login.field.alsoGone; '
      'mock keys: items.gone, zeta',
    );
  });
}

void _importText_should_acceptANullableSettingThatNoProfileWrites() {
  test(
    'importText should accept a nullable setting no profile writes',
    () async {
      final result = await _import(
        _catalogueText([
          _flow(
            'a',
            scenario: const {
              'notes': {'note': 'hello'},
            },
          ),
        ]),
      );

      expect(result.isSaved, isTrue);
    },
  );
}

void _importText_should_rejectAValueKeyPastTheDotBoundary() {
  test('importText should reject a value key past the dot boundary', () async {
    final sibling = await _importFlow(
      _flowWithFinders('a', [_byKey('parcels.tile.parcelX')]),
    );
    final other = await _importFlow(
      _flowWithFinders('b', [_byKey('parcels.tile.gone.1')]),
    );

    expect(sibling.failure, AutomationFlowImportFailure.missingInBuild);
    expect(sibling.subject, 'targets: parcels.tile.parcelX');
    expect(other.failure, AutomationFlowImportFailure.missingInBuild);
    expect(other.subject, 'targets: parcels.tile.gone.1');
  });
}

const _recordedApp = AutomationCatalogueApp(version: '0.5.49', build: '254');

void _importText_should_saveAFlowWithoutStepsAsAPreset() {
  test('importText should save a flow without steps as a preset', () async {
    final text = jsonEncode(
      AutomationCatalogue(
        flows: [
          _presetFlow(
            'signedIn',
            scenario: const {
              'items': {'count': 3},
            },
          ),
        ],
        app: _recordedApp,
      ).toJson(),
    );

    final result = await _import(text);

    expect(result.isSaved, isTrue);
    expect(result.kind, AutomationFlowImportKind.preset);
    expect(result.name, 'signedIn');
    expect(await _store.listImportedFlows(), isEmpty);
    expect(await _store.listImportedPresets(), ['signedIn']);
    expect(await _store.readImportedPreset('signedIn'), {
      'app': {'version': '0.5.49', 'build': '254'},
      'scenario': {
        'items': {'count': 3},
      },
    });
  });
}

void _importText_should_rejectMixedVariants() {
  test('importText should reject mixed variants', () async {
    final withSteps = _flow('a').variants.single;
    final mixed = AutomationCatalogueFlow(
      name: 'a',
      variants: [
        withSteps,
        AutomationCatalogueVariant(name: 'bare'),
      ],
    );
    final bare = AutomationCatalogueFlow(
      name: 'b',
      variants: [
        AutomationCatalogueVariant(name: 'one'),
        AutomationCatalogueVariant(name: 'two'),
      ],
    );

    final mixedResult = await _import(_catalogueText([mixed]));
    final bareResult = await _import(_catalogueText([bare]));

    expect(mixedResult.failure, AutomationFlowImportFailure.mixedVariants);
    expect(mixedResult.subject, 'a');
    expect(bareResult.failure, AutomationFlowImportFailure.mixedVariants);
    expect(await _store.listImportedFlows(), isEmpty);
    expect(await _store.listImportedPresets(), isEmpty);
  });
}

void _importText_should_rejectAPresetNameOfATesterPreset() {
  test('importText should reject a preset name of a tester preset', () async {
    await _store.savePreset('mine', const {});

    final result = await _import(_catalogueText([_presetFlow('mine')]));

    expect(result.failure, AutomationFlowImportFailure.presetNameTaken);
    expect(result.subject, 'mine');
    expect(await _store.listImportedPresets(), isEmpty);
  });
}

void _importText_should_rejectAPresetNameOfABuildFlow() {
  test('importText should reject a preset name of a build flow', () async {
    final result = await _import(
      _catalogueText([_presetFlow('login')]),
      catalogue: sampleCatalogue,
    );

    expect(result.failure, AutomationFlowImportFailure.nameTaken);
    expect(await _store.listImportedPresets(), isEmpty);
  });
}

void _importText_should_replaceTheImportedPresetOfTheSameName() {
  test('importText should replace the imported preset of the name', () async {
    await _import(
      _catalogueText([
        _presetFlow(
          'p',
          scenario: const {
            'items': {'count': 1},
          },
        ),
      ]),
    );

    final result = await _import(
      _catalogueText([
        _presetFlow(
          'p',
          scenario: const {
            'items': {'count': 2},
          },
        ),
      ]),
    );
    final stored = await _store.readImportedPreset('p');

    expect(result.isSaved, isTrue);
    expect(await _store.listImportedPresets(), ['p']);
    expect(stored['scenario'], {
      'items': {'count': 2},
    });
  });
}

void _importText_should_rejectAPresetWithAMissingKey() {
  test('importText should reject a preset with a missing key', () async {
    final result = await _import(
      _catalogueText([
        _presetFlow(
          'p',
          scenario: const {
            'items': {'gone': true},
          },
        ),
      ]),
    );

    expect(result.failure, AutomationFlowImportFailure.missingInBuild);
    expect(result.subject, 'mock keys: items.gone');
    expect(await _store.listImportedPresets(), isEmpty);
  });
}

void _listStored_should_readAFileWithoutStepsOfImportedAsAPreset() {
  test('listStored should read a file without steps as a preset', () async {
    await _store.saveImportedFlow(
      'legacy',
      AutomationCatalogue(
        flows: [
          _presetFlow(
            'legacy',
            scenario: const {
              'items': {'count': 4},
            },
          ),
        ],
        app: _recordedApp,
      ).toJson(),
    );
    await _store.saveImportedPreset('own', {
      'app': {'version': '1.0.0'},
      'scenario': {
        'items': {'count': 5},
      },
    });
    await _store.saveImportedFlow(
      'steps',
      AutomationCatalogue(flows: [_flow('steps')]).toJson(),
    );

    final stored = await AutomationFlowImport.listStored(
      const AutomationCatalogue(),
      store: _store,
      sections: _sections,
      targetIds: null,
    );

    expect(stored.flows.map((flow) => flow.name), ['steps']);
    expect(stored.presets.map((preset) => preset.name), ['legacy', 'own']);
    expect(stored.presets.first.isFlowFile, isTrue);
    expect(stored.presets.first.app?.label, '0.5.49+254');
    expect(stored.presets.first.scenario, {
      'items': {'count': 4},
    });
    expect(stored.presets.last.isFlowFile, isFalse);
    expect(stored.presets.last.app?.version, '1.0.0');
    expect(stored.presets.last.scenario, {
      'items': {'count': 5},
    });
  });
}

void _listStored_should_giveTheReasonOfAnUnavailableFlow() {
  test('listStored should give the reason of an unavailable flow', () async {
    await _store.saveImportedFlow(
      'taken',
      AutomationCatalogue(flows: [_flow('taken')]).toJson(),
    );
    await _store.saveImportedFlow(
      'targets',
      AutomationCatalogue(
        flows: [
          _flowWithFinders('targets', [_byKey('login.button.gone')]),
        ],
      ).toJson(),
    );
    await _store.saveImportedFlow(
      'keys',
      AutomationCatalogue(
        flows: [
          _flow(
            'keys',
            scenario: const {
              'items': {'gone': true},
            },
          ),
        ],
      ).toJson(),
    );
    await _store.saveImportedFlow('broken', const {'version': 1});
    await _store.saveImportedFlow(
      'fine',
      AutomationCatalogue(flows: [_flow('fine')]).toJson(),
    );

    final stored = await AutomationFlowImport.listStored(
      AutomationCatalogue(
        flows: [
          AutomationCatalogueFlow(
            name: 'taken',
            variants: [AutomationCatalogueVariant(name: 'build')],
          ),
        ],
      ),
      store: _store,
      sections: _sections,
      targetIds: _targetIds,
    );

    final reasons = {
      for (final flow in stored.flows) flow.name: flow.unavailableReason,
    };

    expect(reasons['fine'], isNull);
    expect(reasons['taken']?.kind, AutomationFlowUnavailableKind.nameTaken);
    expect(
      reasons['targets']?.kind,
      AutomationFlowUnavailableKind.missingInBuild,
    );
    expect(reasons['targets']?.targets, ['login.button.gone']);
    expect(reasons['targets']?.keys, isEmpty);
    expect(reasons['keys']?.keys, ['items.gone']);
    expect(reasons['keys']?.targets, isEmpty);
    expect(reasons['broken']?.kind, AutomationFlowUnavailableKind.unreadable);
    expect(
      stored.flows.firstWhere((flow) => flow.name == 'broken').flow,
      isNull,
    );
    expect(
      stored.flows.firstWhere((flow) => flow.name == 'fine').isAvailable,
      isTrue,
    );
  });
}

void _importText_should_replaceAFileWithoutStepsOfTheName() {
  test('importText should replace a 0.18.0 file without steps of the '
      'name', () async {
    await _store.saveImportedFlow(
      'p',
      AutomationCatalogue(flows: [_presetFlow('p')]).toJson(),
    );

    final result = await _import(_catalogueText([_presetFlow('p')]));

    expect(result.isSaved, isTrue);
    expect(await _store.listImportedFlows(), isEmpty);
    expect(await _store.listImportedPresets(), ['p']);
  });
}

void _importText_should_replaceAFlowByAPresetOfTheName() {
  test('importText should delete the flow file of a preset name', () async {
    await _import(_catalogueText([_flow('a')]));

    final result = await _import(_catalogueText([_presetFlow('a')]));

    expect(result.kind, AutomationFlowImportKind.preset);
    expect(await _store.listImportedFlows(), isEmpty);
    expect(await _store.listImportedPresets(), ['a']);
  });
}

void _importText_should_replaceAPresetByAFlowOfTheName() {
  test('importText should delete the preset file of a flow name', () async {
    await _import(_catalogueText([_presetFlow('a')]));

    final result = await _import(_catalogueText([_flow('a')]));

    expect(result.kind, AutomationFlowImportKind.flow);
    expect(await _store.listImportedPresets(), isEmpty);
    expect(await _store.listImportedFlows(), ['a']);
  });
}
