---
name: export-flow
description: Turn a task described in words into a flow file that a tester imports into the QA panel. Write a flow variant, or a state-only preset with no steps, outside the flow list of the app. Walk it with --record, then write the file with --qa-export. Use for "make a flow file for the tester", "export the flow", "give the tester a flow for this task", "state-only preset", "сделай файл флоу для тестировщика", "выгрузи флоу", "флоу под задачу", "зроби файл флоу для тестувальника", "вивантаж флоу", "флоу під задачу", or any request to hand a flow to a tester as a file.
argument-hint: "<the task in words>"
allowed-tools: Bash, Read, Write, Edit, Grep, Glob, mcp__dart__hot_restart, mcp__dart__get_runtime_errors
---

A tester imports a flow file in the QA panel of a QA build. The panel then
walks the flow like a flow of the build. This skill turns a task in words into
that file.

Read the `## Automation` section of the project `AGENTS.md` first. This skill
uses these fields (bold names):

- **Task flows**, **Launch**, **Flows folder**
- **QA build**, **After an edit**, **Learned rules**

A field is missing? Ask the user one time and write the answer into the
section. A **QA build** of `none` means that the project has no QA panel. Stop
then. **Task flows** of `none` means that the project has no folder and no
command for task flows. Stop then, and ask the user to set the field up.

Five facts decide most sessions:

- **The file comes from a walk.** `--qa-export` reads the recordings that
  `--record` wrote. A variant with no passed recording stops the export.
- **The flow stays out of the app.** The flow source lives where **Task flows**
  names, never in the **Flows folder**. The QA catalogue and the checks of the
  project never see it.
- **The tester's build must know the flow.** The file names targets and mock
  keys. Export from a build of the same version and the same build number as the QA
  build of the tester.
  A newer build can hold a target that the tester's build lacks. The panel
  rejects such a file.
- **The file carries the version.** `--qa-export` writes the `version:` of the
  project `pubspec.yaml` as `app`, with the version and the build number. The
  panel of the tester shows it as `Recorded on <version> (<build>)`.
- **A name replaces.** The panel replaces an imported flow or preset of the same
  name. The panel rejects a name that a flow of the build, or a preset of the
  tester, already has. Give the file a name that neither uses.

`run-flow` owns the flow format, the dry run and the report. `mock-app` owns
what a mock key means. `drive-device` owns the device and the launch. In Claude Code
with the plugin, the names are `flutter-automation:run-flow`,
`flutter-automation:mock-app` and `flutter-automation:drive-device`. This skill
does not restate them.

## 1. Pick the kind of flow

| The task says | The flow is |
| --- | --- |
| a journey the tester must repeat or compare | a flow with steps (section 2) |
| a state to reach, then act in freely | a state-only preset (section 3) |

A file whose variants all have steps is a flow. A file with one variant and no
steps is a preset. The panel keeps the preset in the Presets sheet. The tester
applies it like a preset of his own. The panel leaves the screen free to the
tester and starts no walk. Use it when the tester needs a state, not a walk. A
file that mixes variants with steps and variants without steps is rejected.

## 2. Write the flow with steps

1. Resolve the task to a journey. List the flow files of the **Flows folder**.
   Reuse a block of the project when it fits.
2. Write one flow in the folder that **Task flows** names. Follow `run-flow`,
   section 2, for the variants, the finders and the blocks. Follow `run-flow`,
   section 3, for the scenario.
3. Name the flow after the task. A name never repeats a flow of the build.
4. Write `title`, `proves` and `entry` in the locale codes that the project
   documents. The tester reads them in the panel.
5. Put the flow into the command that **Task flows** names. The command runs
   the flows of the project and the flows of the folder together.

The command is a `main` that calls the flow entry of the project with the flows
of the project and the flows of the folder, in the shape of `run_flows.dart` in
`setup-automation`. The command does not exist yet? Write it in the folder of
the task flows and write its line into **Task flows**.

## 3. Write the state-only preset

1. Write one flow with one variant. The variant has `items: []`.
2. Put the whole state into `scenario`: the sections the task needs, with their
   profiles or settings. `mock-app` says which key does what.
3. Write `title` and `proves` as the state in words, for example "A seller with
   no listings". Write `entry` as the screen where the tester starts.

A state that the app reads on start needs a restart. The panel asks for it when
the tester applies a preset that changes a restart key. The import asks for no
restart.

## 4. Expand, walk and record

Run the commands that **Task flows** names. Start with the dry run.

```shell
<Task flows command> <flow> <variant> --dry-run 2>/dev/null
```

The answer holds the scenario and the resolved steps. A state-only variant
shows no steps. Then walk each variant on a device with `--record`.
`drive-device` picks the device. The app runs with the **Launch** arguments.
**Restart the app before every run**, as `run-flow` says.

```shell
<Task flows command> <flow> <variant> --record <recordings folder> 2>/dev/null
```

- The recordings folder lies beside the flow source, outside the repository
  paths that a project check reads.
- The run must report `"ok":true`. A failed run leaves the older passed
  recording in place. Only a passed run after the last edit of the flow
  counts, so walk again after every edit.
- A state-only variant needs a run too. The walk applies the scenario and ends.
  The recording proves that the scenario fits the mock of this build.

A failure of the walk is a finding of `run-flow`, section 6. A fix of a target
or a mock key lands there, and the walk starts again.

## 5. Export the file

```shell
<Task flows command> <flow> --recordings <recordings folder> --qa-export <file>
```

- The first argument is the flow name. The command reads the recordings of that
  flow and writes the one file.
- The file holds exactly one flow with every variant. Each variant needs a passed
  recording, or the command ends with an error. A preset file holds one variant.
- The command prints `{"qaExport", "flow"}` with the path and the name.
- The file holds no mock answers. The mock of the tester's build answers.
- Name the file after the flow, for example `<flow>.json`.

## 6. Hand it to the tester

Give the tester the file and these instructions:

1. Install the QA build of the same version and build number as the build that
   exported the file. Both stand in the file.
2. Open the QA panel and tap the import icon in the header, left of the cross.
3. Pick `Paste text` after you copy the text of the file, or pick `Choose file`.
   `Choose file` shows only when the app gives the panel a file picker.
4. Tap `Open` in the green snack. The app does not restart. A flow stands in the
   section `Imported` of the Flows and Autorun tabs. A preset stands in the
   Presets sheet.
5. Import the file again to replace the flow or the preset. When the task ends,
   delete it: `Delete imported flow` on the map of the flow, or the bin icon in
   the Presets sheet.

The map of an imported flow and the row of an imported preset show `Imported ·
Recorded on <version> (<build>)`. A file with no build number shows `Recorded on
<version>`. A file with no version shows `Recorded on an unknown build`.

The panel states the cause when it rejects a file. These causes exist:

- the text is no JSON;
- the file has a version that the build does not read;
- the file holds no flow or more than one flow;
- the flow mixes variants with steps and variants without steps;
- the name cannot name a file;
- the build has a flow of this name;
- a preset of the tester has the name of the preset in the file;
- the flow needs targets or mock keys that the build lacks, and the panel
  lists the ids and the keys;
- a scenario does not fit the mock of the build.

The check reads the `valueKey` finders of the form `<scope>.<type>.<name>`. It
does not read the `localeKey`, `text`, `calendarDay` and `dateText` finders.

A flow of the build can get the name of an imported flow after an update. The
imported flow then shows on the Flows tab as a grey card with the reason, and
the Autorun tab leaves it out. The same card shows a stored flow when a newer
build lacks one of its targets or keys.

## 7. Verify

- The dry run expands clean and each variant walked with `"ok":true`.
- The export printed `qaExport`.
- A fix that touched Dart passes the **After an edit** commands. Name the
  command and its result when you report it.
- Report the flow name, the variants, the file path and the version of the
  build that exported it.

## 8. Where a finding goes

A rule you learned goes into the document that **Learned rules** names, as one
sentence about what is true now. Never write it into this skill. The package
installs the skill, and the next update replaces a local edit.
