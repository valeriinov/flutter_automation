import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_automation_mock/mock_catalogue.dart';
import 'package:flutter_automation_mock/mock_section.dart';
import 'package:flutter_automation_runner/automation_flow_definition.dart';
import 'package:flutter_automation_runner/automation_recording.dart';
import 'package:flutter_automation_runner/src/automation_runner.dart';
import 'package:flutter_automation_runner/src/automation_runner_config.dart';
import 'package:flutter_automation_runner/src/automation_runner_exception.dart';

const _config = AutomationRunnerConfig(packagePrefix: 'package:sample_app/');
const _fixturePath =
    '../flutter_automation_panel/test/fixtures/exported_flow.json';

final _phoneScreen = FlowBlock(
  name: 'phoneScreen',
  build: (_) => [
    const WaitFor(ByValueKey('login.phone'), label: 'Phone screen'),
  ],
);
final _codeEntry = FlowBlock(
  name: 'codeEntry',
  build: (_) => [
    const EnterText(
      '123456',
      label: 'After code entry',
      title: AutomationLocalizedText({'en': 'Type the code'}),
    ),
  ],
);
final _signUp = FlowBlock(
  name: 'signUp',
  build: (_) => [
    const Tap(
      ByValueKey('login.sign_up'),
      label: 'Sign-up',
      title: AutomationLocalizedText({'en': 'Create the account'}),
    ),
  ],
);

AutomationFlowDefinition _login({
  required String name,
  required bool isInQaCatalogue,
}) {
  final items = [Use(_phoneScreen), Use(_codeEntry), Use(_signUp)];
  const entry = AutomationFlowEntry(
    title: AutomationLocalizedText({'en': 'signed out'}),
    launchedBy: null,
  );

  return AutomationFlowDefinition(
    name: name,
    title: const AutomationLocalizedText({'en': 'Sign-in and sign-up'}),
    defaultVariant: 'signUpNeeded',
    isInQaCatalogue: isInQaCatalogue,
    variants: [
      FlowVariant(
        'signUpNeeded',
        title: const AutomationLocalizedText({'en': 'Sign-up needed'}),
        entry: entry,
        scenario: const [
          MockOverride('auth', {'codeDelay': 3}),
        ],
        items: items,
      ),
      FlowVariant(
        'accountExists',
        title: const AutomationLocalizedText({'en': 'Account exists'}),
        entry: entry,
        scenario: const [
          MockOverride('auth', {'codeDelay': 0}),
        ],
        items: items,
      ),
    ],
  );
}

AutomationRecording _recording(
  String flow,
  String variant,
  int status, {
  bool ok = true,
}) {
  return AutomationRecording.fromReport({
    'flow': flow,
    'variant': variant,
    'ok': ok,
    'totalMs': 10,
    'steps': [
      {
        'label': 'Phone screen',
        'action': 'waitFor',
        'ok': true,
        'step': {
          'action': 'waitFor',
          'finder': {'by': 'valueKey', 'value': 'login.phone'},
        },
      },
      {
        'label': 'After code entry',
        'action': 'enterText',
        'ok': true,
        'step': {
          'action': 'enterText',
          'text': '123456',
          'title': {'en': 'Type the code'},
        },
        'journal': [
          {
            'method': 'POST',
            'path': '/auth/otp',
            'status': status,
            'response': {'code': 'otp$status'},
          },
        ],
      },
      {
        'label': 'Sign-up',
        'action': 'tap',
        'ok': true,
        'step': {
          'action': 'tap',
          'finder': {'by': 'valueKey', 'value': 'login.sign_up'},
          'title': {'en': 'Create the account'},
        },
      },
    ],
  });
}

List<AutomationRecording> _recordings(String flow) {
  return [
    _recording(flow, 'signUpNeeded', 404),
    _recording(flow, 'accountExists', 200),
  ];
}

({String out, String recordings}) _prepare(List<AutomationRecording> all) {
  final directory = Directory.systemTemp.createTempSync('qa_export');

  addTearDown(() => directory.deleteSync(recursive: true));

  final files = AutomationRecordingFiles('${directory.path}/rec');

  for (final recording in all) {
    files.write(recording);
  }

  return (out: '${directory.path}/export.json', recordings: files.directory);
}

Future<void> _runRunner(
  List<String> args,
  List<AutomationFlowDefinition> flows,
) {
  return AutomationRunner.fromDefinitions(
    args,
    config: _config,
    flows: flows,
  ).run();
}

Map<String, Object?> _read(String path) {
  return jsonDecode(File(path).readAsStringSync()) as Map<String, Object?>;
}

void main() {
  group('AutomationRunner Qa Export Tests', () {
    _automationRunner_should_exportOneFlowWithoutRequests();
    _automationRunner_should_exportTheForkOfTheCatalogue();
    _automationRunner_should_refuseAVariantWithoutARecording();
    _automationRunner_should_refuseAnExportWithoutRecordings();
    _automationRunner_should_writeTheFileThePanelImports();
    _automationRunner_should_refuseAnExportWithTheCatalogueOption();
    _automationRunner_should_refuseAnExportWithTheCheckFlag();
    _automationRunner_should_exportAStateOnlyFlow();
    _automationRunner_should_exportTheAppOfThePubspec();
    _automationRunner_should_exportNoAppWithoutAVersion();
  });
}

void _automationRunner_should_exportOneFlowWithoutRequests() {
  test('AutomationRunner should export one flow without requests', () async {
    final paths = _prepare(_recordings('exported'));

    await _runRunner(
      ['exported', '--qa-export', paths.out, '--recordings', paths.recordings],
      [
        _login(name: 'exported', isInQaCatalogue: false),
        _login(name: 'other', isInQaCatalogue: true),
      ],
    );

    final json = _read(paths.out);
    final catalogue = AutomationCatalogue.fromJson(json);

    expect(catalogue.flows.map((flow) => flow.name), ['exported']);
    expect(json.containsKey('responses'), isFalse);
    expect(
      catalogue.flows.single.variants
          .expand((variant) => variant.steps)
          .where((step) => step.requests.isNotEmpty),
      isEmpty,
    );
    expect(
      catalogue.flows.single.variants.map((variant) => variant.steps.length),
      [3, 3],
    );
  });
}

void _automationRunner_should_exportTheForkOfTheCatalogue() {
  test('AutomationRunner should export the fork of the catalogue', () async {
    final paths = _prepare(_recordings('login'));
    final flows = [_login(name: 'login', isInQaCatalogue: true)];
    final catalogueOut = '${paths.out}.catalogue';

    await _runRunner([
      '--qa-catalogue',
      catalogueOut,
      '--recordings',
      paths.recordings,
    ], flows);
    await _runRunner([
      'login',
      '--qa-export',
      paths.out,
      '--recordings',
      paths.recordings,
    ], flows);

    final expected = AutomationCatalogue.fromJson(
      _read(catalogueOut),
    ).flows.single.fork;
    final exported = AutomationCatalogue.fromJson(
      _read(paths.out),
    ).flows.single.fork;

    expect(expected?.path, '/auth/otp');
    expect(exported?.toJson(), expected?.toJson());
  });
}

void _automationRunner_should_refuseAVariantWithoutARecording() {
  test('AutomationRunner should refuse a variant without a recording', () {
    final paths = _prepare([_recording('exported', 'signUpNeeded', 404)]);

    expect(
      _runRunner(
        [
          'exported',
          '--qa-export',
          paths.out,
          '--recordings',
          paths.recordings,
        ],
        [_login(name: 'exported', isInQaCatalogue: false)],
      ),
      throwsA(
        isA<AutomationRunnerException>().having(
          (error) => error.message,
          'message',
          contains('exported/accountExists: no recording'),
        ),
      ),
    );
    expect(File(paths.out).existsSync(), isFalse);
  });
}

void _automationRunner_should_refuseAnExportWithoutRecordings() {
  test('AutomationRunner should refuse an export without recordings', () {
    final paths = _prepare(const []);

    expect(
      _runRunner(
        ['exported', '--qa-export', paths.out],
        [_login(name: 'exported', isInQaCatalogue: false)],
      ),
      throwsA(
        isA<AutomationRunnerException>().having(
          (error) => error.message,
          'message',
          contains('--qa-export option needs the --recordings'),
        ),
      ),
    );
  });
}

void _automationRunner_should_writeTheFileThePanelImports() {
  test('AutomationRunner should write the file the panel imports', () async {
    final paths = _prepare(_recordings('exportedLogin'));

    await _runRunner(
      [
        'exportedLogin',
        '--qa-export',
        paths.out,
        '--recordings',
        paths.recordings,
      ],
      [_login(name: 'exportedLogin', isInQaCatalogue: false)],
    );

    expect(_read(paths.out), _read(_fixturePath));
  });
}

void _automationRunner_should_refuseAnExportWithTheCatalogueOption() {
  test('AutomationRunner should refuse an export with --qa-catalogue', () {
    final paths = _prepare(_recordings('exported'));

    expect(
      _runRunner(
        [
          'exported',
          '--qa-export',
          paths.out,
          '--qa-catalogue',
          '${paths.out}.catalogue',
          '--recordings',
          paths.recordings,
        ],
        [_login(name: 'exported', isInQaCatalogue: false)],
      ),
      throwsA(
        isA<AutomationRunnerException>().having(
          (error) => error.message,
          'message',
          startsWith('usage:'),
        ),
      ),
    );
    expect(File(paths.out).existsSync(), isFalse);
    expect(File('${paths.out}.catalogue').existsSync(), isFalse);
  });
}

void _automationRunner_should_refuseAnExportWithTheCheckFlag() {
  test('AutomationRunner should refuse an export with --check', () {
    final paths = _prepare(_recordings('exported'));

    expect(
      _runRunner(
        [
          'exported',
          '--qa-export',
          paths.out,
          '--recordings',
          paths.recordings,
          '--check',
        ],
        [_login(name: 'exported', isInQaCatalogue: false)],
      ),
      throwsA(
        isA<AutomationRunnerException>().having(
          (error) => error.message,
          'message',
          startsWith('usage:'),
        ),
      ),
    );
    expect(File(paths.out).existsSync(), isFalse);
  });
}

void _automationRunner_should_exportAStateOnlyFlow() {
  test('AutomationRunner should export a state-only flow', () async {
    final paths = _prepare([
      AutomationRecording.fromReport({
        'flow': 'stateOnly',
        'variant': 'seeded',
        'ok': true,
        'totalMs': 1,
        'steps': <Object?>[],
      }),
    ]);

    await _runRunner(
      ['stateOnly', '--qa-export', paths.out, '--recordings', paths.recordings],
      [
        AutomationFlowDefinition(
          name: 'stateOnly',
          title: const AutomationLocalizedText({'en': 'State only'}),
          defaultVariant: 'seeded',
          variants: [
            FlowVariant(
              'seeded',
              title: const AutomationLocalizedText({'en': 'Seeded'}),
              scenario: const [
                MockOverride('auth', {'codeDelay': 0}),
              ],
              items: const [],
            ),
          ],
        ),
      ],
    );

    final flow = AutomationCatalogue.fromJson(_read(paths.out)).flows.single;

    expect(flow.variants.single.steps, isEmpty);
    expect(flow.fork, isNull);
  });
}

void _automationRunner_should_exportTheAppOfThePubspec() {
  test('AutomationRunner should export the app of the pubspec', () async {
    final paths = _prepare(_recordings('exported'));
    final config = AutomationRunnerConfig.fromPubspec(
      'name: sample_app\nversion: 0.5.49+254\n',
    );

    await AutomationRunner.fromDefinitions(
      ['exported', '--qa-export', paths.out, '--recordings', paths.recordings],
      config: config,
      flows: [_login(name: 'exported', isInQaCatalogue: false)],
    ).run();

    expect(_read(paths.out)['app'], {'version': '0.5.49', 'build': '254'});
    expect(
      AutomationCatalogue.fromJson(_read(paths.out)).app?.label,
      '0.5.49+254',
    );
  });
}

void _automationRunner_should_exportNoAppWithoutAVersion() {
  test('AutomationRunner should export no app without a version', () async {
    final paths = _prepare(_recordings('exported'));

    await _runRunner(
      ['exported', '--qa-export', paths.out, '--recordings', paths.recordings],
      [_login(name: 'exported', isInQaCatalogue: false)],
    );

    expect(_read(paths.out).containsKey('app'), isFalse);
  });
}
