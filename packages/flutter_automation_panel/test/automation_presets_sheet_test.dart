import 'package:flutter/material.dart';
import 'package:flutter_automation_mock/mock_catalogue.dart';
import 'package:flutter_automation_panel/flutter_automation_panel.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_utils/sample_panel.dart';

const _noRestartScenario = {
  'items': {'count': 3},
};
const _restartScenario = {
  'auth': {'isSignedInOnLaunch': true},
};

void main() {
  group('AutomationPresetsSheet Widget Tests', () {
    _automationPresetsSheet_should_listAnImportedPresetWithItsRecordedApp();
    _automationPresetsSheet_should_applyAnImportedPresetWithoutARestartKey();
    _automationPresetsSheet_should_askBeforeAnImportedPresetThatRestarts();
    _automationPresetsSheet_should_deleteAnImportedPreset();
    _automationPresetsSheet_should_listAFileOfImportedWithoutStepsAsAPreset();
  });
}

Future<SamplePanel> _pumpSheet(
  WidgetTester tester, {
  required Map<String, Object?> scenario,
  bool isFlowFile = false,
  VoidCallback? onClose,
}) async {
  tester.view.devicePixelRatio = 2;
  tester.view.physicalSize = const Size(780, 1688);

  addTearDown(tester.view.reset);

  final sample = await createSamplePanel(tester);

  final store = sample.store;

  await tester.runAsync(() async {
    if (isFlowFile) {
      await store.saveImportedFlow(
        'imp',
        AutomationCatalogue(
          flows: [
            AutomationCatalogueFlow(
              name: 'imp',
              variants: [
                AutomationCatalogueVariant(name: 'main', scenario: scenario),
              ],
            ),
          ],
          app: const AutomationCatalogueApp(version: '0.5.49', build: '254'),
        ).toJson(),
      );
    } else {
      await store.saveImportedPreset('imp', {
        'app': {'version': '0.5.49', 'build': '254'},
        'scenario': scenario,
      });
    }
  });
  await SamplePanel.reloadImported(tester, sample);
  await tester.pumpWidget(
    hostApp(
      child: panelHost(
        sample,
        AutomationPresetsSheet(
          controller: sample.controller,
          onClose: onClose ?? () {},
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();

  return sample;
}

void _automationPresetsSheet_should_listAnImportedPresetWithItsRecordedApp() {
  testWidgets('AutomationPresetsSheet should list an imported preset with its '
      'recorded app', (tester) async {
    await _pumpSheet(tester, scenario: _noRestartScenario);

    expect(find.text('imp'), findsOneWidget);
    expect(
      find.text(sampleStrings.importedDetail('Recorded on 0.5.49 (254)')),
      findsOneWidget,
    );
  });
}

void _automationPresetsSheet_should_applyAnImportedPresetWithoutARestartKey() {
  testWidgets('AutomationPresetsSheet should apply an imported preset without '
      'a restart key', (tester) async {
    int closed = 0;

    final sample = await _pumpSheet(
      tester,
      scenario: _noRestartScenario,
      onClose: () => closed += 1,
    );

    await tester.tap(find.text('imp'));
    await settleUntil(tester, find.byType(AutomationPresetsSheet));

    for (int round = 0; round < 500 && closed == 0; round += 1) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
    }

    expect(closed, 1);
    expect(find.text(sampleStrings.restartQuestion), findsNothing);
    expect(sample.mock.scenario.toJson()['items'], {'count': 3});
    expect(sample.controller.outcomeTitle, 'imp');
    expect(sample.isRestartRequired.value, isFalse);
  });
}

void _automationPresetsSheet_should_askBeforeAnImportedPresetThatRestarts() {
  testWidgets('AutomationPresetsSheet should ask before an imported preset '
      'that restarts', (tester) async {
    final sample = await _pumpSheet(tester, scenario: _restartScenario);

    await tester.tap(find.text('imp'));
    await settleUntil(tester, find.text(sampleStrings.appRestarts));

    expect(find.text(sampleStrings.applyPresetQuestion('imp')), findsOneWidget);
    expect(find.text(sampleStrings.appRestarts), findsOneWidget);
    expect(sample.mock.scenario.toJson()['auth'], isNull);

    await tester.tap(find.text(sampleStrings.apply));

    for (
      int round = 0;
      round < 500 && !sample.isRestartRequired.value;
      round += 1
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
    }

    expect(sample.mock.scenario.toJson()['auth'], {'isSignedInOnLaunch': true});
    expect(sample.isRestartRequired.value, isTrue);
  });
}

void _automationPresetsSheet_should_deleteAnImportedPreset() {
  testWidgets('AutomationPresetsSheet should delete an imported preset', (
    tester,
  ) async {
    final sample = await _pumpSheet(tester, scenario: _noRestartScenario);

    await tester.tap(find.byTooltip(sampleStrings.deletePreset));
    await tester.pumpAndSettle();
    await tester.tap(find.text(sampleStrings.delete));
    await settleWhile(tester, find.text('imp'));

    final names = await tester.runAsync(
      () => sample.store.listImportedPresets(),
    );

    expect(find.text('imp'), findsNothing);
    expect(names, isEmpty);
    expect(sample.controller.importedPresets, isEmpty);
  });
}

void _automationPresetsSheet_should_listAFileOfImportedWithoutStepsAsAPreset() {
  testWidgets('AutomationPresetsSheet should list a file of imported without '
      'steps as a preset', (tester) async {
    final sample = await _pumpSheet(
      tester,
      scenario: _noRestartScenario,
      isFlowFile: true,
    );

    expect(find.text('imp'), findsOneWidget);
    expect(sample.controller.importedFlows, isEmpty);

    await tester.tap(find.byTooltip(sampleStrings.deletePreset));
    await tester.pumpAndSettle();
    await tester.tap(find.text(sampleStrings.delete));
    await settleWhile(tester, find.text('imp'));

    final names = await tester.runAsync(() => sample.store.listImportedFlows());

    expect(names, isEmpty);
  });
}
