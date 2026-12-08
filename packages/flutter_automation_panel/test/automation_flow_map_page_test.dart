import 'package:flutter/material.dart';
import 'package:flutter_automation_mock/mock_catalogue.dart';
import 'package:flutter_automation_panel/flutter_automation_panel.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_utils/sample_panel.dart';

const _recordedApp = AutomationCatalogueApp(version: '0.5.49', build: '254');
const _importedTitle = 'Imported sign-in';

void main() {
  group('AutomationFlowMapPage Widget Tests', () {
    _automationFlowMapPage_should_nameTheImportedFlowAndItsRecordedApp();
    _automationFlowMapPage_should_warnAboutAnotherBuild();
    _automationFlowMapPage_should_notWarnWithoutABuildToCompare();
    _automationFlowMapPage_should_warnAboutAnotherBuildNumber();
    _automationFlowMapPage_should_notWarnAboutTheSameBuild();
    _automationFlowMapPage_should_offerNoDeleteOnAFlowOfTheBuild();
    _automationFlowMapPage_should_deleteTheImportedFlowAndLeaveThePage();
    _automationFlowMapPage_should_keepTheFlowOnCancelOfTheDelete();
    _automationFlowMapPage_should_startAnImportedFlowWithItsScenario();
  });
}

Future<SamplePanel> _pumpMap(
  WidgetTester tester, {
  required String tile,
  String? appVersion,
}) async {
  tester.view.devicePixelRatio = 2;
  tester.view.physicalSize = const Size(780, 1688);

  addTearDown(tester.view.reset);

  final sample = await createSamplePanel(tester, appVersion: appVersion);

  await tester.runAsync(
    () => sample.store.saveImportedFlow(
      'imp',
      AutomationCatalogue(
        flows: [
          AutomationCatalogueFlow(
            name: 'imp',
            title: const {'en': _importedTitle},
            variants: [
              AutomationCatalogueVariant(
                name: 'main',
                scenario: const {
                  'auth': {'codeDelay': 4},
                },
                steps: const [
                  AutomationCatalogueStep(label: 'Phone screen', action: 'tap'),
                ],
              ),
            ],
          ),
        ],
        app: _recordedApp,
      ).toJson(),
    ),
  );
  await SamplePanel.reloadImported(tester, sample);
  await tester.pumpWidget(
    hostApp(
      child: panelHost(
        sample,
        Navigator(
          onGenerateRoute: (_) => MaterialPageRoute<void>(
            builder: (_) => const AutomationFlowsPage(),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text(tile));
  await tester.pumpAndSettle();

  return sample;
}

void _automationFlowMapPage_should_nameTheImportedFlowAndItsRecordedApp() {
  testWidgets('AutomationFlowMapPage should name the imported flow and its '
      'recorded app', (tester) async {
    await _pumpMap(tester, tile: _importedTitle);

    expect(find.byType(AutomationFlowMapPage), findsOneWidget);
    expect(
      find.text(sampleStrings.importedDetail('Recorded on 0.5.49 (254)')),
      findsOneWidget,
    );
    expect(find.text(sampleStrings.deleteImportedFlow), findsOneWidget);
    expect(find.text(sampleStrings.restartAndBegin), findsOneWidget);
  });
}

void _automationFlowMapPage_should_offerNoDeleteOnAFlowOfTheBuild() {
  testWidgets('AutomationFlowMapPage should offer no delete on a flow of the '
      'build', (tester) async {
    await _pumpMap(tester, tile: 'Sign-in and sign-up');

    expect(find.byType(AutomationFlowMapPage), findsOneWidget);
    expect(find.textContaining('Imported'), findsNothing);
    expect(find.text(sampleStrings.deleteImportedFlow), findsNothing);
  });
}

void _automationFlowMapPage_should_deleteTheImportedFlowAndLeaveThePage() {
  testWidgets('AutomationFlowMapPage should delete the imported flow and '
      'leave the page', (tester) async {
    final sample = await _pumpMap(tester, tile: _importedTitle);

    await tester.tap(find.text(sampleStrings.deleteImportedFlow));
    await tester.pumpAndSettle();
    await tester.tap(find.text(sampleStrings.delete));

    for (
      int round = 0;
      round < 500 && sample.controller.importedFlows.isNotEmpty;
      round += 1
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
    }

    await tester.pumpAndSettle();

    expect(find.byType(AutomationFlowMapPage), findsNothing);
    expect(find.text(_importedTitle), findsNothing);
    expect(sample.controller.importedFlows, isEmpty);
    expect(sample.isRestartRequired.value, isFalse);
  });
}

void _automationFlowMapPage_should_keepTheFlowOnCancelOfTheDelete() {
  testWidgets('AutomationFlowMapPage should keep the flow on cancel of the '
      'delete', (tester) async {
    final sample = await _pumpMap(tester, tile: _importedTitle);

    await tester.tap(find.text(sampleStrings.deleteImportedFlow));
    await tester.pumpAndSettle();
    await tester.tap(find.text(sampleStrings.cancel));
    await tester.pumpAndSettle();

    expect(find.byType(AutomationFlowMapPage), findsOneWidget);
    expect(sample.controller.importedFlows.length, 1);
  });
}

void _automationFlowMapPage_should_startAnImportedFlowWithItsScenario() {
  testWidgets('AutomationFlowMapPage should start an imported flow with its '
      'scenario', (tester) async {
    final sample = await _pumpMap(tester, tile: _importedTitle);

    await tester.tap(find.text(sampleStrings.restartAndBegin));

    for (
      int round = 0;
      round < 500 && !sample.isRestartRequired.value;
      round += 1
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
    }

    await tester.pumpAndSettle();

    expect(sample.controller.walk?.flow, 'imp');
    expect(sample.mock.scenario.toJson()['auth'], {'codeDelay': 4});
  });
}

void _automationFlowMapPage_should_warnAboutAnotherBuild() {
  testWidgets('AutomationFlowMapPage should warn about another build', (
    tester,
  ) async {
    await _pumpMap(tester, tile: _importedTitle, appVersion: '0.5.50+260');

    expect(
      find.text(sampleStrings.importedFlowOtherBuild('0.5.50', '260')),
      findsOneWidget,
    );
  });
}

void _automationFlowMapPage_should_notWarnWithoutABuildToCompare() {
  testWidgets(
    'AutomationFlowMapPage should not warn without a build to compare',
    (tester) async {
      await _pumpMap(tester, tile: _importedTitle, appVersion: '0.5.49');

      expect(
        find.text(sampleStrings.importedFlowOtherBuild('0.5.49', null)),
        findsNothing,
      );
      expect(find.textContaining('may not fit'), findsNothing);
    },
  );
}

void _automationFlowMapPage_should_warnAboutAnotherBuildNumber() {
  testWidgets('AutomationFlowMapPage should warn about another build number', (
    tester,
  ) async {
    await _pumpMap(tester, tile: _importedTitle, appVersion: '0.5.49+260');

    expect(
      find.text(sampleStrings.importedFlowOtherBuild('0.5.49', '260')),
      findsOneWidget,
    );
  });
}

void _automationFlowMapPage_should_notWarnAboutTheSameBuild() {
  testWidgets('AutomationFlowMapPage should not warn about the same build', (
    tester,
  ) async {
    await _pumpMap(tester, tile: _importedTitle, appVersion: '0.5.49+254');

    expect(find.textContaining('may not fit'), findsNothing);
  });
}
