# flutter_automation

The base of the set: target markup, the registry of commands the app answers,
and the build switches. Every other package builds on it.

## Libraries

| Import | Host-safe | Holds |
| --- | --- | --- |
| `package:flutter_automation/automation_target.dart` | Yes, no Flutter import | `AutomationTarget`, `AutomationTargetType`, `AutomationIdComposer`, `AutomationTargetWithKey`, `AutomationTimelineLabel`. |
| `package:flutter_automation/flutter_automation.dart` | No, imports Flutter | Everything above, plus `automationTarget()`, `AutomationSettings`, `AutomationCommandRegistry`, `AutomationCommandHandler`, `AutomationTimeline`, `LocaleKeyMarker`, `AutomationTextReader`. |

| `package:flutter_automation/automation_date_pattern.dart` | Yes | `AutomationDatePattern`: writes a date by a pattern of `yyyy`, `MM` and `dd`. |
| `package:flutter_automation/locale_key_marker.dart` | Yes, no Flutter import | `LocaleKeyMarker`: the invisible mark of a locale key in a translation string. |

"Host-safe" means a program in the plain Dart VM can import the library. A flow
and the target enums it reads import only `automation_target.dart`.
`tool/host_probe.dart` runs that import in the Dart VM.

## API

### Targets

One enum per flow. The id is `<scope>.<type>.<name>`.

```dart
import 'package:flutter_automation/automation_target.dart';

enum CatalogTarget with AutomationIdComposer {
  screen(AutomationTargetType.screen),
  list(AutomationTargetType.panel);

  @override
  final AutomationTargetType type;

  const CatalogTarget(this.type);

  @override
  String get scope => 'catalog';
}
```

`CatalogTarget.list.id` is `catalog.panel.list`.

### An element the screen shows more than once

One id must resolve to one widget. A delete button on every card of a list
therefore takes `withKey(key)`. The method returns the same target with the key
of the record as a fourth id segment: `<scope>.<type>.<name>.<key>`.

The key is the key of the record the element shows, a string or an int: the id
of a notification, the id of a message, the code of a country. It is not a
Flutter widget `Key`. A record key stays with its element when the list sorts
or drops a row.

```dart
// The app marks every card.
DeleteButton(onPressed: onDeletePressed)
    .automationTarget(CatalogTarget.deleteButton.withKey(item.id))

// The flow names one of them. It imports automation_target.dart for withKey.
Tap(ByTarget(CatalogTarget.deleteButton.withKey(42)))
```

`CatalogTarget.deleteButton.withKey(42).id` is
`catalog.button.deleteButton.42`. The id dump, the `--catalogue` output and the
step label of a report all show this id. A key with a dot or a space keeps the
`<scope>.<type>.` prefix, because the key comes after the name. The same screen
can carry the target without a key on one element and with a key on others:
each id stays its own.

### An element a shared widget builds inside itself

A shared widget, such as a row with a private delete button, does not know the
record it shows, and it takes no key parameter. The call site gives the key with
`automationKey(key)`. The shared widget marks its inner element with
`automationKeyedTarget(target)`, which attaches `target.withKey(key)` of the
nearest `automationKey` above it.

```dart
// The call site knows the record.
RouteRow(point: point).automationKey(point.id)

// The shared widget marks its private button.
IconButton(icon: deleteIcon, onPressed: onDeletePressed)
    .automationKeyedTarget(RouteTarget.deleteButton)

// The flow names the button of one row.
Tap(ByTarget(RouteTarget.deleteButton.withKey(42)))
```

Without an `automationKey` above, `automationKeyedTarget` marks nothing, so
copies of the shared widget never share one id. Without target marking, both
methods return the widget untouched.

### Marking a widget

```dart
import 'package:flutter_automation/flutter_automation.dart';

ListView(children: tiles).automationTarget(CatalogTarget.list)
```

The id reaches the agent as a `ValueKey` for the driver finder and as a
`Semantics.identifier` for the native accessibility tree. When
`AutomationSettings.isMarkingEnabled` is false the call returns the widget
untouched.

### Switches

`AutomationSettings` holds compile-time constants. Each one is false in a
release build, except `isMarkingEnabled` and `isLocaleKeyMarkingEnabled` under
`ENABLE_AUTOMATION_MARKING`.

| Constant | Define | Effect |
| --- | --- | --- |
| `isEnabled` | `ENABLE_AUTOMATION` | Master switch. |
| `isSemanticsEnabled` | `ENABLE_AUTOMATION_SEMANTICS` (default true) | Raises the semantics tree. |
| `isFrameProfilingEnabled` | `ENABLE_AUTOMATION_FRAME_PROFILING` | Names widgets and render objects in traced frames. |
| `isMarkingEnabled` | `ENABLE_AUTOMATION_MARKING` | Targets and locale keys are marked with no driver, also in a release build. A QA build sets it so an in-app player finds its targets. `isEnabled` implies it. |
| `isLocaleKeyMarkingEnabled` | `ENABLE_AUTOMATION_LOCALE_KEYS`, or `ENABLE_AUTOMATION_MARKING` | A translation string carries the mark of its key. |

### Commands

A subsystem registers what the app answers. `flutter_automation_mock` and
`flutter_automation_driver` use it.

```dart
AutomationCommandRegistry.register(
  'echo',
  (payload) async => '"${payload['text']}"',
);
```

An `AutomationCommandHandler` takes the decoded JSON payload and returns a JSON string.
A command that nothing registered throws, so a run fails before its first step.

### Timeline spans

`AutomationTimeline.span(label, body)` names the work of the app inside a
traced frame. A build without the switch calls `body` and nothing else.

## `pubspec.yaml` keys

None. This package reads no `pubspec.yaml` section. The runner reads the
`flutter_automation:` section; see
[`flutter_automation_runner`](../flutter_automation_runner).
