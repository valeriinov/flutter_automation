import 'package:flutter/widgets.dart';
import 'package:flutter_automation/flutter_automation.dart';
import 'package:flutter_test/flutter_test.dart';

const _keyedId = 'sample.button.delete.42';

void main() {
  group('WidgetAutomationKey Tests', () {
    _widgetAutomationKey_should_keyTheInnerTargetByTheRecordKey();
    _widgetAutomationKey_should_leaveTheInnerWidgetUnmarkedWithoutAKey();
    _widgetAutomationKey_should_takeTheNearestRecordKey();
    _widgetAutomationKey_should_returnTheWidgetUntouchedWhenMarkingIsOff();
  });
}

void _widgetAutomationKey_should_keyTheInnerTargetByTheRecordKey() {
  testWidgets(
    'WidgetAutomationKey should key the inner target by the record key',
    skip: !AutomationSettings.isMarkingEnabled,
    (tester) async {
      await tester.pumpWidget(
        _Row(
          child: const SizedBox().automationKeyedTarget(_SampleTarget.delete),
        ).automationKey(42),
      );

      expect(find.byKey(const ValueKey(_keyedId)), findsOneWidget);
    },
  );
}

void _widgetAutomationKey_should_leaveTheInnerWidgetUnmarkedWithoutAKey() {
  testWidgets(
    'WidgetAutomationKey should leave the inner widget unmarked without a key',
    skip: !AutomationSettings.isMarkingEnabled,
    (tester) async {
      await tester.pumpWidget(
        const SizedBox().automationKeyedTarget(_SampleTarget.delete),
      );

      expect(find.byType(Semantics), findsNothing);
      expect(find.byType(SizedBox), findsOneWidget);
    },
  );
}

void _widgetAutomationKey_should_takeTheNearestRecordKey() {
  testWidgets(
    'WidgetAutomationKey should take the nearest record key',
    skip: !AutomationSettings.isMarkingEnabled,
    (tester) async {
      await tester.pumpWidget(
        _Row(
          child: _Row(
            child: const SizedBox().automationKeyedTarget(_SampleTarget.delete),
          ).automationKey(42),
        ).automationKey(7),
      );

      expect(find.byKey(const ValueKey(_keyedId)), findsOneWidget);
    },
  );
}

void _widgetAutomationKey_should_returnTheWidgetUntouchedWhenMarkingIsOff() {
  test(
    'WidgetAutomationKey should return the widget untouched when marking is '
    'off',
    skip: AutomationSettings.isMarkingEnabled,
    () {
      const widget = SizedBox();

      expect(widget.automationKey(42), same(widget));
      expect(widget.automationKeyedTarget(_SampleTarget.delete), same(widget));
    },
  );
}

class _Row extends StatelessWidget {
  final Widget child;

  const _Row({required this.child});

  @override
  Widget build(BuildContext context) {
    return Directionality(textDirection: TextDirection.ltr, child: child);
  }
}

enum _SampleTarget with AutomationIdComposer {
  delete;

  @override
  AutomationTargetType get type => AutomationTargetType.button;

  @override
  String get scope => 'sample';
}
