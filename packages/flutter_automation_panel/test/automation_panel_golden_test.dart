import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_automation_mock/flutter_automation_mock.dart';
import 'package:flutter_automation_mock/mock_catalogue.dart';
import 'package:flutter_automation_panel/flutter_automation_panel.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_utils/sample_panel.dart';

const _goldenTag = ['golden'];

void main() {
  group('Automation Panel Golden Tests', () {
    _main_should_matchTheGolden();
    _flowMap_should_matchTheGolden();
    _response_should_matchTheGolden();
    _sections_should_matchTheGolden();
    _changes_should_matchTheGolden();
    _profiles_should_matchTheGolden();
    _confirm_should_matchTheGolden();
    _restart_should_matchTheGolden();
    _walk_should_matchTheGolden();
    _walkOpen_should_matchTheGolden();
    _runDone_should_matchTheGolden();
    _restartOverlay_should_matchTheGolden();
    _flowsAll_should_matchTheGolden();
    _flowsAllBottom_should_matchTheGolden();
    _flowsImported_should_matchTheGolden();
    _flowsImportedEmpty_should_matchTheGolden();
    _autorunAll_should_matchTheGolden();
    _autorunImported_should_matchTheGolden();
    _importMenu_should_matchTheGolden();
    _snackFlow_should_matchTheGolden();
    _snackPreset_should_matchTheGolden();
    _snackReject_should_matchTheGolden();
    _presetsSheet_should_matchTheGolden();
    _importedFlowMap_should_matchTheGolden();
    _importedFlowMapOtherBuild_should_matchTheGolden();
  });
}

Future<void> _expectGolden(String name, {Finder? finder}) async {
  try {
    await expectLater(
      finder ?? find.byType(Scaffold),
      matchesGoldenFile('goldens/$name.png'),
    );
  } finally {
    debugDisableShadows = true;
  }
}

Future<SamplePanel> _pumpScreen(
  WidgetTester tester,
  Widget Function(SamplePanel sample) build, {
  Future<void> Function(SamplePanel sample)? arrange,
  Future<String?> Function(BuildContext context)? onPickFile,
  Set<String>? targetIds,
  String? appVersion,
}) async {
  tester.view.devicePixelRatio = 2;
  tester.view.physicalSize = const Size(780, 1688);

  addTearDown(tester.view.reset);

  final sample = await createSamplePanel(
    tester,
    onPickFile: onPickFile,
    targetIds: targetIds,
    appVersion: appVersion,
  );

  debugDisableShadows = false;

  await tester.runAsync(() async {
    await arrange?.call(sample);
    await sample.controller.loadImported();
  });
  await tester.pumpWidget(hostApp(child: panelHost(sample, build(sample))));
  await tester.pumpAndSettle();

  return sample;
}

Future<void> _overrideRegister(SamplePanel sample) {
  return sample.controller.setFailure(signUpPath, const MockApiFailure());
}

void _main_should_matchTheGolden() {
  testWidgets('Main should match the golden', tags: _goldenTag, (tester) async {
    await _pumpScreen(
      tester,
      (_) => const AutomationPanel(),
      arrange: (sample) async {
        await _overrideRegister(sample);

        sample.controller.outcomeTitle = 'Sign-up needed';
      },
    );
    await _expectGolden('main');
  });
}

void _flowMap_should_matchTheGolden() {
  testWidgets('FlowMap should match the golden', tags: _goldenTag, (
    tester,
  ) async {
    await _pumpScreen(
      tester,
      (_) => AutomationFlowMapPage(flow: sampleCatalogue.flows.first),
      arrange: _overrideRegister,
    );
    await _expectGolden('flow_map');
  });
}

void _response_should_matchTheGolden() {
  testWidgets('Response should match the golden', tags: _goldenTag, (
    tester,
  ) async {
    await _pumpScreen(
      tester,
      (_) => Stack(
        children: [
          const ColoredBox(color: Color(0xFFFFFFFF), child: SizedBox.expand()),
          ColoredBox(color: sampleTheme.scrim, child: const SizedBox.expand()),
          Align(
            alignment: Alignment.bottomCenter,
            child: AutomationResponseSheet(
              method: 'POST',
              path: '/auth/send-code',
              mockStatusCode: 200,
              mockDescription: 'code sent',
              initial: const MockApiFailure(
                statusCode: 429,
                errorCode: 'tooManyRequests',
                message: 'Too many attempts',
              ),
              initialLatency: MockLatencyProfile.slow,
              backendErrorCodes: const ['tooManyRequests', 'invalidPhone'],
              onApply: (_, _) {},
              onClose: () {},
            ),
          ),
        ],
      ),
    );
    await _expectGolden('response');
  });
}

void _sections_should_matchTheGolden() {
  testWidgets('Sections should match the golden', tags: _goldenTag, (
    tester,
  ) async {
    await _pumpScreen(
      tester,
      (_) => const AutomationPanel(initialTab: 1),
      arrange: (sample) async {
        await _overrideRegister(sample);
        await sample.controller.updateScenario(
          MockScenario.fromJson({
            ...sample.mock.scenario.toJson(),
            'latency': 'fast',
            'auth': {'isSignedInOnLaunch': false},
          }),
        );

        sample.controller.outcomeTitle = 'Sign-up needed';
      },
    );
    await _expectGolden('sections');
  });
}

void _changes_should_matchTheGolden() {
  testWidgets('Changes should match the golden', tags: _goldenTag, (
    tester,
  ) async {
    await _pumpScreen(
      tester,
      (_) => const AutomationChangesPage(),
      arrange: (sample) async {
        await _overrideRegister(sample);
        await sample.controller.updateScenario(
          MockScenario.fromJson({
            ...sample.mock.scenario.toJson(),
            'latency': 'slow',
            'auth': {'isSignedInOnLaunch': false},
          }),
        );
        await sample.controller.setLatency(
          '/auth/otp',
          MockLatencyProfile.slow,
        );

        sample.controller.outcomeTitle = 'Sign-up needed';
      },
    );
    await _expectGolden('changes');
  });
}

Widget _walkOverApp(SamplePanel sample) {
  return Stack(
    children: [
      const ColoredBox(color: Color(0xFFFFFFFF), child: SizedBox.expand()),
      Positioned(
        left: 12,
        right: 12,
        top: 12,
        child: Material(
          type: MaterialType.transparency,
          child: AutomationWalkStrip(controller: sample.controller),
        ),
      ),
    ],
  );
}

Future<void> _arrangeWalk(SamplePanel sample) async {
  await sample.controller.startWalk('login', 'signUpNeeded');
  await SamplePanel.moveWalk(sample, 1);
  await sample.controller.setFailure(signUpPath, const MockApiFailure());
}

void _profiles_should_matchTheGolden() {
  testWidgets('Profiles should match the golden', tags: _goldenTag, (
    tester,
  ) async {
    await _pumpScreen(tester, (_) => const AutomationPanel(initialTab: 1));
    await tester.tap(find.text(sampleStrings.profile).first);
    await tester.pumpAndSettle();
    await _expectGolden('profiles', finder: find.byType(MaterialApp));
  });
}

void _confirm_should_matchTheGolden() {
  testWidgets('Confirm should match the golden', tags: _goldenTag, (
    tester,
  ) async {
    await _pumpScreen(
      tester,
      (_) => _confirmOverApp(
        AutomationConfirmSheet(
          title: sampleStrings.resetChangesQuestion('3 changes'),
          message: sampleStrings.resetMessage,
          confirmLabel: sampleStrings.reset,
          onConfirmPressed: () {},
        ),
      ),
    );
    await _expectGolden('confirm');
  });
}

void _restart_should_matchTheGolden() {
  testWidgets('Restart should match the golden', tags: _goldenTag, (
    tester,
  ) async {
    await _pumpScreen(
      tester,
      (_) => _confirmOverApp(
        AutomationConfirmSheet(
          title: sampleStrings.restartQuestion,
          message: sampleStrings.restartMessage,
          confirmLabel: sampleStrings.apply,
          onConfirmPressed: () {},
        ),
      ),
    );
    await _expectGolden('restart');
  });
}

void _walk_should_matchTheGolden() {
  testWidgets('Walk should match the golden', tags: _goldenTag, (tester) async {
    await _pumpScreen(tester, _walkOverApp, arrange: _arrangeWalk);
    await _expectGolden('walk');
  });
}

void _walkOpen_should_matchTheGolden() {
  testWidgets('WalkOpen should match the golden', tags: _goldenTag, (
    tester,
  ) async {
    await _pumpScreen(
      tester,
      _walkOverApp,
      arrange: (sample) async {
        await _arrangeWalk(sample);

        sample.controller.isWalkExpanded = true;
      },
    );
    await _expectGolden('walk_open');
  });
}

void _runDone_should_matchTheGolden() {
  testWidgets('RunDone should match the golden', tags: _goldenTag, (
    tester,
  ) async {
    await _pumpScreen(
      tester,
      (_) => Stack(
        children: [
          const ColoredBox(color: Color(0xFFFFFFFF), child: SizedBox.expand()),
          ColoredBox(color: sampleTheme.scrim, child: const SizedBox.expand()),
          Align(
            alignment: Alignment.bottomCenter,
            child: AutomationRunDoneSheet(
              outcome: 'Sign-up needed',
              stepCount: 6,
              duration: const Duration(seconds: 41),
              requests: const [
                AutomationCatalogueRequest(
                  method: 'POST',
                  path: '/auth/send-code',
                  statusCode: 200,
                ),
                AutomationCatalogueRequest(
                  method: 'POST',
                  path: '/auth/otp',
                  statusCode: 200,
                ),
                AutomationCatalogueRequest(
                  method: 'POST',
                  path: '/auth/sign-up',
                  statusCode: 500,
                ),
                AutomationCatalogueRequest(
                  method: 'GET',
                  path: '/profile/me',
                  statusCode: 200,
                ),
              ],
              onShare: () {},
              onRunAgain: () {},
              onExit: () {},
            ),
          ),
        ],
      ),
    );
    await _expectGolden('run_done');
  });
}

Widget _confirmOverApp(AutomationConfirmSheet sheet) {
  return Stack(
    children: [
      const ColoredBox(color: Color(0xFFFFFFFF), child: SizedBox.expand()),
      ColoredBox(color: sampleTheme.scrim, child: const SizedBox.expand()),
      Align(alignment: Alignment.bottomCenter, child: sheet),
    ],
  );
}

void _restartOverlay_should_matchTheGolden() {
  testWidgets('RestartOverlay should match the golden', tags: _goldenTag, (
    tester,
  ) async {
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = const Size(780, 1688);

    addTearDown(tester.view.reset);

    final isRestartRequired = ValueNotifier(true);

    addTearDown(isRestartRequired.dispose);

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: AutomationRestartOverlay(
          isRestartRequired: isRestartRequired,
          theme: sampleTheme,
          child: const Scaffold(body: SizedBox()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _expectGolden(
      'restart_overlay',
      finder: find.byType(AutomationRestartOverlay),
    );
  });
}

const _builtTargetIds = {'login.phone'};
const _recordedApp = AutomationCatalogueApp(version: '0.5.49', build: '254');
const _otherApp = AutomationCatalogueApp(version: '0.5.41', build: '231');

AutomationCatalogue _importedCatalogue(
  String name,
  String title, {
  String? missingTarget,
  AutomationCatalogueApp app = _recordedApp,
}) {
  final steps = sampleCatalogue.flows.first.variants.first.steps;

  return AutomationCatalogue(
    flows: [
      AutomationCatalogueFlow(
        name: name,
        title: {'en': title},
        variants: [
          AutomationCatalogueVariant(
            name: 'main',
            title: const {'en': 'Sign-in screen opens'},
            steps: [
              ...steps,
              if (missingTarget != null)
                AutomationCatalogueStep(
                  label: 'Pay',
                  action: 'tap',
                  finder: {'by': 'valueKey', 'value': missingTarget},
                ),
            ],
          ),
        ],
      ),
    ],
    app: app,
  );
}

Future<void> _saveImportedFlows(
  SamplePanel sample, {
  bool hasUnavailable = false,
  bool hasOpenSignIn = true,
}) async {
  final store = sample.store;

  if (hasOpenSignIn) {
    await store.saveImportedFlow(
      'ggb1921OpenSignIn',
      _importedCatalogue('ggb1921OpenSignIn', 'GGB-1921 open sign-in').toJson(),
    );
  }

  await store.saveImportedFlow(
    'ggb1921ReplyInChat',
    _importedCatalogue('ggb1921ReplyInChat', 'GGB-1921 reply in chat').toJson(),
  );

  if (hasUnavailable) {
    await store.saveImportedFlow(
      'ggb1902OldCheckout',
      _importedCatalogue(
        'ggb1902OldCheckout',
        'GGB-1902 old checkout',
        missingTarget: 'checkout.button.payOld',
        app: _otherApp,
      ).toJson(),
    );
  }
}

Future<void> _pumpFlows(
  WidgetTester tester, {
  int initialTab = 0,
  bool hasUnavailable = true,
  bool hasImported = true,
}) async {
  await _pumpScreen(
    tester,
    (_) => AutomationPanel(initialTab: initialTab),
    targetIds: _builtTargetIds,
    arrange: (sample) async {
      if (hasImported) {
        await _saveImportedFlows(sample, hasUnavailable: hasUnavailable);
      }
    },
  );
}

void _flowsAll_should_matchTheGolden() {
  testWidgets('FlowsAll should match the golden', tags: _goldenTag, (
    tester,
  ) async {
    await _pumpFlows(tester);
    await _expectGolden('flows_all');
  });
}

void _flowsAllBottom_should_matchTheGolden() {
  testWidgets('FlowsAllBottom should match the golden', tags: _goldenTag, (
    tester,
  ) async {
    await _pumpFlows(tester);
    await tester.drag(find.byType(ListView), const Offset(0, -2000));
    await tester.pumpAndSettle();
    await _expectGolden('flows_all_bottom');
  });
}

void _flowsImported_should_matchTheGolden() {
  testWidgets('FlowsImported should match the golden', tags: _goldenTag, (
    tester,
  ) async {
    await _pumpFlows(tester);
    await tester.tap(find.text(sampleStrings.importedFilter(2)));
    await tester.pumpAndSettle();
    await _expectGolden('flows_imported');
  });
}

void _flowsImportedEmpty_should_matchTheGolden() {
  testWidgets('FlowsImportedEmpty should match the golden', tags: _goldenTag, (
    tester,
  ) async {
    await _pumpFlows(tester, hasImported: false);
    await tester.tap(find.text(sampleStrings.importedFilter(0)));
    await tester.pumpAndSettle();
    await _expectGolden('flows_imported_empty');
  });
}

void _autorunAll_should_matchTheGolden() {
  testWidgets('AutorunAll should match the golden', tags: _goldenTag, (
    tester,
  ) async {
    await _pumpFlows(tester, initialTab: 3);

    final firstImported = find.text('GGB-1921 open sign-in');

    await tester.tap(firstImported);
    await tester.pumpAndSettle();
    await _expectGolden('autorun_all');
  });
}

void _autorunImported_should_matchTheGolden() {
  testWidgets('AutorunImported should match the golden', tags: _goldenTag, (
    tester,
  ) async {
    await _pumpFlows(tester, initialTab: 3);
    await tester.tap(find.text(sampleStrings.importedFilter(2)));
    await tester.pumpAndSettle();
    await _expectGolden('autorun_imported');
  });
}

void _importMenu_should_matchTheGolden() {
  testWidgets('ImportMenu should match the golden', tags: _goldenTag, (
    tester,
  ) async {
    await _pumpScreen(
      tester,
      (_) => const AutomationPanel(),
      onPickFile: (_) async => null,
      targetIds: _builtTargetIds,
      arrange: (sample) => _saveImportedFlows(sample),
    );
    await tester.tap(find.byTooltip(sampleStrings.importTooltip));
    await tester.pumpAndSettle();
    await _expectGolden('import_menu', finder: find.byType(MaterialApp));
  });
}

Future<void> _pasteAndShowSnack(
  WidgetTester tester,
  String text,
  String snack,
) async {
  mockClipboard(tester, text);

  await _pumpScreen(
    tester,
    (_) => const AutomationPanel(),
    targetIds: _builtTargetIds,
    arrange: (sample) => _saveImportedFlows(sample, hasOpenSignIn: false),
  );
  await tester.tap(find.byTooltip(sampleStrings.importTooltip));
  await tester.pumpAndSettle();
  await tester.tap(find.text(sampleStrings.pasteFlow));
  await settleUntil(tester, find.text(snack));
}

void _snackFlow_should_matchTheGolden() {
  testWidgets('SnackFlow should match the golden', tags: _goldenTag, (
    tester,
  ) async {
    await _pasteAndShowSnack(
      tester,
      jsonEncode(
        _importedCatalogue(
          'ggb1921OpenSignIn',
          'GGB-1921 open sign-in',
        ).toJson(),
      ),
      sampleStrings.importedFlowAdded('GGB-1921 open sign-in'),
    );
    await _expectGolden('snack_flow');
  });
}

void _snackPreset_should_matchTheGolden() {
  testWidgets('SnackPreset should match the golden', tags: _goldenTag, (
    tester,
  ) async {
    await _pasteAndShowSnack(
      tester,
      flowFileText(
        'ggb1921_signed_in_state',
        steps: const [],
        scenario: const {
          'auth': {'isSignedInOnLaunch': true},
        },
        app: _recordedApp,
      ),
      sampleStrings.importedPresetAdded('ggb1921_signed_in_state'),
    );
    await _expectGolden('snack_preset');
  });
}

void _snackReject_should_matchTheGolden() {
  testWidgets('SnackReject should match the golden', tags: _goldenTag, (
    tester,
  ) async {
    await _pasteAndShowSnack(
      tester,
      jsonEncode(
        _importedCatalogue(
          'ggb1921Missing',
          'GGB-1921 missing',
          missingTarget: 'ggb1921MissingTarget.screen.root',
        ).toJson(),
      ),
      sampleStrings.importRejected(
        sampleStrings.importMissingInBuild(
          'targets: ggb1921MissingTarget.screen.root',
        ),
      ),
    );
    await _expectGolden('snack_reject');
  });
}

void _presetsSheet_should_matchTheGolden() {
  testWidgets('PresetsSheet should match the golden', tags: _goldenTag, (
    tester,
  ) async {
    await _pumpScreen(
      tester,
      (sample) => Stack(
        children: [
          const AutomationPanel(),
          ColoredBox(color: sampleTheme.scrim, child: const SizedBox.expand()),
          Align(
            alignment: Alignment.bottomCenter,
            child: AutomationPresetsSheet(
              controller: sample.controller,
              onClose: () {},
            ),
          ),
        ],
      ),
      targetIds: _builtTargetIds,
      arrange: (sample) async {
        await _saveImportedFlows(sample);
        await sample.store.savePreset('checkout', const {});
        await sample.store.saveImportedPreset('ggb1921_signed_in_state', {
          'app': _recordedApp.toJson(),
          'scenario': {
            'auth': {'isSignedInOnLaunch': true},
          },
        });
      },
    );

    for (
      int round = 0;
      round < 500 && !tester.any(find.text('checkout'));
      round += 1
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }

    await tester.pumpAndSettle();
    await _expectGolden('presets_sheet');
  });
}

void _importedFlowMap_should_matchTheGolden() {
  testWidgets('ImportedFlowMap should match the golden', tags: _goldenTag, (
    tester,
  ) async {
    await _pumpScreen(
      tester,
      (sample) => AutomationFlowMapPage(
        flow: sample.controller.availableImportedFlows.firstWhere(
          (flow) => flow.name == 'ggb1921OpenSignIn',
        ),
      ),
      targetIds: _builtTargetIds,
      arrange: _saveImportedFlows,
    );
    await _expectGolden('imported_flow_map');
  });
}

void _importedFlowMapOtherBuild_should_matchTheGolden() {
  testWidgets(
    'ImportedFlowMapOtherBuild should match the golden',
    tags: _goldenTag,
    (tester) async {
      await _pumpScreen(
        tester,
        (sample) => AutomationFlowMapPage(
          flow: sample.controller.availableImportedFlows.firstWhere(
            (flow) => flow.name == 'ggb1921OpenSignIn',
          ),
        ),
        targetIds: _builtTargetIds,
        appVersion: '0.5.60+260',
        arrange: _saveImportedFlows,
      );
      await _expectGolden('imported_flow_map_other_build');
    },
  );
}
