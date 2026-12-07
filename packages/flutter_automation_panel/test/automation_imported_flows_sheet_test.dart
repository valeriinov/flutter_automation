import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_automation_mock/flutter_automation_mock.dart';
import 'package:flutter_automation_mock/mock_catalogue.dart';
import 'package:flutter_automation_panel/flutter_automation_panel.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_utils/sample_panel.dart';

const _fixturePath = 'test/fixtures/exported_flow.json';
const _fixtureFlowName = 'exportedLogin';

void main() {
  group('Automation Imported Flows Sheet Tests', () {
    _automationImportedFlowsSheet_should_importTheFlowOfTheClipboard();
    _automationImportedFlowsSheet_should_showTheReasonOfARejection();
    _automationImportedFlowsSheet_should_deleteAnImportedFlow();
    _automationImportedFlowsSheet_should_hideChooseFileWithoutAPicker();
    _automationImportedFlowsSheet_should_importTheTextOfTheChosenFile();
    _automationImportedFlowsSheet_should_markAFlowTheBuildHides();
    _automationImportedFlowsSheet_should_markAFileThatDoesNotRead();
    _automationImportedFlowsSheet_should_exitTheWalkOfTheDeletedFlow();
    _automationImportedFlowsSheet_should_keepTheWalkOfABuildFlow();
    _automationFlowsPage_should_hideImportWithoutAStateStore();
    _automationPanel_should_leaveImportOutOfTheStatusRow();
  });
}

void _automationImportedFlowsSheet_should_importTheFlowOfTheClipboard() {
  testWidgets('AutomationImportedFlowsSheet should import the clipboard', (
    tester,
  ) async {
    final sample = await _pumpSheet(tester, clipboard: _fixtureText());

    await tester.tap(find.text(sampleStrings.pasteFlow));
    await _settle(tester, until: find.text(_fixtureFlowName));

    expect(find.text(_fixtureFlowName), findsOneWidget);
    expect(sample.isRestartRequired.value, isTrue);
    expect(await _listImported(tester, sample), [_fixtureFlowName]);
  });
}

void _automationImportedFlowsSheet_should_showTheReasonOfARejection() {
  testWidgets('AutomationImportedFlowsSheet should show the rejection', (
    tester,
  ) async {
    final sample = await _pumpSheet(tester, clipboard: 'not json');

    await tester.tap(find.text(sampleStrings.pasteFlow));
    await _settle(tester, until: find.text(sampleStrings.importNotJson));

    expect(find.text(sampleStrings.importNotJson), findsOneWidget);
    expect(sample.isRestartRequired.value, isFalse);
    expect(await _listImported(tester, sample), isEmpty);
  });
}

void _automationImportedFlowsSheet_should_deleteAnImportedFlow() {
  testWidgets('AutomationImportedFlowsSheet should delete a flow', (
    tester,
  ) async {
    final sample = await _pumpSheet(
      tester,
      arrange: (sample) => _saveFlow(sample, _fixtureFlowName),
      until: find.text(_fixtureFlowName),
    );

    expect(find.text(_fixtureFlowName), findsOneWidget);

    await tester.tap(find.byTooltip(sampleStrings.deleteImportedFlow));
    await tester.pumpAndSettle();
    await tester.tap(find.text(sampleStrings.delete));
    await _settle(tester, until: find.text(sampleStrings.noImportedFlows));

    expect(find.text(_fixtureFlowName), findsNothing);
    expect(find.text(sampleStrings.noImportedFlows), findsOneWidget);
    expect(sample.isRestartRequired.value, isTrue);
    expect(await _listImported(tester, sample), isEmpty);
  });
}

void _automationImportedFlowsSheet_should_hideChooseFileWithoutAPicker() {
  testWidgets('AutomationImportedFlowsSheet should hide Choose file', (
    tester,
  ) async {
    await _pumpSheet(tester);

    expect(find.text(sampleStrings.chooseFile), findsNothing);
  });
}

void _automationImportedFlowsSheet_should_importTheTextOfTheChosenFile() {
  testWidgets('AutomationImportedFlowsSheet should import the chosen file', (
    tester,
  ) async {
    final sample = await _pumpSheet(
      tester,
      onPickFile: (_) async => _fixtureText(),
    );

    await tester.tap(find.text(sampleStrings.chooseFile));
    await _settle(tester, until: find.text(_fixtureFlowName));

    expect(find.text(_fixtureFlowName), findsOneWidget);
    expect(sample.isRestartRequired.value, isTrue);
  });
}

void _automationImportedFlowsSheet_should_markAFlowTheBuildHides() {
  testWidgets('AutomationImportedFlowsSheet should mark a skipped flow', (
    tester,
  ) async {
    await _pumpSheet(
      tester,
      arrange: (sample) async {
        await _saveFlow(sample, 'itemCreate');
        await _saveFlow(sample, _fixtureFlowName);
      },
      until: find.text(_fixtureFlowName),
    );

    expect(find.text(sampleStrings.importedFlowSkipped), findsOneWidget);
  });
}

void _automationImportedFlowsSheet_should_markAFileThatDoesNotRead() {
  testWidgets('AutomationImportedFlowsSheet should mark a broken file', (
    tester,
  ) async {
    await _pumpSheet(
      tester,
      arrange: (sample) async {
        await sample.mock.stateStore?.saveImportedFlow('broken', const {
          'version': 1,
        });
      },
      until: find.text('broken'),
    );

    expect(find.text(sampleStrings.importedFlowSkipped), findsOneWidget);
  });
}

void _automationImportedFlowsSheet_should_exitTheWalkOfTheDeletedFlow() {
  testWidgets('AutomationImportedFlowsSheet should exit the walk on delete', (
    tester,
  ) async {
    final sample = await _pumpSheet(
      tester,
      arrange: (sample) async {
        await _saveFlow(sample, _fixtureFlowName);
        await sample.mock.saveWalk(
          const AutomationWalkProgress(flow: _fixtureFlowName, variant: 'main'),
        );
      },
      until: find.text(_fixtureFlowName),
    );

    expect(sample.controller.walk?.flow, _fixtureFlowName);

    await tester.tap(find.byTooltip(sampleStrings.deleteImportedFlow));
    await tester.pumpAndSettle();
    await tester.tap(find.text(sampleStrings.delete));
    await _settle(tester, until: find.text(sampleStrings.noImportedFlows));

    expect(sample.controller.walk, isNull);
  });
}

void _automationImportedFlowsSheet_should_keepTheWalkOfABuildFlow() {
  testWidgets(
    'AutomationImportedFlowsSheet should keep the walk of a build flow',
    (tester) async {
      final sample = await _pumpSheet(
        tester,
        arrange: (sample) async {
          await _saveFlow(sample, 'itemCreate');
          await sample.mock.saveWalk(
            const AutomationWalkProgress(flow: 'itemCreate', variant: 'a'),
          );
        },
        until: find.text(sampleStrings.importedFlowSkipped),
      );

      await tester.tap(find.byTooltip(sampleStrings.deleteImportedFlow));
      await tester.pumpAndSettle();
      await tester.tap(find.text(sampleStrings.delete));
      await _settle(tester, until: find.text(sampleStrings.noImportedFlows));

      expect(sample.controller.walk?.flow, 'itemCreate');
    },
  );
}

void _automationFlowsPage_should_hideImportWithoutAStateStore() {
  testWidgets('AutomationFlowsPage should hide Import without a state store', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = const Size(780, 1688);

    addTearDown(tester.view.reset);

    final sample = await createSamplePanel(tester, hasStateStore: false);

    await tester.pumpWidget(
      hostApp(child: panelHost(sample, const AutomationPanel())),
    );
    await tester.pumpAndSettle();

    expect(find.text(sampleStrings.flowSearchHint), findsOneWidget);
    expect(find.text(sampleStrings.importFlows), findsNothing);
  });
}

void _automationPanel_should_leaveImportOutOfTheStatusRow() {
  testWidgets('AutomationPanel should leave Import out of the status row', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = const Size(780, 1688);

    addTearDown(tester.view.reset);

    final sample = await createSamplePanel(tester);

    await tester.pumpWidget(
      hostApp(child: panelHost(sample, const AutomationPanel(initialTab: 1))),
    );
    await tester.pumpAndSettle();

    expect(find.text(sampleStrings.presets), findsOneWidget);
    expect(find.text(sampleStrings.importFlows), findsNothing);
  });
}

String _fixtureText() => File(_fixturePath).readAsStringSync();

Future<void> _saveFlow(SamplePanel sample, String name) async {
  final flow = AutomationCatalogueFlow(
    name: name,
    variants: [AutomationCatalogueVariant(name: 'main')],
  );

  await sample.mock.stateStore?.saveImportedFlow(
    name,
    AutomationCatalogue(flows: [flow]).toJson(),
  );
}

Future<List<String>> _listImported(
  WidgetTester tester,
  SamplePanel sample,
) async {
  final names = await tester.runAsync(
    () =>
        sample.mock.stateStore?.listImportedFlows() ?? Future.value(<String>[]),
  );

  return names ?? const [];
}

/// Waits on the real clock until [until] shows. The sheet reads and writes
/// real files, and the time of that depends on the load of the machine.
Future<void> _settle(WidgetTester tester, {required Finder until}) async {
  for (int round = 0; round < 500 && !tester.any(until); round += 1) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }

  await tester.pumpAndSettle();
}

void _mockClipboard(WidgetTester tester, String text) {
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async => call.method == 'Clipboard.getData' ? {'text': text} : null,
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
}

Future<SamplePanel> _pumpSheet(
  WidgetTester tester, {
  String clipboard = '',
  Future<String?> Function(BuildContext context)? onPickFile,
  Future<void> Function(SamplePanel sample)? arrange,
  Finder? until,
}) async {
  tester.view.devicePixelRatio = 2;
  tester.view.physicalSize = const Size(780, 1688);

  addTearDown(tester.view.reset);
  _mockClipboard(tester, clipboard);

  final sample = await createSamplePanel(tester, onPickFile: onPickFile);

  await tester.runAsync(() => arrange?.call(sample) ?? Future<void>.value());
  await tester.pumpWidget(
    hostApp(child: panelHost(sample, const AutomationPanel())),
  );
  await tester.tap(find.text(sampleStrings.importFlows));
  await _settle(tester, until: until ?? find.text(sampleStrings.pasteFlow));

  return sample;
}
