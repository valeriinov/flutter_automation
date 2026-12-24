# Changelog

## 0.22.0

- Feature: the menu of the page has the button "Download for AI". The JSON file
  holds the scenarios step by step, the screen descriptions, the translations
  and the project tables. It holds no requests. An edition without the
  `journalRecords` part has no button.

## 0.21.3

- Fix: the mock replay of `stale` accepts a snapshot where a request stands
  between two replies and the first reply starts the second one. The replay
  fired both replies at once and named the stage `stage mock`.

## 0.21.2

- Fix: the arrows of the step viewer keep their place beside the phone frame on
  each step. The size of the shot and the length of the caption moved them.
- Fix: Safari on iOS paints the area under the footer with the color of the
  footer.

## 0.21.1

- Version bump to match the runner 0.21.1.

## 0.21.0

- The source hash skips `.automationKey(...)` and `.automationKeyedTarget(...)`
  calls, as it skips `.automationTarget(...)`.

## 0.20.0

- Feature: an edition lists single tables with `tables:` in the `editions:` map of `flutter_automation: atlas:`. The page shows a listed table although the edition lacks the `tables` part.
- Feature: `AtlasTableColumn.part` binds a column to a page part. A column of a part the edition lacks leaves the header of the table and the page data. An edition without the `tables` part keeps in each row only the keys of the shown columns of a listed table.
- Feature: a table cell, a column title and a table title can hold a `{en, uk}` map. The cell follows the language switch, the search reads both languages, and the CSV and Excel export holds the text of the current language.

## 0.19.1

- Version bump to match the panel 0.19.1.

## 0.19.0

- Version bump with `flutter_automation_panel` 0.19.0.

## 0.18.0

- Version bump with `flutter_automation_panel` 0.18.0.

## 0.17.0

- Version bump with `flutter_automation_panel` 0.17.0.

## 0.16.8

- The browser tab of the page shows an icon: the green square with the first
  letter of the project, like the logo of the page.
- `flutter_automation: atlas: icon:` names a `.png` or `.ico` file of the
  project that replaces that icon.
- An edition of `flutter_automation: atlas: editions:` is a list of parts or
  a map of `parts`, `title` and `icon`. The `title` replaces the title of the
  tab and of the page, by page language. The `icon` replaces the icon of the
  section for that edition. A map for `full` or `lite` without `parts` keeps
  the built-in parts.
- `AtlasEdition` has `title` and `iconPath`.

## 0.16.7

- The scroll arrows take the look of their row: a flat chevron on the page
  background beside the flow strip, and the grey end of the segment beside
  the area tabs.

## 0.16.6

- The area tabs and the flow strip of the page show a scroll arrow on each
  side that has hidden content. The arrow appears when the row can scroll
  to that side and disappears when it cannot. A click on an arrow scrolls the
  row by most of its visible width.
- A headless Chrome test checks the arrows at the start, the middle and the
  end of the flow strip, after a click, and after a language switch.

## 0.16.5

- The language switch in the page header changes the language of the page
  alone: the titles of the areas, groups, flows, variants and steps, and the
  descriptions. The series switch beside the device changes the screenshots
  and the screen texts of the variant alone.
- A test opens a rendered page in headless Chrome and presses both switches.
  `CHROME_EXECUTABLE` names the browser; the test is skipped on a machine
  without Chrome.

## 0.16.4

- The page shows the area tabs and the flow strip in two rows. Each row
  scrolls sideways alone, so the two cannot overlap at any width.

## 0.16.3

- `capture` and `headless` with `--require-fresh` fail with the usage.

## 0.16.2

- `stale` takes `--require-fresh`. After it prints its lines, the command
  exits with code 1 when a line names another reason than `fresh`. A variant
  with stale stages counts as not fresh. Without the flag, the lines do not
  change the exit code. `capture --stale` does not take the flag.
- The library exports `AtlasJournalStage` and `AtlasJournalRecord`, the types
  of `AtlasStoreReader.recordsOf(kind)` and `AtlasTable.stagesData(stages)`.
- The library exports `AtlasJournalCleaner`. `clean(records)` returns journal
  records without their sequence numbers and without the volatile keys of
  the journal schema. `tryDescribeLaunch(launch)` and
  `AtlasJournalCleaner.withoutMoments(launch)` clean a launch record.

## 0.16.1

- The `tag-versions` command puts on `origin` the git tag of each row of
  `versions.json` whose folder the branch `origin/main` holds.
  `versionTagTemplate` of `atlas-config.json` gives the name of the tag. The
  tag names the commit that last added the `data.json.gz` file of the
  version. The command skips a tag that `origin` holds, and it creates no tag
  in the repository. The command refuses a shallow clone: it needs the full
  history of `origin/main`.
- The library exports `AtlasVersions`, `AtlasVersion` and
  `AtlasVersionTagTemplate`.
  `AtlasVersions.keepsPosition(position)` tells whether a version with that
  position is inside the retention of the site folder.
  `readKeptVersions()`, `hasVersionTagTemplate`, `resolveVersionTag(label)`,
  `tryReadTaggedLabel(tag)` and `tryReadVersionTagTemplate()` read the
  retention fields of `atlas-config.json`.
- Breaking: a class that implements `AtlasStoreReader` implements
  `snapshots()`.
- `AtlasStoreReader.snapshots()` returns each snapshot of the store folder,
  in every locale, in the order of flow, variant and locale. The library
  exports `AtlasSnapshot`, `AtlasStage` and `AtlasEnd`.

## 0.16.0

- Breaking: `AtlasShotStorage.list()` returns each file that the storage
  holds as an `AtlasStoredShot`, with its identifier and its upload time. A
  project implements it.
- The `publish-version` command writes a version of the atlas into a site
  folder: the page without data, `<site>/<version>/index.html`, and its data,
  `<site>/<version>/data.json.gz`. It writes the row of the version into
  `<site>/versions.json` by its position and `shotUrlTemplate` into
  `<site>/atlas-config.json`. It points `<site>/index.html` at the version
  with the largest position. It stops when the branch `origin/main` holds the
  folder of the version.
- The page of a version reads its data, the link template of
  `atlas-config.json` and the rows of `versions.json` with `fetch`. It shows a
  version switch.
- The `open` command serves a site folder on `127.0.0.1` and opens the page
  of a version in the browser.
- The `prune` command reports what the repository of the store folder and
  the shot storage hold past their use; `--apply` deletes that. It deletes
  the version folders past `keptVersions` of `atlas-config.json`, the git
  tags that `versionTagTemplate` names, and the stored screenshots that no
  file of the repository names and that are more than 7 days old.
- `AtlasShotReferences` reads the `data.json.gz` file of each version folder.

## 0.15.1

- Breaking: `AtlasChecks.publishedVariants` holds the published variants
  list against the flow files only and reads no store. The new
  `AtlasChecks.storedVariants` holds the stored snapshots against the flow
  files and the list. The `check` command runs both and prints six checks.

## 0.15.0

- Breaking: a screenshot identifier is the SHA-256 of the file, 64 lowercase
  hex digits (`AtlasShotId`). The `migrate-shots` command renames the files
  of the shots folder and rewrites the `shot` fields of the snapshots. The
  `check` command fails on each other identifier.
- Breaking: `AtlasProject.shotPublisher` and `AtlasShotPublisher` are
  removed. `AtlasProject.shotStorage` returns an `AtlasShotStorage`: the link
  template of a screenshot, the upload and the removal.
- A project with `shotStorage` keeps its screenshots only in the remote
  storage. A capture puts each new screenshot into the storage before it
  writes the snapshot. The commands keep the files they read and shoot in
  the cache folder `shots/` under the build folder; `--shots-cache <folder>`
  names another folder.
- `render` and `bundle --shots urls` put the link template of the storage
  into the page, and put nothing into the storage. The other shot sources of
  a bundle read the cache folder and the storage.
- `check` runs a fifth check, `shots`. With a remote storage, it asks the
  storage for each identifier that a snapshot names.
- A file that the atlas reads from the storage or puts into it must hold the
  bytes that its identifier names. Other bytes stop the command.
- `upload-shots` puts into the storage each screenshot file that the storage
  does not hold. `delete-shots <id>...` removes screenshots from the storage,
  and refuses an identifier that a file of the store repository names.

## 0.14.0

- Breaking: `AtlasPaths.uncoveredLocaleKeys` is a path relative to the store
  folder, not to the project root. Each store keeps the list of its own
  snapshots, and a `--store` option reads the list of that store. Move the
  list into the store folder and give its path from there.

## 0.13.3

- `AtlasStoreReader.storePath`: the folder of the store, the output folder
  of the project or the one a `--store` option names.

## 0.13.2

- Version bump with `flutter_automation_runner` 0.13.2.

## 0.13.1

- `mock_replay.dart` exports `runAtlasMockReplayFiles`: the replay with the
  paths of the input and the output file, for a test.
- `AtlasDefinition.holdsProbeSeries` reads `AutomationFlow.holdsProbeSeries`.

## 0.13.0

- Breaking: `AtlasProject.tables` and `AtlasProject.writeReports` take an
  `AtlasStoreReader` instead of the store path. `AtlasStoreReader.open` opens
  the store of a project outside `runAtlas`.
- Breaking: `AtlasRunnerCatalogue` is gone. The atlas reads the flows through
  `AutomationFlowCatalogue` of `flutter_automation_runner`.
- New `AtlasProject.localeKeyUsagePattern` and the `AtlasPaths` files
  `translations`, `screenDescriptions` and `uncoveredLocaleKeys`. A missing
  `translations` file of the default locale throws an `AtlasException`.
- New built-in table of the translation keys and its coverage report. The atlas
  builds the table when `tables` returns none with the id
  `AtlasTable.localeKeysId`.
- New `AtlasRequestsTable` and `AtlasDeclaredRequest`, and
  `AtlasTable.stagesData` for a table of the records of each stage.
- New `AtlasChecks` and the `check` command of `runAtlas`: the page, the
  published variants, the snapshots and the translation key coverage.
  `AtlasChecks` takes a `sourceLabel`, and `check --source-label` gives it.
- New library `mock_replay.dart` with `runAtlasMockReplay`,
  `isAtlasMockReplayRun`, `AtlasMockApisBuilder` and the session types. The mock
  replay test of a project calls it with its journal schema and either a
  `session` or its mock `sections` and `apis`. A `session` is an
  `AtlasMockSessionFactory` that builds an `AtlasMockSession` from an
  `AtlasMockSessionContext`. The built-in form asks each endpoint once per input
  and replays the stored responses. A responder that throws fails only its own
  answer: the outcome says `failed:` and the replay goes on. The replay runs the
  pending microtasks after the factory returns. A synchronous throw of
  `AtlasMockSession.ask` counts as a failed answer. The package cleans the
  records of `AtlasMockSession.impliedAnswers` as it cleans the journal.
- New library `headless.dart` with `runAtlasHeadlessSuite`, `AtlasHeadlessApp`,
  `AtlasHeadlessDevice` and `AtlasHeadlessLaunch`: the walk of a headless test.
  The project supplies the app hooks. `AtlasHeadlessLaunch` is not `const`. It
  has `launchedAt`, which the walk sets at creation and `runMain` sets again
  right before `main`. The patched `main` calls `AtlasHeadlessLaunch.runApp`
  in place of `runApp`. The `launch` hook starts `main` with `runMain(tester,
  main, {afterMain})`, which returns the widget that `main` handed to `runApp`.
  A project imports or re-exports `AtlasHeadlessLaunch` in the file that
  `AtlasHeadlessSettings.entryImports` names, because that setting takes
  relative paths.
- New dependencies: `fake_async`, `flutter_test` and
  `flutter_automation_driver`.
- `stale` finds `package_config.json` in the nearest `.dart_tool` folder at or
  above the project root, so a workspace member needs no folder of its own.
- Breaking: `AtlasProject` is an abstract class with defaults. A project
  extends it. `tables`, `translations`, `screenDescriptions`, `designLink`,
  `sourceDirtyIgnores`, `writeReports`, `shotPublisher` and
  `isCataloguedAnalytics` have a body for a project without that data.
- Breaking: `AtlasProject.launch` is `AtlasProject.launchSettings`.
- Breaking: `flutter_automation_atlas.dart` exports only the types a project
  writes: `runAtlas`, `AtlasProject`, the settings, the journal schema, the
  tables, the checks, the store reader, the page parts and the shot source,
  publisher and shot. The engine classes stay internal. The barrel has no
  `AtlasHeadless`, `AtlasHeadlessInput` or `AtlasHeadlessReport`.
- Breaking: `AtlasHeadlessSettings.tryReadRecordedValues` reads any values a
  walk takes from the journal of a snapshot. It returns `null` when the
  records hold none. The `launch` hook finds them in
  `AtlasHeadlessLaunch.recordedValues`. `tryReadUploads`,
  `AtlasHeadlessUpload` and `AtlasHeadlessUploads` are gone.
- `AtlasHeadlessSettings.copiedDirectories` and `entryImports` hold paths
  relative to the project root.
- Breaking: `AtlasSourceHash` takes `AtlasStaleSettings`. The hash skips the
  imports of `automationDirectory` and `targetsDirectory` of the project. The
  stored manifest hashes of a project change when it imports these folders.
  `AtlasLocations.sourceHash` gives the hash of a project.
- Breaking: `normalize-manifests` reads no legacy hash.
  `AtlasSourceHash.hashLegacySource` is gone.
- Breaking: a flow is a probe series when a variant holds a `probeSeries`
  step, not by the suffix of its name. `AtlasDefinitions.read` takes no
  `includeProbeSeries`, and `AtlasDefinition.isProbeSeries` is
  `holdsProbeSeries`.
- Breaking: the page data lists `areas`, and each area holds its `groups`.
- Breaking: `AtlasBundleRendering` gives `pageBytes`, `bundleBytes`, `files`
  and `images`. `bundle` prints the bytes of the page and the bytes and the
  files of the whole bundle. `maxBundleBytes` limits the page.
  `maxBundleImages` also counts the shot files of a `files` bundle.
- `bundle` deletes every file and folder in `shots/` beside the page first, for
  every source.
- The page hides its footer when the footer has no text.
- The page reads no `artifactUrl` or `artifactUrls`.
- A run report whose end frame failed builds its snapshot: the step of the end
  frame opens no stage.
- `AtlasLocations.shotsDirectory` and `AtlasShotSheet.fileExtension` name the
  shots folder and the sheet extension once.
- Breaking: the page data stores its repeated long strings through
  `CatalogueBlobs` of `flutter_automation_mock`. `AtlasPageBlobs` is gone.

## 0.12.0

- Version bump with `flutter_automation_runner` 0.12.0.

## 0.11.0

- New screenshot source `sheets`. `bundle --shots sheets` writes the WebP sheets
  as files `shots/<sheet hash>.webp` beside the page, named by the hash of the
  sheet bytes. The page crops each screenshot from its sheet. `bundle` deletes
  every other file and folder in `shots/`. A host serves the page together with
  its files.
- `maxBundleImages` limits the images of a bundle, inline or as sheet files.
  `maxBundleBytes` limits the bundle page.
- Breaking: `AtlasShotSheet` takes the WebP `bytes` of the sheet instead of
  `dataUri`. It gives `dataUri` and `fileName` as getters.
- Breaking: `AtlasPageRenderer` takes `clock` instead of `command`. The page
  footer shows the source label and, on a bundle page, the build date in the
  page language.
- Breaking: a bundle page is `index.html` in a folder of its own for each
  edition and locale under the build folder: `bundle.<edition>[.<locale>]/`.
- Breaking: `AtlasPageRenderer` has no `const` constructor.
- Fix: the page shows the switch of the shot series on every variant that holds
  the series of another locale, the default locale included.

## 0.10.0

- New package. It is the atlas engine of an automation flow project. `runAtlas`
  has the commands `capture`, `stale`, `headless`, `normalize-manifests`,
  `source-commit`, `render` and `bundle`. A project implements `AtlasProject`
  and passes it to `runAtlas`.
- `--store <folder>` sets the folder of the snapshots, the declarations and the
  screenshots. `--source-label <text>` sets the label of the source.
- `render` and `bundle` write the page. The page takes the style of
  flutter_automation. The project name is the page title and the prefix of its
  browser keys. The page lists its flows under an Area switcher.
- An edition is a named list of `AtlasPagePart`s in
  `flutter_automation: atlas: editions:`. `full` holds every part. `lite` holds
  the flows and the screen descriptions.
- A screenshot comes from `files`, from `inline` WebP sheets or from `urls`
  that `AtlasShotPublisher` returns. `maxBundleBytes` and `maxBundleImages` of
  `flutter_automation: atlas:` have no default.
- `render` deletes the screenshots and the declarations that no stored snapshot
  names.
- `AtlasStaleSettings.routes` is optional. A project with no routes file leaves
  it `null`.
- `AtlasLaunchSettings.commandPrefix` holds the words put before `flutter` and
  `dart` in every command the atlas starts, such as `['fvm']`. Every headless
  comparison reads the Flutter version with `flutter --version --machine` run
  with that prefix. `headless --baseline` copies `.fvmrc` into the baseline
  worktree when the file exists.
- Each snapshot records `sourceCommit` and `sourceDirty`. The headless
  baseline takes `sourceCommit` while it is an ancestor of `HEAD`. Otherwise it
  searches the first-parent commits of `HEAD` for the commit that holds every
  stage source as recorded. `source-commit --snapshot <file>` prints that
  commit.
- A full capture of a variant of a flow in the QA catalogue, in the default
  locale, runs the runner with `--record <paths.recordings>`.
