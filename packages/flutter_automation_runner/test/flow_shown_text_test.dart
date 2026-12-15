import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_automation/automation_target.dart';
import 'package:flutter_automation_runner/automation_flow_definition.dart';
import 'package:flutter_automation_runner/widget_tester_finders.dart';

const _price = '120 UAH';
const _target = ByTarget(_OfferTarget.price);
const _targetJson = {'by': 'valueKey', 'value': 'offer.label.price'};

void main() {
  group('FlowShownText Tests', () {
    _waitFor_should_keepTheFinderWithoutShows();
    _waitFor_should_findTheTextWithinTheTarget();
    _waitFor_should_findTheLocaleKeyWithinTheTarget();
    _waitFor_should_writeTheBlockParamOfTheText();
    _waitForAbsent_should_findTheTextWithinTheTarget();
    _shownText_should_matchTheTextOfTheTargetItself();
    _shownText_should_findNothingWithoutTheTarget();
  });
}

void _waitFor_should_keepTheFinderWithoutShows() {
  test('WaitFor should keep the finder without shows', () {
    expect(const WaitFor(_target).toJson(), {
      'action': 'waitFor',
      'finder': _targetJson,
    });
    expect(const WaitForAbsent(_target).toJson(), {
      'action': 'waitForAbsent',
      'finder': _targetJson,
    });
  });
}

void _waitFor_should_findTheTextWithinTheTarget() {
  test('WaitFor should find the text within the target', () {
    final json = const WaitFor(
      _target,
      shows: FlowShownText.text(_price),
      label: 'price shown',
    ).toJson();

    expect(json, {
      'action': 'waitFor',
      'label': 'price shown',
      'finder': {
        'by': 'descendant',
        'of': _targetJson,
        'matching': {'by': 'text', 'value': _price},
        'matchRoot': true,
      },
    });
  });
}

void _waitFor_should_findTheLocaleKeyWithinTheTarget() {
  test('WaitFor should find the locale key within the target', () {
    final json = const WaitFor(
      _target,
      shows: FlowShownText.localeKey('offerPrice'),
    ).toJson();

    expect((json['finder'] as Map<String, Object?>)['matching'], {
      'by': 'localeKey',
      'value': 'offerPrice',
    });
  });
}

void _waitFor_should_writeTheBlockParamOfTheText() {
  test('WaitFor should write the block param of the text', () {
    final json = const WaitFor(
      _target,
      shows: FlowShownText.text(FlowParam('price')),
    ).toJson();

    expect((json['finder'] as Map<String, Object?>)['matching'], {
      'by': 'text',
      'value': const FlowParam('price').placeholder,
    });
  });
}

void _waitForAbsent_should_findTheTextWithinTheTarget() {
  test('WaitForAbsent should find the text within the target', () {
    final json = const WaitForAbsent(
      _target,
      shows: FlowShownText.text(_price),
    ).toJson();

    expect(json['action'], 'waitForAbsent');
    expect(json['finder'], {
      'by': 'descendant',
      'of': _targetJson,
      'matching': {'by': 'text', 'value': _price},
      'matchRoot': true,
    });
  });
}

void _shownText_should_matchTheTextOfTheTargetItself() {
  testWidgets('FlowShownText should match the text of the target itself', (
    tester,
  ) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Text(_price, key: ValueKey('offer.label.price')),
      ),
    );

    expect(_findShownPrice(), findsOneWidget);
  });
}

void _shownText_should_findNothingWithoutTheTarget() {
  testWidgets('FlowShownText should find nothing without the target', (
    tester,
  ) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Text(_price),
      ),
    );

    expect(_findShownPrice(), findsNothing);
  });
}

Finder _findShownPrice() {
  return AutomationWidgetTesterFinders.build(
    const AutomationRelativeSpec(
      isAncestor: false,
      of: AutomationValueKeySpec('offer.label.price'),
      matching: AutomationTextSpec(_price),
      matchRoot: true,
    ),
  );
}

enum _OfferTarget with AutomationIdComposer {
  price(AutomationTargetType.label);

  @override
  final AutomationTargetType type;

  const _OfferTarget(this.type);

  @override
  String get scope => 'offer';
}
