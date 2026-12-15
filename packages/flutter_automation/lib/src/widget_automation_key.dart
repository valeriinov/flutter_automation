import 'package:flutter/widgets.dart';
import 'package:flutter_automation/src/automation_settings.dart';
import 'package:flutter_automation/src/automation_target.dart';
import 'package:flutter_automation/src/automation_target_with_key.dart';
import 'package:flutter_automation/src/widget_automation_target.dart';

/// {@category Extensions}
///
/// Extension on [Widget] that marks an element a shared widget builds inside
/// itself, such as the delete button of a row, with the record key that the
/// call site of the row knows.
///
/// The call site gives the key with [automationKey]. The shared widget marks
/// its inner element with [automationKeyedTarget]. The shared widget takes no
/// key parameter.
extension WidgetAutomationKey on Widget {
  /// Gives [key] to each [automationKeyedTarget] call inside this widget, when
  /// the build marks targets ([AutomationSettings.isMarkingEnabled]).
  ///
  /// The [key] parameter is the key of the record the widget shows, a string
  /// or an int, as for `AutomationTarget.withKey`. It is not a Flutter widget
  /// `Key`. Without target marking, the method returns the widget untouched.
  ///
  /// Example:
  /// ```dart
  /// RoutePointTile(point: point).automationKey(point.settlement.id)
  /// ```
  Widget automationKey(Object key) {
    if (!AutomationSettings.isMarkingEnabled) {
      return this;
    }

    return _AutomationKeyScope(recordKey: key, child: this);
  }

  /// Attaches [target] with the key of the nearest [automationKey] above this
  /// widget: `<scope>.<type>.<name>.<key>`.
  ///
  /// Without target marking, the method returns the widget untouched. Without
  /// an [automationKey] above, the widget gets no target, so copies of the
  /// widget never share one id.
  ///
  /// Example:
  /// ```dart
  /// IconButton(icon: deleteIcon, onPressed: onDeletePressed)
  ///     .automationKeyedTarget(RouteAutomationTarget.deletePoint)
  /// ```
  Widget automationKeyedTarget(AutomationTarget target) {
    if (!AutomationSettings.isMarkingEnabled) {
      return this;
    }

    return Builder(builder: _buildKeyedTarget(target));
  }

  WidgetBuilder _buildKeyedTarget(AutomationTarget target) {
    return (context) {
      final recordKey = _AutomationKeyScope.maybeOf(context);

      if (recordKey == null) {
        return this;
      }

      return automationTarget(target.withKey(recordKey));
    };
  }
}

final class _AutomationKeyScope extends InheritedWidget {
  final Object recordKey;

  const _AutomationKeyScope({required this.recordKey, required super.child});

  static Object? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<_AutomationKeyScope>()
        ?.recordKey;
  }

  @override
  bool updateShouldNotify(_AutomationKeyScope oldWidget) {
    return recordKey != oldWidget.recordKey;
  }
}
