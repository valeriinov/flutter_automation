# Changelog

## 0.22.0

- Version bump to match the atlas 0.22.0.

## 0.21.3

- Version bump to match the atlas 0.21.3.

## 0.21.2

- Version bump to match the atlas 0.21.2.

## 0.21.1

- Fix: a recording keeps the requests that the app sends between its restart and
  the first step. They open the first step. A flow that a push or a link opens
  lost the requests of its first screen. The report of the run holds these
  records in `launchJournal`.

## 0.21.0

- `WaitFor` and `WaitForAbsent` take `shows: FlowShownText.text(value)` or
  `FlowShownText.localeKey(key)`: the step waits for that text inside the
  element of its finder. The JSON finder is `descendant` with `matchRoot`, so
  every executor runs it as before. A step without `shows:` writes the same
  JSON as 0.20.0.

## 0.20.0

- Version bump to match the atlas 0.20.0.

## 0.19.1

- Version bump to match the panel 0.19.1.

## 0.19.0

- Version bump with `flutter_automation_panel` 0.19.0.

## 0.18.0

- `--qa-export <file>` writes the `app` field from the `version:` of the
  project `pubspec.yaml`, through `AutomationCatalogueApp.fromPubspecVersion`.
- `AutomationCatalogueBuilder.buildExport` takes `app`.

## 0.17.0

- `--qa-export <file>` with a flow name and `--recordings <dir>` writes one flow
  as a file for the import in the QA panel.
- `AutomationCatalogueBuilder.buildExport(name)` builds the catalogue of one
  flow with no requests in its steps.

## 0.16.8

- Version bump with `flutter_automation_atlas` 0.16.8.

## 0.16.7

- Version bump with `flutter_automation_atlas` 0.16.7.

## 0.16.6

- Version bump with `flutter_automation_atlas` 0.16.6.

## 0.16.5

- Version bump with `flutter_automation_atlas` 0.16.5.

## 0.16.4

- Version bump with `flutter_automation_atlas` 0.16.4.

## 0.16.3

- Version bump with `flutter_automation_atlas` 0.16.3.

## 0.16.2

- Version bump with `flutter_automation_atlas` 0.16.2.

## 0.16.1

- Version bump with `flutter_automation_atlas` 0.16.1.

## 0.16.0

- Version bump with `flutter_automation_atlas` 0.16.0.

## 0.15.1

- Version bump with `flutter_automation_atlas` 0.15.1.

## 0.15.0

- Version bump with `flutter_automation_atlas` 0.15.0.

## 0.14.0

- A capture reads the texts of a frame before it takes the screenshot of the
  frame.

## 0.13.3

- Version bump with `flutter_automation_atlas` 0.13.3.

## 0.13.2

- A capture writes each screenshot 720 pixels wide, up from 360, and
  accepts a file up to 512 KB, up from 100 KB.

## 0.13.1

- The text finders read through `AutomationTextReader` of `flutter_automation`.
  They find the `RichText` of a `WidgetSpan` child by its own text.
- New `AutomationFlow.holdsProbeSeries`: whether a variant has a `probeSeries`
  step.

## 0.13.0

- A text or locale key finder reads a `RichText` that no `Text` builds, as the
  driver finder does. A `Text` matches once.
- New `AutomationFlowCatalogue`: every flow and block of a project, read once
  from the `--catalogue` command of its runner. It replaces the catalogue
  reader of `flutter_automation_atlas`. `flows` and `blocks` are read-only
  copies of the maps that the constructor received. `resolveFlows` throws an
  `AutomationRunnerException` for a flow without a `variants` map.
  `defaultLocale` and `finders` give the default locale and the finder
  registry of the project. `isDefaultVariant(flow, variant)` tells whether a
  run that names no variant walks that variant.
- A capture run does not check the end frame after a failed step. The report
  keeps the end screenshot, the end journal and `manifest` of that run.
- An end frame defect keeps `endJournal`, `endTexts`, `endWidgets` and
  `manifest` in the report. Only the end screenshot is left out.
- The `end` step of an end frame defect has no `screenshot` key, so the atlas
  does not read it as a stage.
- The error of a frame that the driver cannot read names
  `flutter_automation_driver` 0.12.0 or later, and calls the end frame by
  that name.

## 0.12.0

- A capture run fails on a frame that is not ready before a screenshot: a frame
  that still animates after 3 s, an image that still loads or an empty text.
  The report holds `frameDefect` with the `step` and the `kind`, the run exits
  with code 1, and it writes no screenshot of that frame, no end screenshot and
  no recording. The run asks the new `frame.read` command of the driver, so the
  app needs `flutter_automation_driver` 0.12.0.
- `frameDefect.items` holds up to 5 elements of the defect, each with its `rect`
  and `target`. The step `error` names the first one.
- The runner depends on `meta` for `@visibleForTesting`. A test fails when a
  library file imports `package:flutter/`.
- `FlowStep.showsLoading` declares the frame after a step as a loading state.
  A capture takes no frame defect from that frame. The next step of any kind
  ends the declaration, so it belongs on the last step before the next user
  action.
- An end frame defect adds a last step labelled `end` to the report. It does
  not change the other root fields of the report.
- A frame that reads ready after a defect is checked for animation once more
  before the screenshot.

## 0.11.0

- Version bump with `flutter_automation_atlas` 0.11.0.

## 0.10.0

- The QA catalogue has `version: 2`: each distinct answer of the mock stands
  once in `responses`, and each repeated string of 1024 characters or more
  stands once in `blobs`. Migration: regenerate the catalogue with
  `--qa-catalogue`.
- New `AutomationFlowArea` and `AutomationFlowGroup.area`. The catalogue
  carries `areas`.
- New `AutomationRunnerConfig.groupOrder` and `withGroupOrder`: the groups of
  the catalogue in display order. `AutomationCatalogueBuilder` takes
  `groupOrder`.
- A recording holds no screenshot names: `AutomationRecordedStep.screenshot`
  and `AutomationRecording.endScreenshot` are removed, and `--capture` with
  `--record` writes the same recording as a plain run.

## 0.9.4

- Version bump with `flutter_automation_mock` 0.9.4.

## 0.9.3

- Version bump with `flutter_automation_mock` 0.9.3.

## 0.9.2

- Documentation: the option table lists `--record`, `--recordings`,
  `--qa-catalogue`, `--check`, `--shoot` and `--until`; "Write a flow" names
  `FlowVariant.stateOf` and `AutomationFlowDefinition.subtitle`.

## 0.9.1

- Version bump with `flutter_automation_panel` 0.9.1.

## 0.9.0

- Breaking: `AutomationLocalizedText` lives in `flutter_automation_mock`, and
  `automation_flow_definition.dart` exports it, so flow files keep their
  imports. The strict `read(locale)` and the static `tryRead` move to the
  extension `AutomationLocalizedTextJson`; the type itself holds `texts`,
  `locales`, `resolve(languageCode)` and `toJson()`.
- `--check` after `--qa-catalogue <file>` writes nothing and tests that the file
  and the recordings are up to date. It prints one line of JSON with `ok` and
  the `problems`, and exits with code 1 when there is a problem. A problem is a
  catalogue file that differs from the flows and recordings, a variant without a
  recording, a recording of a failed run, step labels that differ from the
  flow, or a recording that no flow or variant holds.
- New `AutomationCatalogueBuilder.isInQaCatalogueKey`: the key of the flow JSON
  that puts a flow in the catalogue.

## 0.8.7

- Version bump with `flutter_automation_panel` 0.8.7.

## 0.8.6

- Version bump with `flutter_automation_mock` and `flutter_automation_panel` 0.8.6.

## 0.8.5

- Version bump with `flutter_automation_mock` and `flutter_automation_panel` 0.8.5.

## 0.8.4

- Version bump with `flutter_automation_panel` 0.8.4.

## 0.8.3

- Version bump with `flutter_automation_panel` 0.8.3.

## 0.8.2

- Version bump with `flutter_automation_panel` 0.8.2.

## 0.8.1

- Version bump with `flutter_automation_panel` 0.8.1.

## 0.8.0

- A recorded step keeps its `step` JSON. `AutomationRecordedStep.step` holds it.
- `AutomationCatalogueBuilder` fills the action, the finder, the text, the
  title, the timeout and the drag of a catalogue step. The fork stands at the
  earlier of the first parting step and the first differing request. A branch
  carries the title of its variant and `isChosenBeforeStart`.
- `AutomationCatalogueBuilder`, `AutomationRunner` and `runFlows` take
  `sections`.
- `AutomationCatalogueBuilder` takes `dateFormats` and `dateValueKeys`, and
  `--qa-catalogue` passes the ones of the `flutter_automation:` section. The
  catalogue carries them for the panel player.
- `AutomationDatePattern` comes from `flutter_automation`; the runner library
  still exports it. `AutomationFinderKind.resolveDate` is removed. Use
  `AutomationDatePattern.resolveDay`.
- The report holds `step` only in the run that `--record` writes.
- `AutomationStep.toPlayJson` writes `durationMs` and `frequency` for every
  scroll. A scroll without a drag is a finger hold.

## 0.7.0

- Depends on `flutter_automation` 0.7.0.
- New option `--record <dir>`: writes `<dir>/<flow>/<variant>.json` with the
  steps, the timings and the requests of each step. It needs a full run and
  writes the recording of a run that passed only.
- New options `--qa-catalogue <file>` and `--recordings <dir>`: write the
  catalogue of the QA panel. They need no device.
- New `AutomationFlowGroup`, `AutomationFlowDefinition.group` and
  `AutomationFlowDefinition.isInQaCatalogue`: the QA catalogue lists the flows
  that set it.
- `AutomationCatalogueBuilder` takes no `blocks` parameter.
- New library `automation_recording.dart`.

## 0.6.1

- Depends on `flutter_automation` 0.6.1.

## 0.6.0

- Depends on `flutter_automation` 0.6.0. A flow names one of the elements that a
  screen shows more than once with `ByTarget(<target>.withKey(key))`.

## 0.5.1

- `--locale <code>` launches the app in that language. The runner sends
  `locale.save` before the restart, restarts the app also under
  `--no-scenario`, and sends `locale.apply` after the restart. The app starts
  in the language when it reads `AutomationInstaller.launchLanguageCode` at
  startup.
- A run with `--locale` needs an app under `flutter run`, as a scenario does.
- The dry-run report names `relaunches`: whether the run restarts the app.
- Depends on `flutter_automation_driver` 0.5.1, which answers `locale.save`.

## 0.5.0

- Breaking: `runFlows(args, flows)` takes no list of blocks. The runner collects
  the blocks from the `Use` items of the variants. Two different blocks with
  one name stop the run.
- Breaking: `FlowVariant.use` is `items`, and the flow JSON key `use` is
  `items`. `AutomationEntry`, `AutomationBlockEntry`, `AutomationStepEntry` and
  `AutomationFlow.entries` are `AutomationItem`, `AutomationBlockItem`,
  `AutomationStepItem` and `items`.
- Breaking: the scenario has one name. `AutomationFlow.mockConfig` is
  `scenarioJson`. The key `mock` of the flow JSON and the report is `scenario`.
  The option `--no-mock` is `--no-scenario`. The report names `appliesScenario`.
- A variant writes its scenario as one list of overrides: the ones of the flow,
  then its own. The runner no longer merges two JSON objects. A flow or a
  variant that names a scenario applies it, also when the result is empty.
- A capture reads `journal.read`, then `screen.read` with the `texts` and
  `widgets` flags. The `--locale` error names the `localeApplier` parameter.
- Breaking: the pubspec key `frameGoalMs` is `frameBudgetMs`.
- `--catalogue` lists the blocks in the order of first use.

## 0.4.0

- Breaking: flows are Dart. The library `automation_flow_definition.dart`
  declares flows, variants, blocks and typed steps with `AutomationTarget`
  finders; it imports no Flutter code.
- Breaking: the project calls `runFlows(args, flows, blocks)` from its own
  entry file. The `run` executable and the `flows` key of the
  `flutter_automation:` section are removed.
- New options: `--catalogue` prints every flow and block as JSON, `--no-mock`
  walks a variant without `mock.apply`.
