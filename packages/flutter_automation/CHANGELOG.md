# Changelog

## 0.22.0

- Version bump to match the atlas 0.22.0.

## 0.21.3

- Version bump to match the atlas 0.21.3.

## 0.21.2

- Version bump to match the atlas 0.21.2.

## 0.21.1

- Version bump to match the runner 0.21.1.

## 0.21.0

- `Widget.automationKey(key)` gives a record key to the marks inside a widget,
  and `Widget.automationKeyedTarget(target)` marks an element with
  `target.withKey(key)` of the nearest `automationKey`. Without a key above,
  the element gets no target.

## 0.20.0

- Version bump to match the atlas 0.20.0.

## 0.19.1

- Version bump to match the panel 0.19.1.

## 0.19.0

- Version bump with `flutter_automation_panel` 0.19.0.

## 0.18.0

- Version bump with `flutter_automation_panel` 0.18.0.

## 0.17.0

- Version bump with `flutter_automation_panel` 0.17.0.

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

- Version bump with `flutter_automation_runner` 0.14.0.

## 0.13.3

- Version bump with `flutter_automation_atlas` 0.13.3.

## 0.13.2

- Version bump with `flutter_automation_runner` 0.13.2.

## 0.13.1

- New `AutomationTextReader.tryRead`: the text that a widget shows, for the
  text finders of the driver, the runner and the QA panel. The `RichText` of a
  `WidgetSpan` child gives its own text.

## 0.13.0

- Version bump with `flutter_automation_runner` 0.13.0.

## 0.12.0

- Version bump with `flutter_automation_runner` 0.12.0.

## 0.11.0

- Version bump with `flutter_automation_atlas` 0.11.0.

## 0.10.0

- Version bump with `flutter_automation_mock` 0.10.0.

## 0.9.4

- Version bump with `flutter_automation_mock` 0.9.4.

## 0.9.3

- Version bump with `flutter_automation_mock` 0.9.3.

## 0.9.2

- Documentation: the library table lists `automation_date_pattern.dart` and
  `locale_key_marker.dart`.

## 0.9.1

- Version bump with `flutter_automation_panel` 0.9.1.

## 0.9.0

- Version bump with `flutter_automation_panel` 0.9.0.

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

- New `AutomationSettings.isMarkingEnabled` and the define
  `ENABLE_AUTOMATION_MARKING`. It has no `kReleaseMode` condition.
  `WidgetAutomationTarget.automationTarget` reads it, and `isEnabled` implies
  it. `isLocaleKeyMarkingEnabled` is also true under it. The driver and the
  other switches stay out of a release build.
- New library `automation_date_pattern.dart` with `AutomationDatePattern`,
  moved from the runner. It writes a day by a pattern (`format`, `resolveDay`,
  `writeDayText`, `writeDayKey`). The runner and the panel player read a date
  finder through it. It imports no Flutter code.

## 0.7.0

- No change; released together with the other packages.

## 0.6.1

- No change; released together with the other packages.

## 0.6.0

- New `AutomationTarget.withKey(key)` in the extension
  `AutomationTargetWithKey`. It returns the same target with the key of a
  record as the last id segment, `<scope>.<type>.<name>.<key>`, so an element
  that a screen shows more than once gets a target of its own. The key is a
  string or an int.

## 0.5.1

- No changes. The version follows the other packages.

## 0.5.0

- Breaking: the registry of commands is `AutomationCommandRegistry`. The
  function type that answers one command is `AutomationCommandHandler`.
- Breaking: the build switches are `ENABLE_AUTOMATION` and
  `ENABLE_AUTOMATION_LOCALE_KEYS`.

## 0.4.0

- New library `automation_target.dart` with `AutomationTarget`,
  `AutomationTargetType`, `AutomationIdComposer` and `AutomationTimelineLabel`.
  It imports no Flutter code, so target enums compile in the Dart VM of the
  host. The barrel `flutter_automation.dart` re-exports it.
