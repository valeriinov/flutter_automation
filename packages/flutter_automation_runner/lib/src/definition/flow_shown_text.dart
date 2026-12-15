import 'package:flutter_automation_runner/src/definition/flow_finder.dart';

/// {@category Utils}
///
/// The text that a waiting step expects inside the element of its finder.
///
/// The value is a string, a `FlowParam` or a map of locale code to string,
/// as the value of a [FlowValueFinder].
final class FlowShownText {
  /// What the text reads: a string, a `FlowParam` or a per-locale map.
  final Object value;

  /// Whether [value] is a locale key and not the text itself.
  final bool isLocaleKey;

  /// Expects a text with the value [value].
  const FlowShownText.text(this.value) : isLocaleKey = false;

  /// Expects a text that carries the mark of the locale key [key].
  const FlowShownText.localeKey(Object key) : value = key, isLocaleKey = true;

  /// The finder of the text: `by` `text` or `by` `localeKey`.
  FlowValueFinder get finder {
    if (isLocaleKey) {
      return ByLocaleKey(value);
    }

    return ByText(value);
  }

  /// The finder of the text among the descendants of what [element] finds,
  /// [element] itself included.
  FlowFinder within(FlowFinder element) {
    return ByDescendant(of: element, matching: finder, matchRoot: true);
  }
}
