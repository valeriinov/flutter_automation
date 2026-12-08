import 'package:flutter/material.dart';
import 'package:flutter_automation_mock/flutter_automation_mock.dart';
import 'package:flutter_automation_mock/mock_catalogue.dart';
import 'package:flutter_automation_panel/flutter_automation_panel.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_utils/sample_panel.dart';

void main() {
  group('AutomationAutorunPage Widget Tests', () {
    _automationAutorunPage_should_listTheImportedFlowsUnderTheirOwnLabel();
    _automationAutorunPage_should_listOnlyTheImportedFlowsUnderImported();
    _automationAutorunPage_should_leaveOutAnUnavailableFlowAndNotCountIt();
    _automationAutorunPage_should_hintTheHeaderIconWhenNoImportedFlowRuns();
    _automationAutorunPage_should_startTheSelectedImportedFlow();
    _automationAutorunPage_should_hideTheFilterWithoutAStateStore();
  });
}

AutomationCatalogue _importedCatalogue(
  String name,
  Map<String, Object?> scenario, {
  List<Map<String, Object?>> finders = const [],
}) {
  return AutomationCatalogue(
    flows: [
      AutomationCatalogueFlow(
        name: name,
        title: {'en': '$name title'},
        variants: [
          AutomationCatalogueVariant(
            name: 'main',
            scenario: scenario,
            steps: [
              const AutomationCatalogueStep(label: 'Open', action: 'tap'),
              for (final finder in finders)
                AutomationCatalogueStep(
                  label: 'Tap',
                  action: 'tap',
                  finder: finder,
                ),
            ],
          ),
        ],
      ),
    ],
  );
}

Future<SamplePanel> _pumpAutorun(
  WidgetTester tester, {
  bool hasStateStore = true,
  bool hasAvailable = true,
}) async {
  tester.view.devicePixelRatio = 2;
  tester.view.physicalSize = const Size(780, 1688);

  addTearDown(tester.view.reset);

  final sample = await createSamplePanel(
    tester,
    targetIds: const {'login.button.signIn'},
    hasStateStore: hasStateStore,
  );

  final store = sample.mock.stateStore;

  await tester.runAsync(() async {
    if (hasAvailable) {
      await store?.saveImportedFlow(
        'alpha',
        _importedCatalogue('alpha', const {
          'auth': {'codeDelay': 5},
        }).toJson(),
      );
    }

    await store?.saveImportedFlow(
      'gone',
      _importedCatalogue(
        'gone',
        const {},
        finders: [
          {'by': 'valueKey', 'value': 'login.button.gone'},
        ],
      ).toJson(),
    );
  });
  await SamplePanel.reloadImported(tester, sample);
  await tester.pumpWidget(
    hostApp(child: panelHost(sample, const AutomationAutorunPage())),
  );
  await tester.pumpAndSettle();

  return sample;
}

void _automationAutorunPage_should_listTheImportedFlowsUnderTheirOwnLabel() {
  testWidgets('AutomationAutorunPage should list the imported flows under '
      'their own label', (tester) async {
    await _pumpAutorun(tester);

    double top(String text) => tester.getTopLeft(find.text(text)).dy;

    expect(top('FLOW'), lessThan(top('Sign-in and sign-up')));
    expect(top('Sign-in and sign-up'), lessThan(top('IMPORTED')));
    expect(top('IMPORTED'), lessThan(top('alpha title')));
  });
}

void _automationAutorunPage_should_listOnlyTheImportedFlowsUnderImported() {
  testWidgets('AutomationAutorunPage should list only the imported flows '
      'under Imported', (tester) async {
    await _pumpAutorun(tester);
    await tester.tap(find.text(sampleStrings.importedFilter(1)));
    await tester.pumpAndSettle();

    expect(find.text('Sign-in and sign-up'), findsNothing);
    expect(find.text('IMPORTED'), findsNothing);
    expect(find.text('FLOW'), findsOneWidget);
    expect(find.text('alpha title'), findsOneWidget);
    expect(find.text(sampleStrings.outcome.toUpperCase()), findsOneWidget);
  });
}

void _automationAutorunPage_should_leaveOutAnUnavailableFlowAndNotCountIt() {
  testWidgets('AutomationAutorunPage should leave out an unavailable flow and '
      'not count it', (tester) async {
    await _pumpAutorun(tester);

    expect(find.text('gone title'), findsNothing);
    expect(find.text('gone'), findsNothing);
    expect(find.text(sampleStrings.importedFilter(1)), findsOneWidget);
  });
}

void _automationAutorunPage_should_hintTheHeaderIconWhenNoImportedFlowRuns() {
  testWidgets('AutomationAutorunPage should hint the header icon when no '
      'imported flow runs', (tester) async {
    await _pumpAutorun(tester, hasAvailable: false);
    await tester.tap(find.text(sampleStrings.importedFilter(0)));
    await tester.pumpAndSettle();

    expect(find.text(sampleStrings.noImportedFlows), findsOneWidget);
    expect(find.text('gone title'), findsNothing);
    expect(find.text('Sign-in and sign-up'), findsNothing);
  });
}

void _automationAutorunPage_should_startTheSelectedImportedFlow() {
  testWidgets('AutomationAutorunPage should start the selected imported '
      'flow', (tester) async {
    final sample = await _pumpAutorun(tester);

    await tester.tap(find.text('alpha title'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(sampleStrings.restartAndRun));

    for (
      int round = 0;
      round < 500 && !sample.isRestartRequired.value;
      round++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
    }

    await tester.pumpAndSettle();

    expect(sample.controller.walk?.flow, 'alpha');
    expect(sample.controller.walk?.mode, AutomationWalkMode.autorun);
    expect(sample.mock.scenario.toJson()['auth'], {'codeDelay': 5});
    expect(sample.isRestartRequired.value, isTrue);
  });
}

void _automationAutorunPage_should_hideTheFilterWithoutAStateStore() {
  testWidgets('AutomationAutorunPage should hide the filter without a state '
      'store', (tester) async {
    await _pumpAutorun(tester, hasStateStore: false);

    expect(find.text(sampleStrings.allFilter), findsNothing);
    expect(find.text('IMPORTED'), findsNothing);
    expect(find.text('Sign-in and sign-up'), findsOneWidget);
  });
}
