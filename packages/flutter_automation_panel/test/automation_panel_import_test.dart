import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_automation_mock/flutter_automation_mock.dart';
import 'package:flutter_automation_mock/mock_catalogue.dart';
import 'package:flutter_automation_panel/flutter_automation_panel.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_utils/sample_panel.dart';

const _recordedApp = AutomationCatalogueApp(version: '0.5.49', build: '254');

void main() {
  group('Automation Panel Import Tests', () {
    _automationPanel_should_showTheImportIconOnEveryTab();
    _automationPanel_should_leaveTheImportIconOutOfANestedPage();
    _automationPanel_should_hideTheImportIconWithoutAStateStore();
    _automationPanel_should_importAFlowWithoutARestartAndTellItInAGreenSnack();
    _automationPanel_should_openTheMapOfTheImportedFlowFromTheSnack();
    _automationPanel_should_hideTheSnackWithTheOpenActionAfterItsDuration();
    _automationPanel_should_importAPresetAndOpenThePresetsSheet();
    _automationPanel_should_endTheWalkOfAFlowThatAPresetReplaces();
    _automationPanel_should_tellARejectionInARedSnack();
    _automationPanel_should_rejectMixedVariants();
    _automationPanel_should_rejectAPresetNameOfATesterPreset();
    _automationPanel_should_offerChooseFileOnlyWithAPicker();
    _automationPanel_should_importTheTextOfTheChosenFile();
    _automationPanel_should_showTheSnackInsideTheLauncherPanel();
  });
}

Future<SamplePanel> _pumpPanel(
  WidgetTester tester, {
  String clipboard = '',
  Future<String?> Function(BuildContext context)? onPickFile,
  bool hasStateStore = true,
  int initialTab = 0,
}) async {
  tester.view.devicePixelRatio = 2;
  tester.view.physicalSize = const Size(780, 1688);

  addTearDown(tester.view.reset);
  mockClipboard(tester, clipboard);

  final sample = await createSamplePanel(
    tester,
    onPickFile: onPickFile,
    hasStateStore: hasStateStore,
  );

  await tester.pumpWidget(
    hostApp(
      child: panelHost(
        sample,
        Navigator(
          onGenerateRoute: (_) => MaterialPageRoute<void>(
            builder: (_) => AutomationPanel(initialTab: initialTab),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();

  return sample;
}

Future<void> _pasteViaMenu(WidgetTester tester, Finder until) async {
  await tester.tap(find.byTooltip(sampleStrings.importTooltip));
  await tester.pumpAndSettle();
  await tester.tap(find.text(sampleStrings.pasteFlow));
  await settleUntil(tester, until);
}

SnackBar _readSnack(WidgetTester tester) {
  return tester.widget<SnackBar>(find.byType(SnackBar));
}

void _automationPanel_should_showTheImportIconOnEveryTab() {
  testWidgets('AutomationPanel should show the import icon on every tab', (
    tester,
  ) async {
    await _pumpPanel(tester);

    for (final tab in ['Flows', 'Sections', 'Log', 'Autorun']) {
      await tester.tap(find.text(tab).first);
      await tester.pumpAndSettle();

      expect(find.byTooltip(sampleStrings.importTooltip), findsOneWidget);
    }
  });
}

void _automationPanel_should_leaveTheImportIconOutOfANestedPage() {
  testWidgets('AutomationPanel should leave the import icon out of a nested '
      'page', (tester) async {
    await _pumpPanel(tester);
    await tester.tap(find.text('Sign-in and sign-up'));
    await tester.pumpAndSettle();

    expect(find.byTooltip(sampleStrings.back), findsOneWidget);
    expect(find.byTooltip(sampleStrings.importTooltip), findsNothing);
  });
}

void _automationPanel_should_hideTheImportIconWithoutAStateStore() {
  testWidgets('AutomationPanel should hide the import icon without a state '
      'store', (tester) async {
    await _pumpPanel(tester, hasStateStore: false);

    expect(find.byTooltip(sampleStrings.closePanel), findsOneWidget);
    expect(find.byTooltip(sampleStrings.importTooltip), findsNothing);
    expect(find.text(sampleStrings.allFilter), findsNothing);
  });
}

void
_automationPanel_should_importAFlowWithoutARestartAndTellItInAGreenSnack() {
  testWidgets('AutomationPanel should import a flow without a restart and '
      'tell it in a green snack', (tester) async {
    final sample = await _pumpPanel(
      tester,
      clipboard: flowFileText('exportedLogin', title: {'en': 'Open sign-in'}),
    );

    final added = sampleStrings.importedFlowAdded('Open sign-in');

    await _pasteViaMenu(tester, find.text(added));

    expect(find.text(added), findsOneWidget);
    expect(find.text(sampleStrings.openImported), findsOneWidget);
    expect(_readSnack(tester).backgroundColor, sampleTheme.success);
    expect(sample.isRestartRequired.value, isFalse);
    expect(sample.controller.importedFlows.single.name, 'exportedLogin');
    expect(find.text(sampleStrings.importedFilter(1)), findsOneWidget);
    expect(find.text('Open sign-in'), findsOneWidget);
  });
}

void _automationPanel_should_hideTheSnackWithTheOpenActionAfterItsDuration() {
  testWidgets('AutomationPanel should hide the snack with the Open action '
      'after its duration', (tester) async {
    await _pumpPanel(
      tester,
      clipboard: flowFileText('exportedLogin', title: {'en': 'Open sign-in'}),
    );

    final added = sampleStrings.importedFlowAdded('Open sign-in');

    await _pasteViaMenu(tester, find.text(added));

    expect(find.text(sampleStrings.openImported), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    expect(find.byType(SnackBar), findsNothing);
    expect(find.text(sampleStrings.openImported), findsNothing);
  });
}

void _automationPanel_should_openTheMapOfTheImportedFlowFromTheSnack() {
  testWidgets('AutomationPanel should open the map of the imported flow from '
      'the snack', (tester) async {
    await _pumpPanel(
      tester,
      clipboard: flowFileText(
        'exportedLogin',
        title: {'en': 'Open sign-in'},
        app: _recordedApp,
      ),
    );
    await _pasteViaMenu(
      tester,
      find.text(sampleStrings.importedFlowAdded('Open sign-in')),
    );
    await tester.tap(find.text(sampleStrings.openImported));
    await tester.pumpAndSettle();

    expect(find.byType(AutomationFlowMapPage), findsOneWidget);
    expect(
      find.text(sampleStrings.importedDetail('Recorded on 0.5.49 (254)')),
      findsOneWidget,
    );
    expect(find.text(sampleStrings.deleteImportedFlow), findsOneWidget);
  });
}

void _automationPanel_should_importAPresetAndOpenThePresetsSheet() {
  testWidgets('AutomationPanel should import a preset and open the Presets '
      'sheet', (tester) async {
    final sample = await _pumpPanel(
      tester,
      clipboard: flowFileText(
        'signedInState',
        steps: const [],
        scenario: const {
          'auth': {'codeDelay': 3},
        },
        app: _recordedApp,
      ),
    );

    final added = sampleStrings.importedPresetAdded('signedInState');

    await _pasteViaMenu(tester, find.text(added));

    expect(find.text(added), findsOneWidget);
    expect(_readSnack(tester).backgroundColor, sampleTheme.success);
    expect(sample.isRestartRequired.value, isFalse);
    expect(sample.controller.importedFlows, isEmpty);
    expect(sample.controller.importedPresets.single.name, 'signedInState');

    await tester.tap(find.text(sampleStrings.openImported));
    await tester.pumpAndSettle();

    expect(find.byType(AutomationPresetsSheet), findsOneWidget);
    expect(find.text('signedInState'), findsOneWidget);
  });
}

void _automationPanel_should_endTheWalkOfAFlowThatAPresetReplaces() {
  testWidgets('AutomationPanel should end the walk of a flow that a preset '
      'replaces', (tester) async {
    final sample = await _pumpPanel(
      tester,
      clipboard: flowFileText('imp', steps: const []),
    );

    await tester.runAsync(() async {
      await sample.store.saveImportedFlow(
        'imp',
        jsonDecode(flowFileText('imp')) as Map<String, Object?>,
      );
      await sample.controller.loadImported();
      await sample.mock.saveWalk(
        const AutomationWalkProgress(flow: 'imp', variant: 'main'),
      );
    });

    expect(sample.mock.walk?.flow, 'imp');

    await _pasteViaMenu(
      tester,
      find.text(sampleStrings.importedPresetAdded('imp')),
    );

    expect(sample.mock.walk, isNull);
    expect(sample.controller.importedFlows, isEmpty);
    expect(sample.controller.importedPresets.single.name, 'imp');
  });
}

void _automationPanel_should_tellARejectionInARedSnack() {
  testWidgets('AutomationPanel should tell a rejection in a red snack', (
    tester,
  ) async {
    final sample = await _pumpPanel(tester, clipboard: 'not json');

    final rejected = sampleStrings.importRejected(sampleStrings.importNotJson);

    await _pasteViaMenu(tester, find.text(rejected));

    expect(find.text(rejected), findsOneWidget);
    expect(find.text(sampleStrings.openImported), findsNothing);
    expect(_readSnack(tester).backgroundColor, sampleTheme.danger);
    expect(sample.isRestartRequired.value, isFalse);
    expect(sample.controller.importedFlows, isEmpty);
  });
}

void _automationPanel_should_rejectMixedVariants() {
  testWidgets('AutomationPanel should reject mixed variants', (tester) async {
    final mixed = AutomationCatalogue(
      flows: [
        AutomationCatalogueFlow(
          name: 'mixed',
          variants: [
            AutomationCatalogueVariant(
              name: 'withSteps',
              steps: const [
                AutomationCatalogueStep(label: 'Open', action: 'tap'),
              ],
            ),
            AutomationCatalogueVariant(name: 'bare'),
          ],
        ),
      ],
    );

    await _pumpPanel(tester, clipboard: _encode(mixed));

    final rejected = sampleStrings.importRejected(
      sampleStrings.importMixedVariants('mixed'),
    );

    await _pasteViaMenu(tester, find.text(rejected));

    expect(find.text(rejected), findsOneWidget);
  });
}

void _automationPanel_should_rejectAPresetNameOfATesterPreset() {
  testWidgets('AutomationPanel should reject a preset name of a tester '
      'preset', (tester) async {
    final sample = await _pumpPanel(
      tester,
      clipboard: flowFileText('mine', steps: const []),
    );

    await tester.runAsync(() => sample.store.savePreset('mine', const {}));

    final rejected = sampleStrings.importRejected(
      sampleStrings.importPresetNameTaken('mine'),
    );

    await _pasteViaMenu(tester, find.text(rejected));

    expect(find.text(rejected), findsOneWidget);
    expect(sample.controller.importedPresets, isEmpty);
  });
}

void _automationPanel_should_offerChooseFileOnlyWithAPicker() {
  testWidgets('AutomationPanel should offer Choose file only with a picker', (
    tester,
  ) async {
    await _pumpPanel(tester);
    await tester.tap(find.byTooltip(sampleStrings.importTooltip));
    await tester.pumpAndSettle();

    expect(find.text(sampleStrings.pasteFlow), findsOneWidget);
    expect(find.text(sampleStrings.chooseFile), findsNothing);
  });
}

void _automationPanel_should_importTheTextOfTheChosenFile() {
  testWidgets('AutomationPanel should import the text of the chosen file', (
    tester,
  ) async {
    final sample = await _pumpPanel(
      tester,
      onPickFile: (_) async => flowFileText('fromFile'),
    );

    await tester.tap(find.byTooltip(sampleStrings.importTooltip));
    await tester.pumpAndSettle();
    await tester.tap(find.text(sampleStrings.chooseFile));
    await settleUntil(
      tester,
      find.text(sampleStrings.importedFlowAdded('fromFile')),
    );

    expect(sample.controller.importedFlows.single.name, 'fromFile');
  });
}

void _automationPanel_should_showTheSnackInsideTheLauncherPanel() {
  testWidgets('AutomationPanel should show the snack inside the launcher '
      'panel', (tester) async {
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = const Size(780, 1688);

    addTearDown(tester.view.reset);
    mockClipboard(tester, 'not json');

    final sample = await createSamplePanel(tester);

    sample.controller
      ..isLauncherVisible = true
      ..openPanel();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AutomationPanelLauncher(
            controller: sample.controller,
            isVisible: true,
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final appScaffolds = find.descendant(
      of: find.byType(AutomationPanelLauncher),
      matching: find.byType(Scaffold),
    );
    final rejected = sampleStrings.importRejected(sampleStrings.importNotJson);

    await _pasteViaMenu(tester, find.text(rejected));

    final panelMessenger = ScaffoldMessenger.of(
      tester.element(find.byType(AutomationPanel)),
    );
    final appMessenger = ScaffoldMessenger.of(
      tester.element(find.byType(AutomationPanelLauncher)),
    );

    expect(appScaffolds, findsOneWidget);
    expect(panelMessenger, isNot(same(appMessenger)));
    expect(
      find.descendant(of: appScaffolds, matching: find.byType(SnackBar)),
      findsOneWidget,
    );
  });
}

String _encode(AutomationCatalogue catalogue) {
  return jsonEncode(catalogue.toJson());
}
