# flutter_automation_panel

The builder of the QA panel for an app that runs on `flutter_automation_mock`.
A tester picks a flow and its outcome, changes the answer of one request and
starts a walk. A start shows the restart screen `Close and open the app`, and
the tester closes and opens the app. The player of the panel then does each
step of the flow inside the app: one action per tap of Next step in a manual
walk, every step in a row in an autorun. The package depends on the mock and on
`flutter_automation`, never on `flutter_driver` or the runner. Its interface is
in English and has a theme of its own, `AutomationPanelTheme`.

## Build a panel

```dart
final bootstrap = await AutomationModeBootstrap.restore(
  directory: '${supportDirectory.path}/automation',
  isSwitchable: kReleaseMode,
);
final catalogue = await AutomationCatalogueAsset.load(
  rootBundle,
  'assets/qa_catalogue.json',
);

// The `fake` builder of `mock.substitute` assigns the backend
// (flutter_automation_mock README, Answer requests).
MockScenarioBackend? backend;

final mock = await AutomationMock.init(
  isEnabled: isMockEnabled && bootstrap.isOnMock,
  scenarioDirectory: temporaryDirectory.path,
  stateStore: bootstrap.store,
  sections: [catalogSection],
  onScenarioApplied: (scenario) => backend?.rebuild(),
  onScenarioUpdated: (scenario) => backend?.rebuild(),
);

final controller = AutomationPanelController(
  AutomationPanelDefinition.standard(
    mock: mock,
    catalogue: catalogue ?? const AutomationCatalogue(),
    isRestartRequired: bootstrap.isRestartRequired,
    targetIds: appTargetIds,
    appVersion: '${packageInfo.version}+${packageInfo.buildNumber}',
    sections: [
      AutomationSectionPanel.fromSection(catalogSection, api: catalogApi),
    ],
    backendErrorCodes: const ['rateLimited'],
    readEndpointResolver: () =>
        backend?.endpointResolver ?? MockApiEndpointResolver(const []),
    onShare: (context, report) => shareFile(context, report),
  ),
);

MaterialApp(
  builder: (context, child) => AutomationRestartOverlay(
    isRestartRequired: bootstrap.isRestartRequired,
    child: AutomationPanelLauncher(
      controller: controller,
      isVisible: showDebugTools,
      child: child ?? const SizedBox(),
    ),
  ),
);
```

`onScenarioUpdated` runs after the panel changes the scenario. Without it, a
latency profile set in the panel takes effect only after a rebuild of the
backend.

`AutomationModeBootstrap.restore` reads the saved mode before the dependency
injection. Build the mock with `isEnabled: isMockEnabled && bootstrap.isOnMock`
and `stateStore: bootstrap.store`. `isSwitchable: false` keeps the app on the
mock.

`AutomationCatalogueAsset.load` returns `null` when the asset is missing or
does not hold a catalogue. The project then passes
`catalogue ?? const AutomationCatalogue()` and keeps the panel. It throws an
`AutomationCatalogueVersionException` for a catalogue without `version: 2`.
The project regenerates the catalogue then.
`AutomationPanelDefinition.standard` builds the pages Flows,
Autorun, Sections and Log. `wrapPage` wraps each page, so the project marks it
for automation. A project with other pages uses the plain
`AutomationPanelDefinition` constructor and its own `pages`.

`AutomationSectionPanel.fromSection` takes the texts from the declarations: the
title and the description of the `MockSection`, the `MockProfile` titles and
descriptions, and the `title` of each `MockApiEndpoint`. A card of a section
that has an api and no `MockSection` uses `AutomationSectionPanel(title: ...,
api: ...)`.

## Backend error codes

The response sheet of a request offers a `Backend error code` list.
`AutomationPanelDefinition.backendErrorCodes` holds the codes that every
request can answer with. `MockApiEndpoint.backendErrorCodes` holds the codes
that only that endpoint answers with. The sheet offers the codes of the
definition first, then the codes of the endpoint. The codes of the endpoint
reach the sheet only with `readEndpointResolver` of the definition, for
example `() => backend.endpointResolver`. Without it the sheet offers only the
codes of the definition.

`backendErrorStatusCodes` of the definition and of an endpoint maps a code to
the status codes it comes with, for example `{'token-expired': {401}}`. The
project declares these pairs from its backend contract; the panel knows no
code. The sheet applies them in three ways:

- A tap on such a code sets its first status, and the status chips then offer
  its statuses alone.
- A chosen status leaves out the codes it does not come with. A custom status
  outside the statuses of the chosen code clears the code.
- A code without an entry comes with any status, and the answer takes `500`
  when the tester chooses no status.

An entry of the endpoint replaces the entry of the same code in the
definition. A saved override outside these pairs opens as it was saved.

## Overrides of a request

The controller keeps one failure and one latency profile for each request
path. `failureOf`, `latencyOf`, `backendErrorCodesOf` and `backendErrorStatusCodesOf`
read them for a path.
`setFailure`, `setLatency` and `setResponse` write them, and `clearOverride`
removes both. A `null` failure or a `null` latency clears the override, also
when the override stands on the endpoint path of the request. A failure or a
latency of a single path applies at once. Matching a request path to an
endpoint with a path id needs `readEndpointResolver` of the definition.

## Language

The package ships English only. `AutomationPanelStrings` is a class with a
`const` constructor, one getter per text and one method per counted phrase
(`changeCount`, `requestCount`, `stepCount`, `variantCount`, `overrideCount`,
`profileSheetTitle`, `latencyLabel`). The failure reasons of the player are
methods too: `stepHasNoAction`, `stepHasUnknownAction`, `stepHasNoTarget`,
`stepDidNotAppear`, `stepDidNotGo`, `stepDidNotBecomeTappable`,
`stepCannotBeTapped`, `timeoutMilliseconds` and `timeoutSeconds`. The
reasons `noFocusedTextField` and `walkStopped` are getters. Its `languageCode`
is `'en'`. A project that needs another
language extends the class, overrides what it translates and passes the
subclass as `strings:` of the definition:

```dart
class UkrainianStrings extends AutomationPanelStrings {
  const UkrainianStrings();

  @override
  String get languageCode => 'uk';

  @override
  String get flowsTab => 'Потоки';

  @override
  String changeCount(int count) => '$count зміни';
}
```

The panel reads the texts of sections, profiles, requests and the catalogue in
`languageCode` and falls back to `en`, then to the first text.
`AutomationPanelStrings.of(context)` gives the strings of the nearest panel and
the English ones outside a panel. `AutomationRestartOverlay`,
`AutomationMockModeTile` and `showAutomationMockModeSheet` take an optional
`strings` parameter. They use the strings of the nearest panel when it is
missing, so a project that stands them outside the panel passes it.

In a debug build the controller asserts that every `restartKeys` entry of a
section is a key of the settings JSON, in the defaults or in a profile.

The project creates the controller before `runApp`: it handles the system back
button for the panel and, while a walk runs, swallows it from the first frame.

## Walk and autorun

`controller.startWalk(flow, variant, mode: ...)` saves the scenario of the
variant and the walk, and sets `isRestartRequired` to true, whatever the
scenario held before. It starts nothing:
the walk begins when the tester opens the app again. A branch whose
`isChosenBeforeStart` is true is picked on the flow map, before the restart.
The other branches are picked on the plaque, at the fork.

`AutomationFlowPlayer` does a catalogue step with the public API of Flutter: a
pointer event for a tap or a drag, `EditableTextState` for text,
`Scrollable.ensureVisible` for a scroll into view, and a poll of the element
tree for a wait. It reads the `finder` JSON of the step itself. The steps
`driverCommand`, the probes and the traces are skipped. A target that does not
appear stops the walk with a reason on the plaque. A `dateText` or a declared
date finder reads the date formats and the date key templates of the catalogue,
which the runner builds out of the `flutter_automation:` section of
`pubspec.yaml`. Pass `AutomationPlayerSettings.readLocale` to name the locale
of the formats.

While a walk runs, `AutomationPanelLauncher` puts an `AutomationInputGate` above
the app. The gate covers the dialogs and the sheets, blocks the finger and
lets the events of the player through. The plaque and the QA button stand above
the gate inside an `AutomationInputPassThrough`, so the finger reaches them and
a tap of the player goes through them. The launcher sets
`controller.isLauncherVisible`: the gate and the back button block only while
the launcher shows. Collapsed, the plaque is one line: a cross that ends the
walk and leaves the app on its screen, the flow and the step, and a round
button that does the next step. Open, it names the next action or lists the
branches of a fork above the pinned Exit and Next step buttons. The variant of
the walk is the selected branch, so Next step goes on at once. After a failed
step the main button reads Try again; when no action is left it reads Finish.
The body scrolls, and the tester drags the plaque down by its head.

The gate blocks pointers only. The soft keyboard of the tester still types into
the app during a walk.

An autorun (`AutomationAutorunPage`, the button Restart and run) shows the
`AutomationTouchIndicator` circle and nothing else while it plays its steps. A
failure brings the plaque back, and Try again runs the autorun again.

An autorun and the Finish of a manual walk end with the run sheet: the requests
scroll above the pinned Share logs, Run again and Exit buttons; Exit is the
main button. The controller
saves the report of the run to `runs/<time>/report.json` of the state store.
`onShare` of the definition receives the context of the layer and that file and
shares it; without it the sheet has no Share logs.

The targets of the app reach the player only in a build with
`ENABLE_AUTOMATION_MARKING=true`.

`wrapButton` wraps the QA button, so the project marks it for automation.
`startPosition` sets where the button stands before the tester drags it; the
default is the bottom right. A driver tap lands on the centre of its target, so
a project moves the button off the controls its flows tap.

`AutomationRestartOverlay` shows the screen `Close and open the app` over the
app while `isRestartRequired` is true. It needs no panel controller, so it
works in the server mode too.

The project owns the debug menu and the gesture that opens it.
`bootstrap.createModeController()` gives the `AutomationModeController` that
switches between server and mock, writes the choice to `state.json` and sets
`isRestartRequired`. `AutomationMockModeTile` is a ready tile for it. It is an
`AutomationPanelSwitchTile`, so it fits an `AutomationPanelSheet`. A build that
cannot switch (`isSwitchable: false`, such as a debug build) always runs on the
mock, and `createModeController()` returns `null` there. The project calls it
only when the mock is on, and shows the tile only when the controller is not
`null`.

## Imported flows

A tester imports a flow or a preset file in the panel. The header of the root
page holds the import icon, left of the cross, on every tab. A tap opens a menu
with `Paste text` and `Choose file`. The icon shows only when the mock has a
state store. A nested page, such as the map of a flow, shows no icon.

- `Paste text` reads the clipboard and imports its text.
- `Choose file` imports the text that `onPickFile` returns. The item shows only
  when the definition has `onPickFile`. The callback gets the context of the
  root page and returns the text of the chosen file, or `null` when the tester
  chooses none. `AutomationPanelDefinition.standard` takes it as a parameter.
- A file whose variants all have steps is a flow. It lands in `imported/`.
  A file with one variant and no steps is a preset of the scenario of that
  variant. It lands in `imported_presets/<name>.json`, with the `scenario` and
  the `app`. Any other file is rejected. A file of `imported/` that holds one
  variant and no steps reads as a preset.
- An import never asks for a restart. The panel reads the stored files again and
  a snack, inside the panel, tells the result. A green snack says `Flow
  "<title>" added to Imported` or `Preset "<name>" added to Presets`, with the
  action `Open`. `Open` leads to the map of the flow or to the Presets sheet. A
  red snack says `Not added.` and the reason.
- The app restarts only when the tester starts a flow, or applies a preset that
  changes a restart key. A flow imported in this session starts without a
  restart before it.

The tabs Flows and Autorun show two chips under the search, `All` and
`Imported (N)`. `N` counts the imported flows the tester can start. `All` adds
the section `Imported` at the bottom of the list. `Imported` shows that section
alone. An empty `Imported` says `No imported flows` and names the header icon.

- On Flows, an imported flow the tester cannot start is a grey card with the
  reason, `Recorded on <version> (<build>)` and a delete button. A build flow has
  the name of the file, the build lacks a target or a mock key of the flow, or
  the file does not read. The card has no start. Autorun leaves such a flow out.
- The map of an imported flow has the subtitle `Imported · Recorded on ...` and
  the button `Delete imported flow` under the start button.
- The Presets sheet lists an imported preset with `Imported · Recorded on ...`
  and a delete button. The tester applies it as any preset.
- A delete takes the flow or the preset out of the lists at once and asks for no
  restart. A delete of the flow of the running walk ends the walk.

`AutomationPanelController` holds the imported files. It reads them when it
starts and at `loadImported()`. `importedFlows` and `importedPresets` list them,
`buildFlows` lists the flows of the catalogue outside the group `Imported`,
`availableImportedFlows` lists the imported flows the tester can start, and
`flows` joins both. `deleteImportedFlow(name)` and `deleteImportedPreset(name)`
delete a file. A project that saves an imported file by itself calls
`loadImported()` after it.

`AutomationPanelDefinition` and `.standard` take two parameters: `targetIds` for
the check and `appVersion`.

- `targetIds` is the set of the ids of every automation target of the build.
  With `null`, the import checks no target.
- `appVersion` is the version and the build number of the build, as
  `<version>+<build>`. The app reads both at runtime, for example from a
  `packageInfo` value, and never writes a literal. The map of an imported flow
  shows an orange line when the file names another version, or another build
  when both sides have one.

`AutomationFlowImport` does the work:

- `importText(text, {required store, required catalogue, required sections,
  required Set<String>? targetIds})` checks the text and saves the file in
  the state store. A file holds exactly one flow. A file of the same name
  replaces the old one, also a flow file by a preset and a preset by a flow
  file. It returns an `AutomationFlowImportResult` with the
  `kind` of the file, `AutomationFlowImportKind.flow` or `.preset`. A rejected
  text saves no file and names an `AutomationFlowImportFailure`: `notJson`,
  `otherVersion`, `flowCount` (no flow or more than one), `invalidName`,
  `nameTaken` (a build flow has the name), `presetNameTaken` (a preset of the
  tester has the name), `mixedVariants`, `missingInBuild` or `brokenScenario`.
  The `subject` of `missingInBuild` reads `targets: <ids>; mock keys: <keys>`,
  with a key as `key` or `section.key`. A group with nothing missing is left out.
  `AutomationPanelStrings.importMissingInBuild` shows it as "This build lacks
  <subject>.".
- `merge(catalogue, {required store, required sections, required targetIds})`
  adds the `dateFormats` and the `dateValueKeys` of the imported files to the
  catalogue. The player reads both from the catalogue of the definition, so pass
  the result as its `catalogue`. The catalogue wins over an imported date format
  of the same key. The result also holds the imported flows in the group
  `Imported`; a flow of the build wins over an imported flow of the same name,
  and a stored flow that fails the check below is left out, such as a flow
  whose target a new build removed. A `null` store returns the catalogue. Call
  it after `AutomationCatalogueAsset.load`:
  `AutomationFlowImport.merge(catalogue ?? const AutomationCatalogue(),
  store: mock.stateStore, sections: mock.sections, targetIds: targetIds)`.
  The pages read the flows of the group `Imported` from the controller, not
  from the catalogue.
- `listStored(catalogue, {required store, required sections, required
  Set<String>? targetIds})` gives an `AutomationStoredImports` with `flows` and
  `presets`. An `AutomationStoredFlow` has `name`, `flow`, `app` (an
  `AutomationCatalogueApp`, `null` for a file without `app`) and
  `unavailableReason`. The reason is `null` when the tester can start the flow.
  Otherwise it is an `AutomationFlowUnavailableReason` with a `kind`
  (`nameTaken`, `missingInBuild` or `unreadable`) and the missing `targets` and
  `keys`. An `AutomationStoredPreset` has `name`, `scenario`, `app` and
  `isFlowFile`. A `null` store returns no file.

The check reads the steps and the scenarios of all variants of the flow:

- A `valueKey` of the form `<scope>.<type>.<name>` is a target id, also
  inside `descendant` and `ancestor`. It passes when it equals an id of
  `targetIds` or continues one after a dot, as a data tail does. A `valueKey`
  with fewer than three dot-separated parts is not checked.
- The finders `localeKey`, `text`, `calendarDay` and `dateText` are not checked.
  A `calendarDay` or `dateText` target is composed only during the walk.
- A top-level key of a scenario is the name of a section or a transport key
  of `MockScenario`. A key that is neither is missing. A key inside a section is
  missing when the section drops it on read (`MockSection.droppedKeys`).

The texts of the import come from `AutomationPanelStrings`. The package ships
English only.

A flow without steps applies its mock scenario and leaves the screen free. The
tester presses Finish to write the report.

The runner writes the file with `--qa-export`. See `flutter_automation_runner`.

## Catalogue

`fvm dart run tool/run_flows.dart --qa-catalogue assets/qa_catalogue.json
--recordings <dir>` builds the catalogue out of the flows that set
`isInQaCatalogue: true` and the recordings of their runs. See
`flutter_automation_runner`.
