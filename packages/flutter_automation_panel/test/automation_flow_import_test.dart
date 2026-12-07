import 'dart:convert';
import 'dart:io';

import 'package:flutter_automation_mock/flutter_automation_mock.dart';
import 'package:flutter_automation_mock/mock_catalogue.dart';
import 'package:flutter_automation_panel/flutter_automation_panel.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_utils/sample_panel.dart';

const _fixturePath = 'test/fixtures/exported_flow.json';
const _fixtureFlowName = 'exportedLogin';

final _countSection = MockSection<int>(
  name: 'items',
  title: const AutomationLocalizedText({'en': 'Items'}),
  fromJson: (json) => json['count'] as int? ?? 0,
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
    _listSkipped_should_nameAFileThatDoesNotRead();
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
    variants: [AutomationCatalogueVariant(name: 'main', scenario: scenario)],
  );
}

Future<AutomationFlowImportResult> _import(
  String text, {
  AutomationCatalogue catalogue = const AutomationCatalogue(),
}) {
  return AutomationFlowImport.importText(
    text,
    store: _store,
    catalogue: catalogue,
    sections: [authSection, _countSection],
  );
}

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
    expect(
      await AutomationFlowImport.listSkipped(merged, store: _store),
      isEmpty,
    );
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

    final merged = await AutomationFlowImport.merge(upgraded, store: _store);

    final named = merged.flows.where((flow) => flow.name == _fixtureFlowName);

    expect(named.length, 1);
    expect(named.single.variants.single.name, 'build');
    expect(
      merged.groups.map((group) => group.name),
      isNot(contains('Imported')),
    );
    expect(await AutomationFlowImport.listSkipped(merged, store: _store), [
      _fixtureFlowName,
    ]);
  });
}

void _merge_should_workOverAnEmptyCatalogue() {
  test('merge should work over an empty catalogue', () async {
    final empty = await AutomationFlowImport.merge(
      const AutomationCatalogue(),
      store: _store,
    );

    await _import(_fixtureText());

    final merged = await AutomationFlowImport.merge(
      const AutomationCatalogue(),
      store: _store,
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
    );
    final skipped = await AutomationFlowImport.listSkipped(
      sampleCatalogue,
      store: null,
    );

    expect(merged, same(sampleCatalogue));
    expect(skipped, isEmpty);
  });
}

void _listSkipped_should_nameAFileThatDoesNotRead() {
  test('listSkipped should name a file that does not read', () async {
    await _import(_fixtureText());
    await _store.saveImportedFlow('broken', const {'version': 1});

    final merged = await AutomationFlowImport.merge(
      const AutomationCatalogue(),
      store: _store,
    );

    expect(await AutomationFlowImport.listSkipped(merged, store: _store), [
      'broken',
    ]);
  });
}
