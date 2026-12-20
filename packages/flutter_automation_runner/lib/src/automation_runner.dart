import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:collection/collection.dart';
import 'package:flutter_automation_driver/flutter_automation_driver.dart';
import 'package:flutter_automation_mock/mock_catalogue.dart';
import 'package:flutter_automation_mock/mock_section.dart';
import 'package:flutter_driver/flutter_driver.dart';
import 'package:image/image.dart' as image;
import 'package:meta/meta.dart' show visibleForTesting;

import 'package:flutter_automation_runner/src/automation_block_library.dart';
import 'package:flutter_automation_runner/src/automation_capture.dart';
import 'package:flutter_automation_runner/src/automation_capture_stages.dart';
import 'package:flutter_automation_runner/src/automation_coverage_manifest.dart';
import 'package:flutter_automation_runner/src/automation_device.dart';
import 'package:flutter_automation_runner/src/automation_driver_command.dart';
import 'package:flutter_automation_runner/src/automation_flow.dart';
import 'package:flutter_automation_runner/src/automation_frame_summary.dart';
import 'package:flutter_automation_runner/src/automation_journal_answer.dart';
import 'package:flutter_automation_runner/src/automation_keyboard_composite.dart';
import 'package:flutter_automation_runner/src/automation_probe_series.dart';
import 'package:flutter_automation_runner/src/automation_runner_config.dart';
import 'package:flutter_automation_runner/src/automation_runner_exception.dart';
import 'package:flutter_automation_runner/src/automation_screen_answer.dart';
import 'package:flutter_automation_runner/src/automation_target_rect.dart';
import 'package:flutter_automation_runner/src/definition/automation_flow_definition.dart';
import 'package:flutter_automation_runner/src/definition/flow_action_names.dart';
import 'package:flutter_automation_runner/src/definition/flow_block.dart';
import 'package:flutter_automation_runner/src/recording/automation_catalogue_builder.dart';
import 'package:flutter_automation_runner/src/recording/automation_catalogue_check.dart';
import 'package:flutter_automation_runner/src/recording/automation_recording.dart';
import 'package:flutter_automation_runner/src/recording/automation_recording_files.dart';

typedef _FrameDefect = ({
  String kind,
  int count,
  List<Map<String, Object?>> items,
});

/// A step of a capture run: its 1-based [number] in the variant and the [stage]
/// that the next user action opens. A step that is no user action belongs to
/// the stage before it.
typedef _CapturedStep = ({AutomationStep step, int number, int stage});

/// The end of a capture run: the report [fields] it adds, and the
/// [failedFrame] entry when the end frame is not ready.
typedef _RunEnd = ({
  Map<String, Object?> fields,
  Map<String, Object?>? failedFrame,
});

typedef _KeyboardScreenshot = ({
  image.Image screen,
  int insetBefore,
  int insetAfter,
});

/// {@category Utils}
///
/// Walks one variant of a flow of the app in one command. It sends the steps to
/// the app back to back and times each of them.
///
/// The app must run with `--dart-define=ENABLE_AUTOMATION=true`. The
/// project hands its [AutomationFlowDefinition]s to `runFlows`. A flow holds
/// one variant per way through its journey. The runner builds the named
/// variant from the block library, so a whole walk costs one command instead
/// of one command per tap.
///
/// ```shell
/// fvm dart run <entry point> \
///   <flow> <variant> --uri ws://127.0.0.1:51626/token=/ws
/// ```
///
/// A variant may declare the scenario it needs. The runner pushes it into the
/// app before the first step, unless the command line holds `--no-scenario`. A
/// run is therefore set up without a rebuild or an edit in Dart. `--locale`
/// saves the language in the app with `locale.save`, restarts the app, and
/// applies the language with `locale.apply`. The app launches in it when it
/// starts in `AutomationInstaller.launchLanguageCode`.
/// `--dry-run` expands the variant and prints its resolved steps. It does not
/// use a device. `--catalogue` prints every flow and block, before a `Use`
/// expands, as one line of JSON. `--record <directory>` writes the recording of
/// the run to `<directory>/<flow>/<variant>.json`: the steps, their timings and
/// the requests the mock answered in each one. `--qa-catalogue <file>` writes
/// the catalogue of the panel out of the flows and the recordings in the
/// `--recordings <directory>` folder; it uses no device. Add `--check` to
/// write nothing and test that the file and the recordings are up to date. For
/// each variant of a flow in the catalogue, the check finds a missing
/// recording, a recording of a failed run, and step labels that differ from the
/// flow. It also finds a recording that no flow or variant holds. It prints
/// one line of JSON with `ok` and the `problems`. It exits with code 1 when
/// there is a problem.
/// `--qa-export <file>` writes the catalogue of one flow, the first argument,
/// out of the recordings in the `--recordings <directory>` folder. It needs no
/// `isInQaCatalogue` and writes no requests. A variant without a passed
/// recording ends the command with an error.
/// `--timeline-out <path>` writes the raw timeline that a traced window
/// downloaded, in the Chrome trace format that DevTools and Perfetto open. It
/// gives what the frame summary does not: a mark's arguments and the full list
/// of spans inside one frame.
///
/// Stdout carries the report and nothing else. The report is one line of JSON
/// with the per-step milliseconds, the totals and, when the variant traced, the
/// frame statistics of its window. The live commentary goes to stderr. The run
/// stops at the first step that fails and exits with code 1. It names the step
/// that stopped it.
///
/// The `--qa-export` file carries the `version:` of the project `pubspec.yaml`
/// as its `app`.
final class AutomationRunner {
  static const _connectTimeout = Duration(seconds: 20);
  static const _isolateProbeTimeout = Duration(seconds: 5);
  static const _hotRestartTimeout = Duration(seconds: 60);
  static const _relaunchTimeout = Duration(seconds: 30);
  static const _relaunchPollInterval = Duration(milliseconds: 500);
  static const _serviceRegistrationTimeout = Duration(seconds: 5);
  static const _stillFrameTimeout = Duration(seconds: 3);
  static const _defaultFrameReadyGrace = Duration(seconds: 3);
  static const _frameReadyPollInterval = Duration(milliseconds: 200);
  static const _driverExtension = 'ext.flutter.driver';
  static const _uriOption = '--uri';
  static const _timelineOutOption = '--timeline-out';
  static const _dryRunFlag = '--dry-run';
  static const _catalogueFlag = '--catalogue';
  static const _noScenarioFlag = '--no-scenario';
  static const _captureOption = '--capture';
  static const _recordOption = '--record';
  static const _qaCatalogueOption = '--qa-catalogue';
  static const _qaExportOption = '--qa-export';
  static const _recordingsOption = '--recordings';
  static const _checkFlag = '--check';
  static const _systemKeyboardFlag = '--system-keyboard';
  static const _localeOption = '--locale';
  static const _uriCachePath = '.dart_tool/automation_runner_uri';
  static const _ledgerPath = '.dart_tool/automation_runner_runs.jsonl';
  static const _scenarioApplyCommand = MockCommands.scenarioApply;
  static const _localeApplyCommand = AutomationProtocol.localeApplyCommand;
  static const _localeSaveCommand = AutomationProtocol.localeSaveCommand;
  static const _screenReadCommand = AutomationProtocol.screenReadCommand;
  static const _journalReadCommand = MockCommands.journalRead;
  static const _keyboardReadCommand = AutomationProtocol.keyboardReadCommand;
  static const _endStepName = 'end';
  static const _frameReadCommand = AutomationProtocol.frameReadCommand;
  static const _keyboardScreenshotAttempts = 3;

  final List<String> args;

  final AutomationRunnerConfig config;

  final Map<String, Object?> _flows;

  final Map<String, Object?> _blocks;

  final AutomationCaptureStages _stages;

  final String? _timelineOutPath;

  final List<MockSection<Object?>> _sections;

  final Future<FlutterDriver> Function(String uri)? _driverConnector;

  final Duration _frameReadyGrace;

  bool _showsLoading = false;

  AutomationDevice? _device;
  Map<String, Object?>? _frames;

  /// Creates a runner over decoded flow and block objects, keyed by name.
  ///
  /// The [args] parameter is the command line. The [config] parameter is the
  /// project's values. The [flows] parameter maps a flow name to its flow
  /// object. The [blocks] parameter maps a block name to its block object.
  /// The [sections] parameter lists the sections of the mock, which the
  /// catalogue reads the `restartKeys` of.
  AutomationRunner(
    this.args, {
    required this.config,
    required Map<String, Object?> flows,
    required Map<String, Object?> blocks,
    List<MockSection<Object?>> sections = const [],
    @visibleForTesting
    Future<FlutterDriver> Function(String uri)? driverConnector,
    @visibleForTesting Duration frameReadyGrace = _defaultFrameReadyGrace,
  }) : _flows = flows,
       _blocks = blocks,
       _sections = sections,
       _driverConnector = driverConnector,
       _frameReadyGrace = frameReadyGrace,
       _stages = AutomationCaptureStages.fromArgs(args),
       _timelineOutPath = _tryReadTimelineOutPath(args);

  /// Creates a runner over flows written in Dart.
  ///
  /// The blocks of the runner are the ones that the `Use` items of the variants
  /// name. Two blocks that share a name and differ in their JSON end the run
  /// with an [AutomationRunnerException].
  ///
  /// The [args] parameter is the command line. The [config] parameter is the
  /// project's values. The [flows] parameter holds the flows a run may ask for.
  /// The [sections] parameter lists the sections of the mock.
  factory AutomationRunner.fromDefinitions(
    List<String> args, {
    required AutomationRunnerConfig config,
    required List<AutomationFlowDefinition> flows,
    List<MockSection<Object?>> sections = const [],
    @visibleForTesting
    Future<FlutterDriver> Function(String uri)? driverConnector,
    @visibleForTesting Duration frameReadyGrace = _defaultFrameReadyGrace,
  }) {
    return AutomationRunner(
      args,
      config: config,
      sections: sections,
      driverConnector: driverConnector,
      frameReadyGrace: frameReadyGrace,
      flows: _indexByName(
        flows.map((flow) => (name: flow.name, json: flow.toJson())),
        'flow',
      ),
      blocks: _indexByName(
        _collectBlocks(
          flows,
        ).map((block) => (name: block.name, json: block.toJson())),
        'block',
      ),
    );
  }

  /// The message of the error that a hot restart refusal ends the run with.
  ///
  /// The [uri] parameter is the Dart VM Service uri that refused.
  static String describeHotRestartRefusal(String uri) {
    return 'No flutter run answers hotRestart at $uri, so the app cannot '
        'launch on the scenario and the locale of the run. Relaunch it with '
        'flutter run and pass the new uri with $_uriOption.';
  }

  static Iterable<FlowBlock> _collectBlocks(
    List<AutomationFlowDefinition> flows,
  ) {
    final blocks = flows
        .expand((flow) => flow.variants)
        .expand((variant) => variant.items)
        .whereType<Use>()
        .map((item) => item.block);
    final collected = <FlowBlock>[];

    for (final block in blocks) {
      if (!collected.any((other) => _isSameBlock(other, block))) {
        collected.add(block);
      }
    }

    return collected;
  }

  static bool _isSameBlock(FlowBlock first, FlowBlock second) {
    return first.name == second.name &&
        const DeepCollectionEquality().equals(first.toJson(), second.toJson());
  }

  static Map<String, Object?> _indexByName(
    Iterable<({String name, Map<String, Object?> json})> items,
    String kind,
  ) {
    final index = <String, Object?>{};

    for (final item in items) {
      if (index.containsKey(item.name)) {
        throw AutomationRunnerException(
          'The $kind "${item.name}" is declared twice.',
        );
      }

      index[item.name] = item.json;
    }

    return index;
  }

  bool get _showsSystemKeyboard => args.contains(_systemKeyboardFlag);

  bool _appliesScenario(AutomationFlow flow) {
    return flow.scenarioJson != null && !args.contains(_noScenarioFlag);
  }

  /// Whether the run restarts the app before the first step. The app reads its
  /// scenario and its language once, on launch.
  bool _relaunches(AutomationFlow flow, String? locale) {
    return _appliesScenario(flow) || locale != null;
  }

  String get _usage =>
      'usage: <runner> <flow> [variant] '
      '[$_uriOption <dart vm service uri>] [$_timelineOutOption <path>] '
      '[$_dryRunFlag] [$_catalogueFlag] [$_noScenarioFlag] '
      '[$_recordOption <directory>] '
      '[$_qaCatalogueOption <file> [$_recordingsOption <directory>] '
      '[$_checkFlag]] '
      '[$_qaExportOption <file> $_recordingsOption <directory>] '
      '[$_captureOption <directory> '
      '[${AutomationCaptureStages.shootOption} <stage,stage>] '
      '[${AutomationCaptureStages.untilOption} <stage>]] '
      '[$_systemKeyboardFlag] '
      '[$_localeOption <locale code, default ${config.defaultLocale}>]';

  String get _launchClause {
    final hint = config.launchHint;

    return hint == null ? '' : ', launched with $hint';
  }

  Future<void> run() async {
    final command = Stopwatch()..start();

    if (args.contains(_catalogueFlag)) {
      stdout.writeln(jsonEncode({'flows': _flows, 'blocks': _blocks}));

      return;
    }

    final qaCataloguePath = _tryReadOption(_qaCatalogueOption, 'a file path');

    if (qaCataloguePath != null) {
      if (args.contains(_qaExportOption)) {
        throw AutomationRunnerException(_usage);
      }

      _runQaCatalogue(qaCataloguePath);

      return;
    }

    final qaExportPath = _tryReadOption(_qaExportOption, 'a file path');

    if (qaExportPath != null) {
      _runQaExport(qaExportPath);

      return;
    }

    final locale = _tryReadLocale();
    final flow = _readFlow(locale ?? config.defaultLocale);
    final capturePath = _tryReadOption(_captureOption, 'a directory');
    final recordPath = _tryReadOption(_recordOption, 'a directory');

    if (_stages.isPartial && capturePath == null) {
      throw AutomationRunnerException(_usage);
    }

    if (_stages.isPartial && recordPath != null) {
      throw AutomationRunnerException(
        'The $_recordOption option needs a full run: drop '
        '${AutomationCaptureStages.shootOption} and '
        '${AutomationCaptureStages.untilOption}.',
      );
    }

    if (args.contains(_dryRunFlag)) {
      _reportDryRun(flow, locale);

      return;
    }

    final uri = _resolveVmServiceUri();

    final launchDriver = await _connect(uri);

    final capture = capturePath == null
        ? null
        : AutomationCapture(
            capturePath,
            flow: flow.name,
            variant: flow.variant,
          );

    final setupMs = await _applyScenario(launchDriver, flow);

    if (locale != null) {
      await _sendLocale(launchDriver, _localeSaveCommand, locale);
    }

    final isRelaunched = _relaunches(flow, locale);
    final driver = isRelaunched
        ? await _relaunch(launchDriver, uri)
        : launchDriver;

    // An app that does not start in the launch language still walks the steps
    // in the language of the run.
    if (locale != null) {
      await _sendLocale(driver, _localeApplyCommand, locale);
    }

    if (_showsSystemKeyboard) {
      await _turnTextEntryEmulationOff(driver);
    }

    final isRecording = capture != null || recordPath != null;
    final launchJournal = isRecording ? await _readLaunchJournal(driver) : null;
    final steps = <Map<String, Object?>>[];
    final total = Stopwatch()..start();
    int stage = 0;
    bool isCut = false;

    _showsLoading = false;

    for (int index = 0; index < flow.steps.length; index += 1) {
      final step = flow.steps[index];

      if (capture != null && _isCutBefore(step, stage)) {
        steps.add(await _captureCutAction(driver, step, stage));

        isCut = true;
        break;
      }

      // A step answers with a list because a `probeSeries` is one step of the
      // flow and many entries of the report: one per read, so a reader walks
      // the numbers of one node without knowing how the flow was written.
      final results = capture == null
          ? await _runStepOrRecord(driver, step, isRecording: isRecording)
          : await _runCapturedStep(driver, capture, (
              step: step,
              number: index + 1,
              stage: stage,
            ));

      if (recordPath != null) {
        _addPlayJson(results, step);
      }

      steps.addAll(results);

      _showsLoading = step.showsLoading;

      if (step.isUserAction) {
        stage += 1;
      }

      if (results.any((result) => result['ok'] == false)) {
        break;
      }
    }

    total.stop();

    final runEnd = await _captureRunEnd(
      driver,
      capture,
      isCut: isCut,
      isRecording: isRecording,
      hasFrameDefect: _findFrameDefect(steps) != null,
      hasFailedStep: steps.any((step) => step['ok'] == false),
    );

    final failedFrame = runEnd.failedFrame;

    if (failedFrame != null) {
      steps.add({'label': _endStepName, ...failedFrame});
    }

    await driver.close();

    command.stop();

    final report = {
      'flow': flow.name,
      'variant': flow.variant,
      'ok': steps.every((step) => step['ok'] == true),
      'commandMs': command.elapsedMilliseconds,
      'setupMs': setupMs,
      'totalMs': total.elapsedMilliseconds,
      // A top-level key rather than the value of the `traceStop` step: the
      // ledger replaces `steps` with a count, so anything a later run is
      // compared against has to stand beside it.
      'frames': ?_frames,
      ...runEnd.fields,
      'frameDefect': ?_findFrameDefect(steps),
      'launch': ?launchJournal?.launch,
      if (isRelaunched) 'launchJournal': ?launchJournal?.records,
      if (isCut) 'until': _stages.lastStage,
      'steps': steps,
    };

    stdout.writeln(jsonEncode(report));

    if (recordPath != null) {
      AutomationRecordingFiles(recordPath).writeReport(report);
    }

    if (capture == null) {
      _appendToLedger(report, steps);
    } else {
      capture.appendReport(report);
    }

    if (report['ok'] == false) {
      exitCode = 1;
    }
  }

  /// The records read before the action of a step arrived after the last read
  /// of the step before it, and are that step's, as in a capture run.
  Future<List<Map<String, Object?>>> _runStepOrRecord(
    FlutterDriver driver,
    AutomationStep step, {
    required bool isRecording,
  }) async {
    if (!isRecording) {
      return _runStep(driver, step);
    }

    final before = step.isUserAction
        ? await _recordJournalBeforeAction(driver, step)
        : const <String, Object?>{};

    if (before['ok'] == false) {
      return [
        {'label': step.label, ..._describeStep(step), ...before},
      ];
    }

    final results = await _runStep(driver, step);

    final last = results.lastOrNull;

    if (last == null) {
      return results;
    }

    last.addAll(before);

    if (last['ok'] != true) {
      return results;
    }

    try {
      last['journal'] = (await _readJournal(driver)).records;
    } on Object catch (error) {
      stderr.writeln('fail record  ${step.label}');

      last
        ..['ok'] = false
        ..['error'] = 'Could not read the journal after ${step.label}: $error';
    }

    return results;
  }

  Future<Map<String, Object?>> _recordJournalBeforeAction(
    FlutterDriver driver,
    AutomationStep step,
  ) async {
    try {
      return {'journalBeforeAction': (await _readJournal(driver)).records};
    } on Object catch (error) {
      stderr.writeln('fail record  ${step.label}');

      return {
        'ok': false,
        'error': 'Could not read the journal before ${step.label}: $error',
      };
    }
  }

  Future<Map<String, Object?>> _recordEndJournal(FlutterDriver driver) async {
    try {
      return {'endJournal': (await _readJournal(driver)).records};
    } on Object catch (error) {
      stderr.writeln('fail record  end journal');

      return {'endJournalError': '$error'};
    }
  }

  void _runQaCatalogue(String path) {
    final recordingsPath = _tryReadOption(_recordingsOption, 'a directory');
    final recordings = recordingsPath == null
        ? const <AutomationRecording>[]
        : AutomationRecordingFiles(recordingsPath).readAll();
    final catalogue = AutomationCatalogueBuilder(
      flows: _flows,
      recordings: recordings,
      sections: _sections,
      dateFormats: config.dateFormats,
      dateValueKeys: config.dateValueKeys,
      groupOrder: config.groupOrder,
    ).build();
    final text = const JsonEncoder.withIndent('  ').convert(catalogue.toJson());

    if (args.contains(_checkFlag)) {
      _checkQaCatalogue(path, text, recordings);

      return;
    }

    final file = File(path);

    file.parent.createSync(recursive: true);
    file.writeAsStringSync(text);
    stdout.writeln(
      jsonEncode({'qaCatalogue': path, 'flows': catalogue.flows.length}),
    );
  }

  void _runQaExport(String path) {
    if (args.contains(_checkFlag)) {
      throw AutomationRunnerException(_usage);
    }

    final name = _readFlowName();
    final recordingsPath = _tryReadOption(_recordingsOption, 'a directory');

    if (recordingsPath == null) {
      throw AutomationRunnerException(
        'The $_qaExportOption option needs the $_recordingsOption option.',
      );
    }

    final recordings = AutomationRecordingFiles(
      recordingsPath,
    ).readAll().where((recording) => recording.flow == name).toList();
    final problems = AutomationCatalogueCheck(
      flows: {
        name: {
          ...CatalogueJson.asObject(_flows[name]),
          AutomationCatalogueBuilder.isInQaCatalogueKey: true,
        },
      },
      blocks: _blocks,
      finders: config.finderRegistry,
      locale: config.defaultLocale,
      recordings: recordings,
    ).findProblems();

    if (problems.isNotEmpty) {
      throw AutomationRunnerException(
        'The recordings of "$name" do not match the flow: '
        '${problems.join('; ')}.',
      );
    }

    final catalogue = AutomationCatalogueBuilder(
      flows: _flows,
      recordings: recordings,
      sections: _sections,
      dateFormats: config.dateFormats,
      dateValueKeys: config.dateValueKeys,
      groupOrder: config.groupOrder,
    ).buildExport(name, app: config.app);
    final file = File(path);

    file.parent.createSync(recursive: true);
    file.writeAsStringSync(
      const JsonEncoder.withIndent('  ').convert(catalogue.toJson()),
    );
    stdout.writeln(jsonEncode({'qaExport': path, 'flow': name}));
  }

  void _checkQaCatalogue(
    String path,
    String text,
    List<AutomationRecording> recordings,
  ) {
    final file = File(path);
    final problems = [
      if (!file.existsSync() || file.readAsStringSync() != text)
        '$path: the file is out of date',
      ...AutomationCatalogueCheck(
        flows: _flows,
        blocks: _blocks,
        finders: config.finderRegistry,
        locale: config.defaultLocale,
        recordings: recordings,
      ).findProblems(),
    ];

    stdout.writeln(
      jsonEncode({
        'qaCatalogue': path,
        'ok': problems.isEmpty,
        'problems': problems,
      }),
    );

    if (problems.isNotEmpty) {
      exitCode = 1;
    }
  }

  String? _tryReadOption(String option, String expected) {
    final index = args.indexOf(option);

    if (index < 0) {
      return null;
    }

    if (index + 1 >= args.length || args[index + 1].startsWith('-')) {
      throw AutomationRunnerException('The $option option needs $expected.');
    }

    return args[index + 1];
  }

  static String? _tryReadTimelineOutPath(List<String> args) {
    final index = args.indexOf(_timelineOutOption);

    if (index < 0) {
      return null;
    }

    if (index + 1 >= args.length || args[index + 1].startsWith('-')) {
      throw const AutomationRunnerException(
        'The $_timelineOutOption option needs a file path.',
      );
    }

    return args[index + 1];
  }

  String? _tryReadLocale() {
    final index = args.indexOf(_localeOption);

    if (index < 0) {
      return null;
    }

    if (index + 1 >= args.length || args[index + 1].startsWith('-')) {
      throw const AutomationRunnerException(
        'The $_localeOption option needs a locale code.',
      );
    }

    return args[index + 1];
  }

  /// Prints the steps that the variant expands to, and does not touch a device.
  ///
  /// The runner builds a flow from blocks. This output therefore tells a
  /// malformed reference or an unresolved parameter apart from a step that the
  /// app failed.
  void _reportDryRun(AutomationFlow flow, String? locale) {
    stderr.writeln('${flow.id}: ${flow.steps.length} steps');

    for (final step in flow.steps) {
      stderr.writeln('  ${step.action.padRight(16)}${step.label}');
    }

    stdout.writeln(
      jsonEncode({
        'flow': flow.name,
        'variant': flow.variant,
        'dryRun': true,
        'entry': ?flow.entry?.toJson(),
        'stateOf': ?flow.stateOf,
        'scenario': _appliesScenario(flow) ? flow.scenarioJson : const {},
        'appliesScenario': _appliesScenario(flow),
        'relaunches': _relaunches(flow, locale),
        'steps': flow.steps.map(_reportDryRunStep).toList(),
      }),
    );
  }

  /// The step as [AutomationStep.toReport] prints it, beside the finder that
  /// the run sends to the driver in its locale.
  Map<String, Object?> _reportDryRunStep(AutomationStep step) {
    return {...step.toReport(), 'finder': ?step.finder?.serialize()};
  }

  void _appendToLedger(
    Map<String, Object?> report,
    List<Map<String, Object?>> steps,
  ) {
    final entry = {
      ...report,
      'steps': steps.length,
      'failed': steps
          .where((step) => step['ok'] == false)
          .map((step) => step['label'])
          .toList(),
    };

    File(
      _ledgerPath,
    ).writeAsStringSync('${jsonEncode(entry)}\n', mode: FileMode.append);
  }

  String _readFlowName() {
    final name = args.firstOrNull;

    if (name == null || name.startsWith('-')) {
      throw AutomationRunnerException(_usage);
    }

    if (!_flows.containsKey(name)) {
      throw AutomationRunnerException(
        'No flow "$name". Known flows: ${_flows.keys.toList()}.',
      );
    }

    return name;
  }

  AutomationFlow _readFlow(String locale) {
    final name = _readFlowName();

    return AutomationFlow.fromJson(
      name: name,
      variant: _readVariant(),
      json: _flows[name],
      blocks: AutomationBlockLibrary.fromJson(_blocks),
      finders: config.finderRegistry,
      locale: locale,
    );
  }

  String? _readVariant() {
    final variant = args.elementAtOrNull(1);

    if (variant == null || variant.startsWith('-')) {
      return null;
    }

    return variant;
  }

  String _resolveVmServiceUri() {
    final index = args.indexOf(_uriOption);

    if (index >= 0 && index + 1 < args.length) {
      return args[index + 1];
    }

    final cache = File(_uriCachePath);

    if (cache.existsSync()) {
      return cache.readAsStringSync().trim();
    }

    throw const AutomationRunnerException(
      'No Dart VM Service uri. Pass $_uriOption <uri> once — the run caches it '
      'in $_uriCachePath and reuses it until the app is relaunched. The uri is '
      'in the flutter run log, and in the Dart MCP listConnectedApps answer.',
    );
  }

  Future<FlutterDriver> _connect(String uri, {int? isolateNumber}) async {
    final driverConnector = _driverConnector;

    if (driverConnector != null) {
      return driverConnector(uri);
    }

    try {
      final driver = await FlutterDriver.connect(
        dartVmServiceUrl: uri,
        isolateNumber:
            isolateNumber ?? await _tryResolveDriverIsolateNumber(uri),
        logCommunicationToFile: false,
      ).timeout(_connectTimeout);

      File(_uriCachePath).writeAsStringSync(uri);

      return driver;
    } on Object catch (error) {
      throw AutomationRunnerException(
        'No drivable app at $uri: $error\n'
        'Relaunch it with --dart-define=ENABLE_AUTOMATION=true, then pass '
        'the new uri with $_uriOption.',
      );
    }
  }

  /// The number of the isolate that the driver answers from. It is `null` when
  /// the probe reaches none, and the first isolate of the app then stands as
  /// the pick.
  ///
  /// A hot restart leaves the app with more than one `main` isolate, and the
  /// restarted one is not the first of them. `FlutterDriver.connect` with no
  /// number takes that first isolate, so the connection times out on an app
  /// that runs and accepts the driver.
  ///
  /// The [excluded] parameter names an isolate that the probe passes over, the
  /// one that a restart replaced.
  Future<int?> _tryResolveDriverIsolateNumber(
    String uri, {
    int? excluded,
  }) async {
    try {
      return await _readDriverIsolateNumber(
        uri,
        excluded: excluded,
      ).timeout(_isolateProbeTimeout);
    } on Object {
      return null;
    }
  }

  Future<int?> _readDriverIsolateNumber(String uri, {int? excluded}) async {
    final socket = await WebSocket.connect(uri);

    try {
      return await _findDriverIsolateNumber(
        _VmServiceSession(socket),
        excluded: excluded,
      );
    } finally {
      await socket.close();
    }
  }

  Future<int?> _findDriverIsolateNumber(
    _VmServiceSession session, {
    int? excluded,
  }) async {
    final vm = await session.tryCall(id: 'getVM', method: 'getVM');

    final isolates = vm?['isolates'];

    if (isolates is! List) {
      return null;
    }

    for (final isolate in isolates.whereType<Map<String, Object?>>()) {
      final number = await _tryReadDriverIsolateNumber(session, isolate);

      if (number != null && number != excluded) {
        return number;
      }
    }

    return null;
  }

  /// The number of this isolate, given it carries the driver extension.
  Future<int?> _tryReadDriverIsolateNumber(
    _VmServiceSession session,
    Map<String, Object?> isolateRef,
  ) async {
    final id = isolateRef['id'];
    final number = int.tryParse('${isolateRef['number']}');

    if (id is! String || number == null) {
      return null;
    }

    final isolate = await session.tryCall(
      id: 'getIsolate-$id',
      method: 'getIsolate',
      params: {'isolateId': id},
    );

    final extensions = isolate?['extensionRPCs'];

    if (extensions is! List || !extensions.contains(_driverExtension)) {
      return null;
    }

    return number;
  }

  /// Pushes the scenario of the variant into the app.
  ///
  /// Returns the milliseconds it cost. It returns zero when the variant names
  /// no scenario, and the run then walks the app in whatever state it
  /// launched in.
  Future<int> _applyScenario(FlutterDriver driver, AutomationFlow flow) async {
    final scenarioJson = flow.scenarioJson;

    if (scenarioJson == null || !_appliesScenario(flow)) {
      return 0;
    }

    final watch = Stopwatch()..start();

    try {
      final answer = await driver.requestData(
        jsonEncode({
          'command': _scenarioApplyCommand,
          'scenario': scenarioJson,
        }),
      );

      watch.stop();
      stderr.writeln('ok   ${watch.elapsedMilliseconds}ms  mock $answer');

      return watch.elapsedMilliseconds;
    } on Object catch (error) {
      throw AutomationRunnerException(
        'The app refused the scenario of ${flow.id}: $error\n'
        'A variant naming a scenario needs an app that answers '
        '$_scenarioApplyCommand$_launchClause.',
      );
    }
  }

  /// Restarts the app so that it launches on the scenario and the locale just
  /// applied. Then it connects to the restarted app.
  ///
  /// The app reads its session, its language, and the link and the push that
  /// opened it, once, on launch. `scenario.apply` saves the scenario that the
  /// next launch seeds from. `locale.save` saves the language that the next
  /// launch reads. The restart is the `hotRestart` method that
  /// `flutter run` registers on the app's websocket.
  Future<FlutterDriver> _relaunch(FlutterDriver driver, String uri) async {
    final watch = Stopwatch()..start();

    final launchIsolate = await _tryResolveDriverIsolateNumber(uri);

    await driver.close();
    await _hotRestart(uri);

    final isolate = await _waitForDriverIsolate(uri, excluded: launchIsolate);
    final restartedDriver = await _connect(uri, isolateNumber: isolate);

    // The extension registers before `runApp`, so a step sent on connect can
    // reach an app with no root widget yet.
    await restartedDriver.waitUntilFirstFrameRasterized();
    await _waitPastSplash(restartedDriver);

    watch.stop();
    stderr.writeln('ok   ${watch.elapsedMilliseconds}ms  relaunch');

    return restartedDriver;
  }

  Future<void> _hotRestart(String uri) async {
    final socket = await WebSocket.connect(uri);

    try {
      if (await _tryHotRestart(_VmServiceSession(socket))) {
        return;
      }
    } finally {
      await socket.close();
    }

    throw AutomationRunnerException(describeHotRestartRefusal(uri));
  }

  /// `flutter run` registers `hotRestart` under the number of whichever client
  /// it was. A call to a number that nobody registered never answers. The
  /// method therefore comes from the `ServiceRegistered` event that the
  /// `Service` stream replays to a new listener.
  Future<bool> _tryHotRestart(_VmServiceSession session) async {
    final registration = session.answers.firstWhere(
      _isHotRestartRegistration,
      orElse: () => const {},
    );

    await session.tryCall(
      id: 'streamListen-Service',
      method: 'streamListen',
      params: {'streamId': 'Service'},
    );

    try {
      final method = _readRegisteredMethod(
        await registration.timeout(_serviceRegistrationTimeout),
      );

      final answer = await session
          .tryCall(id: 'hotRestart', method: method, params: {'pause': false})
          .timeout(_hotRestartTimeout);

      return answer != null;
    } on TimeoutException {
      return false;
    }
  }

  static bool _isHotRestartRegistration(Map<String, Object?> message) {
    final event = _readServiceEvent(message);

    return event?['kind'] == 'ServiceRegistered' &&
        event?['service'] == 'hotRestart';
  }

  static String _readRegisteredMethod(Map<String, Object?> message) {
    return '${_readServiceEvent(message)?['method']}';
  }

  static Map<String, Object?>? _readServiceEvent(Map<String, Object?> message) {
    final params = message['params'];

    if (params is! Map<String, Object?>) {
      return null;
    }

    final event = params['event'];

    return event is Map<String, Object?> ? event : null;
  }

  /// The relaunched app starts on the splash and opens its first screen once
  /// its startup requests complete, which the screen it logs states.
  Future<void> _waitPastSplash(FlutterDriver driver) async {
    final watch = Stopwatch()..start();

    while (watch.elapsed < _relaunchTimeout) {
      final answer = await _readScreen(driver);

      if (answer.isPastSplash(config.splashScreen)) {
        return;
      }

      await Future<void>.delayed(_relaunchPollInterval);
    }

    throw AutomationRunnerException(
      'The app restarted but logged no screen past '
      'the splash within ${_relaunchTimeout.inSeconds} s.',
    );
  }

  Future<int> _waitForDriverIsolate(String uri, {int? excluded}) async {
    final watch = Stopwatch()..start();

    while (watch.elapsed < _relaunchTimeout) {
      final number = await _tryResolveDriverIsolateNumber(
        uri,
        excluded: excluded,
      );

      if (number != null) {
        return number;
      }

      await Future<void>.delayed(_relaunchPollInterval);
    }

    throw AutomationRunnerException(
      'The app restarted but registered no driver '
      'within ${_relaunchTimeout.inSeconds} s.',
    );
  }

  Future<void> _sendLocale(
    FlutterDriver driver,
    String command,
    String locale,
  ) async {
    try {
      final answer = await driver.requestData(
        jsonEncode({'command': command, AutomationProtocol.localeKey: locale}),
      );

      stderr.writeln('ok   $command $answer');
    } on Object catch (error) {
      throw AutomationRunnerException(
        'The app refused the locale "$locale": $error\n'
        'The $_localeOption option needs an app that passes a localeApplier '
        'to AutomationInstaller.maybeInstall, which registers '
        '$_localeSaveCommand and $_localeApplyCommand.',
      );
    }
  }

  /// The system keyboard rises for a field that has focus while the own text
  /// input of the driver is off. The runner turns that input off before the
  /// first step can focus a field.
  Future<void> _turnTextEntryEmulationOff(FlutterDriver driver) async {
    try {
      await driver.setTextEntryEmulation(enabled: false);
    } on Object catch (error) {
      throw AutomationRunnerException(
        'The app refused to turn text entry emulation off: $error',
      );
    }
  }

  /// Empties the journal before the first step. The answer holds the record of
  /// the launch. Its records are those of the launch only after a restart: an
  /// app that the run did not restart also holds records of earlier work.
  Future<AutomationJournalAnswer> _readLaunchJournal(
    FlutterDriver driver,
  ) async {
    try {
      return await _readJournal(driver);
    } on Object catch (error) {
      throw AutomationRunnerException(
        'The app refused $_journalReadCommand: $error\n'
        'A capture run needs an app that answers '
        '$_journalReadCommand$_launchClause.',
      );
    }
  }

  bool _isCutBefore(AutomationStep step, int stage) {
    return step.isUserAction && _stages.stopsBefore(stage);
  }

  /// The entry of the action at which `--until` stops the walk. The run does
  /// not send the action, and its `journalBeforeAction` closes the journal of
  /// the stage before it.
  Future<Map<String, Object?>> _captureCutAction(
    FlutterDriver driver,
    AutomationStep step,
    int stage,
  ) async {
    return {
      'label': step.label,
      ..._describeStep(step),
      'ok': true,
      ...await _captureUnshotAction(
        driver,
        step,
        shouldKeepRecords: _stages.shoots(stage - 1),
      ),
    };
  }

  Future<List<Map<String, Object?>>> _runCapturedStep(
    FlutterDriver driver,
    AutomationCapture capture,
    _CapturedStep capturedStep,
  ) async {
    final (:step, number: _, :stage) = capturedStep;

    final screenshot = await _captureBeforeAction(
      driver,
      capture,
      capturedStep,
    );

    if (screenshot['ok'] == false) {
      return [
        {'label': step.label, ..._describeStep(step), ...screenshot},
      ];
    }

    final results = await _runStep(driver, step);

    final last = results.lastOrNull;

    if (last == null) {
      return results;
    }

    last.addAll(screenshot);

    if (last['ok'] == true) {
      final journalStage = step.isUserAction ? stage : stage - 1;

      last.addAll(
        await _captureJournal(
          driver,
          step,
          shouldKeepRecords: _stages.shoots(journalStage),
        ),
      );
    }

    return results;
  }

  /// The records read before the action of a stage arrived after the last
  /// read of the stage before it, and are that stage's.
  Future<Map<String, Object?>> _captureBeforeAction(
    FlutterDriver driver,
    AutomationCapture capture,
    _CapturedStep capturedStep,
  ) async {
    final (:step, number: _, :stage) = capturedStep;

    if (!step.isUserAction) {
      return const {};
    }

    if (_stages.shoots(stage)) {
      return _captureScreenBeforeAction(driver, capture, capturedStep);
    }

    return _captureUnshotAction(
      driver,
      step,
      shouldKeepRecords: _stages.shoots(stage - 1),
    );
  }

  /// The run reads the texts of the frame before its screenshot: a toast can
  /// leave the screen while the run encodes the PNG.
  Future<Map<String, Object?>> _captureScreenBeforeAction(
    FlutterDriver driver,
    AutomationCapture capture,
    _CapturedStep capturedStep,
  ) async {
    final (:step, :number, :stage) = capturedStep;

    final check = await _checkFrame(driver, step: number, label: step.label);

    if (check != null) {
      return check;
    }

    final journal = await _captureJournalBeforeAction(
      driver,
      step,
      shouldKeepRecords: _stages.shoots(stage - 1),
      shouldMeasureTarget: true,
    );

    if (journal['ok'] == false) {
      return journal;
    }

    return {
      ...await _captureScreenshot(driver, capture, step, number),
      ...journal,
    };
  }

  /// `journal.read` empties the journal, so a stage left unshot still reads
  /// it, to keep its records out of the next stage's.
  Future<Map<String, Object?>> _captureUnshotAction(
    FlutterDriver driver,
    AutomationStep step, {
    required bool shouldKeepRecords,
  }) async {
    await _waitForStillFrame(driver);

    return {
      'screenshot': null,
      ...await _captureJournalBeforeAction(
        driver,
        step,
        shouldKeepRecords: shouldKeepRecords,
        shouldMeasureTarget: false,
      ),
    };
  }

  Future<Map<String, Object?>> _captureScreenshot(
    FlutterDriver driver,
    AutomationCapture capture,
    AutomationStep step,
    int stepNumber,
  ) async {
    try {
      return {
        'screenshot': capture.saveScreenshot(
          screen: await _takeScreenshot(driver),
          step: stepNumber,
        ),
      };
    } on Object catch (error) {
      stderr.writeln('fail capture  ${step.label}');

      return {
        'screenshot': null,
        'ok': false,
        'error': 'Could not capture the screen before ${step.label}: $error',
      };
    }
  }

  Future<Map<String, Object?>> _captureJournalBeforeAction(
    FlutterDriver driver,
    AutomationStep step, {
    required bool shouldKeepRecords,
    required bool shouldMeasureTarget,
  }) async {
    try {
      final journal = await _readJournal(driver);
      final screen = await _readScreen(
        driver,
        shouldReadTexts: true,
        shouldReadWidgets: true,
      );

      return {
        'journalBeforeAction': shouldKeepRecords ? journal.records : const [],
        'texts': screen.texts,
        'widgets': screen.widgets,
        if (shouldMeasureTarget)
          ...await _captureTargetRect(driver, step, screen.view),
      };
    } on Object catch (error) {
      stderr.writeln('fail capture  ${step.label}');

      return {
        'ok': false,
        'error': 'Could not read the journal before ${step.label}: $error',
      };
    }
  }

  Future<Map<String, Object?>> _captureTargetRect(
    FlutterDriver driver,
    AutomationStep step,
    AutomationViewSize? view,
  ) async {
    final finder = step.finder;

    if (finder == null) {
      return const {};
    }

    try {
      final rect = await _readTargetRect(driver, step, finder, view);

      return {'targetRect': rect.toJson()};
    } on Object catch (error) {
      stderr.writeln('     no target rect  ${step.label}: $error');

      return {'targetRectError': '$error'};
    }
  }

  Future<AutomationTargetRect> _readTargetRect(
    FlutterDriver driver,
    AutomationStep step,
    SerializableFinder finder,
    AutomationViewSize? view,
  ) async {
    if (view == null) {
      throw StateError(
        '$_screenReadCommand answered no view of a positive size.',
      );
    }

    return AutomationTargetRect.fromOffsets(
      topLeft: await driver.getTopLeft(finder, timeout: step.timeout),
      bottomRight: await driver.getBottomRight(finder, timeout: step.timeout),
      view: view,
    );
  }

  Future<List<Map<String, Object?>>> _runStep(
    FlutterDriver driver,
    AutomationStep step,
  ) async {
    if (step.action == FlowActionNames.probeSeries) {
      return _runProbeSeries(driver, step);
    }

    return [await _report(step.label, step, () => _sendStep(driver, step))];
  }

  Future<Map<String, Object?>> _captureJournal(
    FlutterDriver driver,
    AutomationStep step, {
    required bool shouldKeepRecords,
  }) async {
    try {
      final journal = await _readJournal(driver);
      final screen = await _readScreen(driver, shouldReadTexts: true);

      return {
        'journal': shouldKeepRecords ? journal.records : const [],
        'screen': screen.screen,
        'textsAfterStep': screen.texts,
      };
    } on Object catch (error) {
      stderr.writeln('fail capture  ${step.label}');

      return {
        'ok': false,
        'error': 'Could not read the journal after ${step.label}: $error',
      };
    }
  }

  Object? _findFrameDefect(List<Map<String, Object?>> steps) {
    return steps.lastOrNull?['frameDefect'];
  }

  Future<_RunEnd> _captureRunEnd(
    FlutterDriver driver,
    AutomationCapture? capture, {
    required bool isCut,
    required bool isRecording,
    required bool hasFrameDefect,
    required bool hasFailedStep,
  }) async {
    if (capture != null && hasFrameDefect) {
      return (fields: const <String, Object?>{}, failedFrame: null);
    }

    if (capture == null) {
      return (
        fields: isRecording
            ? await _recordEndJournal(driver)
            : const <String, Object?>{},
        failedFrame: null,
      );
    }

    if (isCut) {
      return (fields: await _readManifest(driver), failedFrame: null);
    }

    final failedFrame = hasFailedStep
        ? null
        : await _checkFrame(driver, step: _endStepName);

    if (failedFrame != null) {
      return (
        fields: {
          ...await _captureEndJournal(driver),
          ...await _readManifest(driver),
        },
        failedFrame: failedFrame,
      );
    }

    return (
      fields: {
        // The texts come first: a toast can leave the screen while the run
        // encodes the PNG.
        ...await _captureEndJournal(driver),
        ...await _captureEndScreenshot(driver, capture),
        ...await _readManifest(driver),
      },
      failedFrame: null,
    );
  }

  Future<Map<String, Object?>> _captureEndScreenshot(
    FlutterDriver driver,
    AutomationCapture capture,
  ) async {
    try {
      return {
        'endScreenshot': capture.saveEndScreenshot(
          screen: await _takeScreenshot(driver),
        ),
      };
    } on Object catch (error) {
      stderr.writeln('fail capture  end screenshot');

      return {'endScreenshotError': '$error'};
    }
  }

  /// Waits until the frame is still, then reads whether it is ready. It answers
  /// `null` for a frame that is ready or that the flow declares a loading
  /// state. A frame that is not ready gives a failed step entry that holds the
  /// `frameDefect`: its `step`, its `kind`, and its `count` and `items` when
  /// the defect has them. A frame that the driver cannot read gives a failed
  /// step entry that holds only the `error`.
  ///
  /// The [step] parameter is the number of the step the frame precedes, or the
  /// name of the end frame. A frame that is not still within the timeout has
  /// the kind `animating`. A frame that is still but has an image that no
  /// decoded frame fills, or an empty text, keeps being read until it is
  /// ready or the grace has passed. It then has the kind `loadingImage` or
  /// `emptyText`.
  Future<Map<String, Object?>?> _checkFrame(
    FlutterDriver driver, {
    required Object step,
    String? label,
  }) async {
    final isAnimating = await _isAnimating(driver);

    if (_showsLoading) {
      return null;
    }

    try {
      final _FrameDefect? defect = isAnimating
          ? _animatingDefect()
          : await _pollFrameDefect(driver);

      return defect == null ? null : _describeFrameDefect(step, label, defect);
    } on Object catch (error) {
      final frame = label == null
          ? 'the end frame'
          : 'the frame before step $step';

      stderr.writeln('fail capture  frame of step $step');

      return {
        'ok': false,
        'error':
            'Could not read $frame: $error\n'
            'A capture run needs an app that answers $_frameReadCommand '
            '(flutter_automation_driver 0.12.0 or later)$_launchClause.',
      };
    }
  }

  /// A read after the first one means the frame moved while the runner waited,
  /// so a frame that reads ready is checked for animation once more.
  Future<_FrameDefect?> _pollFrameDefect(FlutterDriver driver) async {
    final deadline = Stopwatch()..start();
    int reads = 0;

    while (true) {
      final defect = await _readFrameDefect(driver);

      reads += 1;

      if (defect == null) {
        return reads > 1 && await _isAnimating(driver)
            ? _animatingDefect()
            : null;
      }

      if (deadline.elapsed >= _frameReadyGrace) {
        return defect;
      }

      await Future<void>.delayed(_frameReadyPollInterval);
    }
  }

  _FrameDefect _animatingDefect() {
    return (kind: 'animating', count: 0, items: <Map<String, Object?>>[]);
  }

  Future<_FrameDefect?> _readFrameDefect(FlutterDriver driver) async {
    final response = await driver.requestData(
      jsonEncode({'command': _frameReadCommand}),
    );

    final answer = jsonDecode(response);

    if (answer is! Map<String, Object?>) {
      throw StateError('$_frameReadCommand did not return an object.');
    }

    final loadingImages = answer[AutomationProtocol.loadingImagesKey];
    final emptyTexts = answer[AutomationProtocol.emptyTextsKey];

    if (loadingImages is! int || emptyTexts is! int) {
      throw StateError(
        '$_frameReadCommand did not return the "loadingImages" and the '
        '"emptyTexts" counts.',
      );
    }

    if (loadingImages > 0) {
      return (
        kind: 'loadingImage',
        count: loadingImages,
        items: _readItems(answer[AutomationProtocol.loadingImageItemsKey]),
      );
    }

    return emptyTexts > 0
        ? (
            kind: 'emptyText',
            count: emptyTexts,
            items: _readItems(answer[AutomationProtocol.emptyTextItemsKey]),
          )
        : null;
  }

  List<Map<String, Object?>> _readItems(Object? items) {
    if (items is! List<Object?>) {
      return const [];
    }

    return [
      for (final item in items)
        if (item is Map<String, Object?>)
          {
            AutomationProtocol.rectKey: item[AutomationProtocol.rectKey],
            AutomationProtocol.targetKey: item[AutomationProtocol.targetKey],
          },
    ];
  }

  String _describeItem(Map<String, Object?> item) {
    final target = item[AutomationProtocol.targetKey];
    final rect = item[AutomationProtocol.rectKey];

    return 'first at $rect, inside ${target ?? 'no marked widget'}';
  }

  Map<String, Object?> _describeFrameDefect(
    Object step,
    String? label,
    _FrameDefect defect,
  ) {
    final reason = switch (defect.kind) {
      'animating' =>
        'the frame was still animating after ${_stillFrameTimeout.inSeconds}s',
      'loadingImage' => '${defect.count} image(s) had no frame yet',
      _ => '${defect.count} text(s) were empty',
    };
    final isEndFrame = label == null;
    final where = isEndFrame ? 'the end frame' : 'the frame before $label';

    stderr.writeln('fail frame    step $step  ${defect.kind}');

    final firstItem = defect.items.firstOrNull;
    final itemClause = firstItem == null
        ? ''
        : ' (${_describeItem(firstItem)})';

    return {
      'ok': false,
      // The atlas reads a step with a `screenshot` key as a stage, and the end
      // frame is none.
      if (!isEndFrame) 'screenshot': null,
      'frameDefect': {
        'step': step,
        'kind': defect.kind,
        if (defect.count > 0) 'count': defect.count,
        if (defect.items.isNotEmpty) 'items': defect.items,
      },
      'error':
          'Frame defect at step $step: $where is not ready: $reason'
          '$itemClause.',
    };
  }

  Future<bool> _isAnimating(FlutterDriver driver) async {
    try {
      await driver.waitUntilNoTransientCallbacks(timeout: _stillFrameTimeout);

      return false;
    } on DriverError {
      return true;
    }
  }

  /// A stage that is not shot has no frame to judge, so the run waits for the
  /// frame to settle and goes on.
  Future<void> _waitForStillFrame(FlutterDriver driver) async {
    if (await _isAnimating(driver)) {
      stderr.writeln(
        '     still animating after ${_stillFrameTimeout.inSeconds}s',
      );
    }
  }

  Future<image.Image> _takeScreenshot(FlutterDriver driver) async {
    if (!_showsSystemKeyboard) {
      return _decodeScreenshot(await driver.screenshot());
    }

    for (int attempt = 1; ; attempt += 1) {
      final (:screen, :insetBefore, :insetAfter) =
          await _takeKeyboardScreenshot(driver);

      if (insetBefore == insetAfter) {
        return screen;
      }

      if (attempt == _keyboardScreenshotAttempts) {
        throw StateError(
          'The keyboard stood $insetBefore px high before the device '
          'screenshot and $insetAfter px after it, on each of '
          '$_keyboardScreenshotAttempts attempts.',
        );
      }
    }
  }

  /// The driver renders the Flutter layer alone, so the run reads a system
  /// keyboard over it from a screenshot of the device. The run reads the
  /// keyboard height before the first screenshot and after the last. A keyboard
  /// that still moves gives two heights, and the run takes its shot again.
  Future<_KeyboardScreenshot> _takeKeyboardScreenshot(
    FlutterDriver driver,
  ) async {
    final insetBefore = await _readKeyboardInset(driver);

    final screen = _decodeScreenshot(await driver.screenshot());

    if (insetBefore <= 0) {
      return (
        screen: screen,
        insetBefore: insetBefore,
        insetAfter: await _readKeyboardInset(driver),
      );
    }

    final device = await _resolveDevice(driver);
    final deviceScreen = await device.takeScreenshot();
    final insetAfter = await _readKeyboardInset(driver);

    return (
      screen: AutomationKeyboardComposite.compose(
        screen: screen,
        deviceScreen: _decodeScreenshot(deviceScreen),
        keyboardInset: insetBefore,
      ),
      insetBefore: insetBefore,
      insetAfter: insetAfter,
    );
  }

  image.Image _decodeScreenshot(List<int> bytes) {
    final screen = image.decodeImage(Uint8List.fromList(bytes));

    if (screen == null) {
      throw StateError('A screenshot is not an image.');
    }

    return screen;
  }

  /// The height of the system keyboard in physical pixels, zero while none
  /// stands.
  Future<int> _readKeyboardInset(FlutterDriver driver) async {
    final response = await driver.requestData(
      jsonEncode({'command': _keyboardReadCommand}),
    );

    if (jsonDecode(response) case {'inset': final num inset}) {
      return inset.round();
    }

    throw StateError(
      '$_keyboardReadCommand did not return an {"inset"} object.',
    );
  }

  Future<AutomationDevice> _resolveDevice(FlutterDriver driver) async {
    final device = _device;

    if (device != null) {
      return device;
    }

    final foundDevice = await AutomationDevice.find(
      (await _readScreen(driver)).platform,
    );

    _device = foundDevice;

    return foundDevice;
  }

  Future<Map<String, Object?>> _captureEndJournal(FlutterDriver driver) async {
    try {
      final journal = await _readJournal(driver);
      final screen = await _readScreen(
        driver,
        shouldReadTexts: true,
        shouldReadWidgets: true,
      );

      return {
        'endJournal': journal.records,
        'endTexts': screen.texts,
        'endWidgets': screen.widgets,
      };
    } on Object catch (error) {
      stderr.writeln('fail capture  end journal');

      return {'endJournalError': '$error'};
    }
  }

  Future<AutomationScreenAnswer> _readScreen(
    FlutterDriver driver, {
    bool shouldReadTexts = false,
    bool shouldReadWidgets = false,
  }) async {
    final response = await driver.requestData(
      jsonEncode({
        'command': _screenReadCommand,
        if (shouldReadTexts) AutomationProtocol.textsKey: true,
        if (shouldReadWidgets) AutomationProtocol.widgetsKey: true,
      }),
    );

    return AutomationScreenAnswer.fromJson(jsonDecode(response));
  }

  /// The app empties its journal on every read.
  Future<AutomationJournalAnswer> _readJournal(FlutterDriver driver) async {
    final response = await driver.requestData(
      jsonEncode({'command': _journalReadCommand}),
    );

    return AutomationJournalAnswer.fromJson(jsonDecode(response));
  }

  /// A profile build keeps no coverage, so its run carries the error instead.
  Future<Map<String, Object?>> _readManifest(FlutterDriver driver) async {
    try {
      return {
        'manifest': await AutomationCoverageManifest.read(
          driver,
          appPackagePrefix: config.packagePrefix,
        ),
      };
    } on Object catch (error) {
      stderr.writeln('fail capture  manifest');

      return {'manifestError': '$error'};
    }
  }

  /// Cycles the step's probes until its window has elapsed.
  ///
  /// The window is time, not a count of cycles, because a probe is a driver
  /// round trip. The same count covers a shorter slice of the movement on a
  /// faster machine. Coverage would then track the machine instead of the
  /// animation.
  Future<List<Map<String, Object?>>> _runProbeSeries(
    FlutterDriver driver,
    AutomationStep step,
  ) async {
    final phase = Stopwatch()..start();
    final reads = <Map<String, Object?>>[];
    final positionsByProbeName = <String, List<double>>{};

    for (int cycle = 0; phase.elapsed < step.duration; cycle += 1) {
      final dueProbes = step.probes
          .where((probe) => probe.after <= phase.elapsed)
          .toList(growable: false);

      final cycleReads = await _runProbeCycle(driver, step, cycle, dueProbes);

      reads.addAll(cycleReads);
      _recordProbePositions(
        probes: dueProbes,
        reads: cycleReads,
        positionsByProbeName: positionsByProbeName,
      );

      if (cycleReads.any((read) => read['ok'] == false)) {
        break;
      }
    }

    if (reads.any((read) => read['ok'] == false)) {
      return reads;
    }

    final signChanges = _resolveSignChangesByProbeName(positionsByProbeName);

    if (signChanges.isEmpty) {
      return reads;
    }

    final details = signChanges.entries
        .map((entry) => '${entry.key}: ${entry.value}')
        .join(', ');

    return [
      ...reads,
      await _report(
        '${step.label} monotonicity',
        step,
        () async =>
            throw StateError('Probe series has sign changes ($details).'),
      ),
    ];
  }

  Future<List<Map<String, Object?>>> _runProbeCycle(
    FlutterDriver driver,
    AutomationStep step,
    int cycle,
    List<AutomationProbe> probes,
  ) async {
    final reads = <Map<String, Object?>>[];

    for (final probe in probes) {
      reads.add(await _runProbe(driver, step, probe, cycle));

      if (reads.last['ok'] == false) {
        break;
      }
    }

    return reads;
  }

  void _recordProbePositions({
    required List<AutomationProbe> probes,
    required List<Map<String, Object?>> reads,
    required Map<String, List<double>> positionsByProbeName,
  }) {
    for (int index = 0; index < reads.length; index += 1) {
      final read = reads[index];

      if (read['ok'] != true) {
        continue;
      }

      final value = read['value'];

      if (value is! Map) {
        continue;
      }

      final dy = value['dy'];

      if (dy is! num) {
        continue;
      }

      positionsByProbeName
          .putIfAbsent(probes[index].name, () => <double>[])
          .add(dy.toDouble());
    }
  }

  Map<String, int> _resolveSignChangesByProbeName(
    Map<String, List<double>> positionsByProbeName,
  ) {
    final signChanges = <String, int>{};

    for (final entry in positionsByProbeName.entries) {
      final changes = resolveProbeSeriesSignChanges(entry.value);

      if (changes > 0) {
        signChanges[entry.key] = changes;
      }
    }

    return signChanges;
  }

  Future<Map<String, Object?>> _runProbe(
    FlutterDriver driver,
    AutomationStep step,
    AutomationProbe probe,
    int cycle,
  ) {
    return _report(
      '${step.label} ${probe.name} $cycle',
      step,
      () => _probeCenter(driver, probe.finder, step.timeout),
    );
  }

  Future<Map<String, Object?>> _report(
    String label,
    AutomationStep step,
    Future<Object?> Function() send,
  ) async {
    final watch = Stopwatch()..start();

    try {
      final value = await send();

      watch.stop();
      stderr.writeln('ok   ${watch.elapsedMilliseconds}ms  $label');

      return {
        'label': label,
        ..._describeStep(step),
        'ms': watch.elapsedMilliseconds,
        'ok': true,
        'value': ?value,
      };
    } on Object catch (error) {
      watch.stop();
      stderr.writeln('fail ${watch.elapsedMilliseconds}ms  $label');

      return {
        'label': label,
        ..._describeStep(step),
        'ms': watch.elapsedMilliseconds,
        'ok': false,
        'error': '$error',
      };
    }
  }

  Map<String, Object?> _describeStep(AutomationStep step) {
    return {
      'action': step.action,
      'target': ?step.target,
      'block': ?step.block,
    };
  }

  void _addPlayJson(List<Map<String, Object?>> results, AutomationStep step) {
    for (final result in results) {
      result['step'] = step.toPlayJson();
    }
  }

  Future<Object?> _sendStep(FlutterDriver driver, AutomationStep step) async {
    if (step.action == FlowActionNames.probeCenter) {
      return _probeCenter(driver, _resolveFinder(step), step.timeout);
    }

    await _sendAction(driver, step);

    return null;
  }

  Future<Object?> _probeCenter(
    FlutterDriver driver,
    SerializableFinder finder,
    Duration timeout,
  ) async {
    final center = await driver.getCenter(finder, timeout: timeout);

    return {'dx': center.dx, 'dy': center.dy};
  }

  Future<void> _sendAction(FlutterDriver driver, AutomationStep step) {
    return switch (step.action) {
      'tap' => driver.tap(_resolveFinder(step), timeout: step.timeout),
      'waitFor' => driver.waitFor(_resolveFinder(step), timeout: step.timeout),
      'waitForAbsent' => driver.waitForAbsent(
        _resolveFinder(step),
        timeout: step.timeout,
      ),
      'waitForTappable' => driver.waitForTappable(
        _resolveFinder(step),
        timeout: step.timeout,
      ),
      'scrollIntoView' => driver.scrollIntoView(
        _resolveFinder(step),
        timeout: step.timeout,
      ),
      'scroll' => driver.scroll(
        _resolveFinder(step),
        step.dx,
        step.dy,
        step.duration,
        frequency: step.frequency,
        timeout: step.timeout,
      ),
      'enterText' => _enterText(driver, step),
      FlowActionNames.driverCommand => driver.sendCommand(
        AutomationDriverCommand(
          name: _resolveCommand(step),
          arguments: step.arguments,
          timeout: step.timeout,
        ),
      ),
      FlowActionNames.traceStart => _startTracing(driver, step),
      FlowActionNames.traceStop => _stopTracing(driver, step),
      _ => throw AutomationRunnerException('Unknown action "${step.action}".'),
    };
  }

  /// Opens the window over which the run reads the frames.
  ///
  /// The step's own `durationMs` is how long the run leaves the screen still
  /// first. A `waitFor` resolves the moment its widget is in the tree. The
  /// screen that it named is then still opening: its list still moves to its
  /// first position, and its overlay still fades. A window opened right then
  /// reads that opening as the step it wraps.
  ///
  /// The VM keeps each event recorded since the app started, and `startTracing`
  /// alone adds to that buffer. The run therefore clears the window next. A
  /// summary read over the buffer as it stands names the widest frame of the
  /// whole history of the app, its own opening. It does not name the widest
  /// frame of the step that the window wraps.
  Future<void> _startTracing(FlutterDriver driver, AutomationStep step) async {
    await Future<void>.delayed(step.duration);
    await driver.clearTimeline(timeout: step.timeout);
    await driver.startTracing(timeout: step.timeout);
  }

  /// Keeps the timeline open for the step's own window. It then downloads the
  /// timeline and puts what it says about the frames of that window into the
  /// report.
  ///
  /// The window is a wait, not a `waitFor`, because the step measures how the
  /// app spent a slice of the clock, not whether something appeared.
  Future<void> _stopTracing(FlutterDriver driver, AutomationStep step) async {
    await Future<void>.delayed(step.duration);

    final timeline = await driver.stopTracingAndDownloadTimeline(
      timeout: step.timeout,
    );

    _frames = AutomationFrameSummary(
      timeline,
      goalMillis: config.frameBudgetMs,
    ).toReport();

    _maybeWriteTimeline(timeline);
  }

  /// Writes the raw [timeline] to the path `--timeline-out` names, when it
  /// names one.
  void _maybeWriteTimeline(Timeline timeline) {
    final timelineOutPath = _timelineOutPath;

    if (timelineOutPath == null) {
      return;
    }

    File(timelineOutPath).writeAsStringSync(jsonEncode(timeline.json));
  }

  /// The driver enters text only through its own text input, which the system
  /// keyboard gives way to. The input stands in for the text entry alone, and
  /// the keyboard stays up around it.
  Future<void> _enterText(FlutterDriver driver, AutomationStep step) async {
    final text = _resolveText(step);

    if (!_showsSystemKeyboard) {
      return driver.enterText(text, timeout: step.timeout);
    }

    await driver.setTextEntryEmulation(enabled: true, timeout: step.timeout);

    try {
      await driver.enterText(text, timeout: step.timeout);
    } on Object {
      await _tryTurnTextEntryEmulationOff(driver, step);

      rethrow;
    }

    await driver.setTextEntryEmulation(enabled: false, timeout: step.timeout);
  }

  /// Turns emulation off after a text entry that failed. It writes its own
  /// failure to stderr, so the failure of the text entry is the one that the
  /// step reports.
  Future<void> _tryTurnTextEntryEmulationOff(
    FlutterDriver driver,
    AutomationStep step,
  ) async {
    try {
      await driver.setTextEntryEmulation(enabled: false, timeout: step.timeout);
    } on Object catch (error) {
      stderr.writeln('fail emulation off after ${step.label}: $error');
    }
  }

  SerializableFinder _resolveFinder(AutomationStep step) {
    final finder = step.finder;

    if (finder == null) {
      throw AutomationRunnerException('"${step.action}" needs a finder.');
    }

    return finder;
  }

  String _resolveText(AutomationStep step) {
    final text = step.text;

    if (text == null) {
      throw AutomationRunnerException('"${step.action}" needs a text.');
    }

    return text;
  }

  String _resolveCommand(AutomationStep step) {
    final command = step.command;

    if (command == null) {
      throw AutomationRunnerException('"${step.action}" needs a command.');
    }

    return command;
  }
}

/// One Dart VM Service socket and the answers that arrive over it, each answer
/// with the id of the request it belongs to.
final class _VmServiceSession {
  final WebSocket socket;
  final Stream<Map<String, Object?>> answers;

  _VmServiceSession(this.socket)
    : answers = socket
          .cast<String>()
          .map(jsonDecode)
          .where((message) => message is Map<String, Object?>)
          .cast<Map<String, Object?>>()
          .asBroadcastStream();

  /// Sends one request and returns the result of the answer with its id.
  Future<Map<String, Object?>?> tryCall({
    required String id,
    required String method,
    Map<String, Object?> params = const {},
  }) async {
    socket.add(
      jsonEncode({
        'jsonrpc': '2.0',
        'id': id,
        'method': method,
        'params': params,
      }),
    );

    final answer = await answers.firstWhere((message) => message['id'] == id);

    final result = answer['result'];

    return result is Map<String, Object?> ? result : null;
  }
}
