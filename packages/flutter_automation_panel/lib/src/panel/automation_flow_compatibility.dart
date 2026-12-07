import 'package:flutter_automation_mock/flutter_automation_mock.dart';
import 'package:flutter_automation_mock/mock_catalogue.dart';

/// Finds what a flow names that the build does not have.
///
/// The check reads the `valueKey` finders of the steps and the keys of the
/// scenario of each variant.
abstract final class AutomationFlowCompatibility {
  static final _targetIdPattern = RegExp(
    r'^[a-z][A-Za-z0-9_]*\.[a-z][A-Za-z0-9_]*\.[A-Za-z0-9_]+(\..+)?$',
  );
  static const _transportKeys = {
    MockScenario.latencyKey,
    MockScenario.latencySeedKey,
    MockScenario.failuresKey,
    MockScenario.latenciesKey,
  };

  /// The target ids of [flow] that [targetIds] lacks, sorted.
  ///
  /// A `valueKey` of the form `<scope>.<type>.<name>` is a target id. The
  /// check accepts it when it equals an id of [targetIds] or continues one
  /// after a dot, as a data tail does. The check ignores a value of another
  /// form.
  static List<String> findMissingTargets(
    AutomationCatalogueFlow flow,
    Set<String> targetIds,
  ) {
    final values = <String>{};

    for (final variant in flow.variants) {
      for (final step in variant.steps) {
        _collectValueKeys(step.finder, values);
      }
    }

    return values
        .where(_targetIdPattern.hasMatch)
        .where((value) => !_isKnownTarget(value, targetIds))
        .toList()
      ..sort();
  }

  /// The scenario keys of [flow] that the mock of this build lacks, sorted.
  ///
  /// A top-level key is a section name or a transport key of [MockScenario].
  /// Another top-level key is missing. A key inside a section is
  /// `<section>.<key>` in the result. It is missing when the section drops it,
  /// see `MockSection.droppedKeys`.
  ///
  /// The [sectionsByName] parameter holds the sections of the mock by name,
  /// see [indexSections].
  static List<String> findMissingKeys(
    AutomationCatalogueFlow flow,
    Map<String, MockSection<Object?>> sectionsByName,
  ) {
    final missing = <String>{};

    for (final variant in flow.variants) {
      for (final MapEntry(:key, :value) in variant.scenario.entries) {
        missing.addAll(_findMissingKeys(key, value, sectionsByName[key]));
      }
    }

    return missing.toList()..sort();
  }

  /// The [sections] by their names.
  static Map<String, MockSection<Object?>> indexSections(
    List<MockSection<Object?>> sections,
  ) {
    return {for (final section in sections) section.name: section};
  }

  static Iterable<String> _findMissingKeys(
    String key,
    Object? value,
    MockSection<Object?>? section,
  ) {
    if (section == null) {
      return _transportKeys.contains(key) ? const [] : [key];
    }

    if (value is! Map<String, Object?>) {
      return const [];
    }

    return [
      for (final settingKey in _droppedKeys(section, value)) '$key.$settingKey',
    ];
  }

  static Set<String> _droppedKeys(
    MockSection<Object?> section,
    Map<String, Object?> sectionJson,
  ) {
    try {
      return section.droppedKeys(sectionJson);
    } on Object {
      return const {};
    }
  }

  static void _collectValueKeys(Object? finder, Set<String> values) {
    if (finder is! Map<String, Object?>) {
      return;
    }

    final value = finder['value'];

    if (finder['by'] == 'valueKey' && value is String) {
      values.add(value);
    }

    for (final nested in finder.values) {
      _collectValueKeys(nested, values);
    }
  }

  static bool _isKnownTarget(String value, Set<String> targetIds) {
    if (targetIds.contains(value)) {
      return true;
    }

    int dot = value.indexOf('.');

    while (dot >= 0) {
      if (targetIds.contains(value.substring(0, dot))) {
        return true;
      }

      dot = value.indexOf('.', dot + 1);
    }

    return false;
  }
}
