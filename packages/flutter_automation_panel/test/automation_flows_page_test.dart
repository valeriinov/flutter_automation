import 'package:flutter/material.dart';
import 'package:flutter_automation_mock/mock_catalogue.dart';
import 'package:flutter_automation_panel/flutter_automation_panel.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_utils/sample_panel.dart';

void main() {
  group('AutomationFlowsPage Widget Tests', () {
    _automationFlowsPage_should_drawAreasAndTheirGroupsInCatalogueOrder();
    _automationFlowsPage_should_drawGroupsWithoutAreasAsAFlatList();
    _automationFlowsPage_should_keepCatalogueOrderForMixedGroups();
    _automationFlowsPage_should_listTheImportedSectionAtTheBottomOfAll();
    _automationFlowsPage_should_showOnlyTheImportedSectionUnderImported();
    _automationFlowsPage_should_countOnlyTheFlowsTheTesterCanStart();
    _automationFlowsPage_should_drawAGreyCardForAnUnavailableFlow();
    _automationFlowsPage_should_keepTheCardsUnderImportedZero();
    _automationFlowsPage_should_dropTheImportedLabelWithoutACard();
    _automationFlowsPage_should_hintTheHeaderIconWhenNothingIsImported();
    _automationFlowsPage_should_deleteAnUnavailableFlowWithoutARestart();
    _automationFlowsPage_should_hideTheFilterWithoutAStateStore();
  });
}

AutomationCatalogueFlow _flowIn(String group) {
  return AutomationCatalogueFlow(
    name: '${group}Flow',
    group: group,
    title: {'en': '$group flow'},
    variants: const [AutomationCatalogueVariant(name: 'main')],
  );
}

AutomationCatalogueGroup _group(String name, [String? area]) {
  return AutomationCatalogueGroup(name: name, title: {'en': name}, area: area);
}

Future<void> _pumpFlowsPage(
  WidgetTester tester,
  AutomationCatalogue catalogue,
) async {
  tester.view.devicePixelRatio = 2;
  tester.view.physicalSize = const Size(780, 1688);

  addTearDown(tester.view.reset);

  final sample = await createSamplePanel(tester, catalogue: catalogue);

  await tester.pumpWidget(
    hostApp(child: panelHost(sample, const AutomationFlowsPage())),
  );
}

List<String> _textsByPosition(WidgetTester tester, List<String> texts) {
  final sorted = [...texts]
    ..sort(
      (first, second) => tester
          .getTopLeft(find.text(first))
          .dy
          .compareTo(tester.getTopLeft(find.text(second)).dy),
    );

  return sorted;
}

void _automationFlowsPage_should_drawAreasAndTheirGroupsInCatalogueOrder() {
  testWidgets(
    'AutomationFlowsPage should draw areas and their groups in catalogue order',
    (tester) async {
      await _pumpFlowsPage(
        tester,
        AutomationCatalogue(
          areas: const [
            AutomationCatalogueArea(
              name: 'shopping',
              title: {'en': 'Shopping'},
            ),
            AutomationCatalogueArea(name: 'browse', title: {'en': 'Browse'}),
          ],
          groups: [
            _group('basket', 'shopping'),
            _group('items', 'browse'),
            _group('catalog', 'browse'),
          ],
          flows: [_flowIn('catalog'), _flowIn('items'), _flowIn('basket')],
        ),
      );

      const expected = [
        'Shopping',
        'BASKET',
        'basket flow',
        'Browse',
        'ITEMS',
        'items flow',
        'CATALOG',
        'catalog flow',
      ];

      expect(
        _textsByPosition(tester, [...expected].reversed.toList()),
        expected,
      );
    },
  );
}

void _automationFlowsPage_should_drawGroupsWithoutAreasAsAFlatList() {
  testWidgets(
    'AutomationFlowsPage should draw groups without areas as a flat list',
    (tester) async {
      await _pumpFlowsPage(
        tester,
        AutomationCatalogue(
          groups: [_group('items'), _group('catalog')],
          flows: [_flowIn('catalog'), _flowIn('items')],
        ),
      );

      const expected = ['ITEMS', 'items flow', 'CATALOG', 'catalog flow'];

      expect(
        _textsByPosition(tester, [...expected].reversed.toList()),
        expected,
      );
      expect(find.text('Shopping'), findsNothing);
    },
  );
}

void _automationFlowsPage_should_keepCatalogueOrderForMixedGroups() {
  testWidgets(
    'AutomationFlowsPage should keep catalogue order for mixed groups',
    (tester) async {
      await _pumpFlowsPage(
        tester,
        AutomationCatalogue(
          areas: const [
            AutomationCatalogueArea(
              name: 'shopping',
              title: {'en': 'Shopping'},
            ),
          ],
          groups: [_group('help'), _group('basket', 'shopping')],
          flows: [_flowIn('basket'), _flowIn('help')],
        ),
      );

      const expected = [
        'HELP',
        'help flow',
        'Shopping',
        'BASKET',
        'basket flow',
      ];

      expect(
        _textsByPosition(tester, [...expected].reversed.toList()),
        expected,
      );
    },
  );
}

const _recordedApp = AutomationCatalogueApp(version: '0.5.41', build: '231');

AutomationCatalogue _importedCatalogue(
  String name, {
  List<Map<String, Object?>> finders = const [],
  AutomationCatalogueApp? app,
}) {
  return AutomationCatalogue(
    flows: [
      AutomationCatalogueFlow(
        name: name,
        title: {'en': '$name title'},
        variants: [
          AutomationCatalogueVariant(
            name: 'main',
            steps: [
              const AutomationCatalogueStep(label: 'Open', action: 'tap'),
              for (final finder in finders)
                AutomationCatalogueStep(
                  label: 'Tap',
                  action: 'tap',
                  finder: finder,
                ),
            ],
          ),
        ],
      ),
    ],
    app: app,
  );
}

/// Pumps the Flows page with two imported flows the tester can start and one
/// that needs a target the build lacks.
Future<SamplePanel> _pumpImported(
  WidgetTester tester, {
  bool hasStateStore = true,
  bool hasAvailable = true,
  bool hasUnavailable = true,
}) async {
  tester.view.devicePixelRatio = 2;
  tester.view.physicalSize = const Size(780, 1688);

  addTearDown(tester.view.reset);

  final sample = await createSamplePanel(
    tester,
    catalogue: AutomationCatalogue(
      groups: [_group('items')],
      flows: [_flowIn('items')],
    ),
    targetIds: const {'login.button.signIn'},
    hasStateStore: hasStateStore,
  );

  final store = sample.mock.stateStore;

  await tester.runAsync(() async {
    for (final name in ['alpha', 'beta']) {
      if (hasAvailable) {
        await store?.saveImportedFlow(name, _importedCatalogue(name).toJson());
      }
    }

    if (hasUnavailable) {
      await store?.saveImportedFlow(
        'gone',
        _importedCatalogue(
          'gone',
          finders: [
            {'by': 'valueKey', 'value': 'login.button.gone'},
          ],
          app: _recordedApp,
        ).toJson(),
      );
    }
  });
  await SamplePanel.reloadImported(tester, sample);
  await tester.pumpWidget(
    hostApp(child: panelHost(sample, const AutomationFlowsPage())),
  );
  await tester.pumpAndSettle();

  return sample;
}

void _automationFlowsPage_should_listTheImportedSectionAtTheBottomOfAll() {
  testWidgets('AutomationFlowsPage should list the imported section at the '
      'bottom of All', (tester) async {
    await _pumpImported(tester);

    const expected = ['ITEMS', 'items flow', 'IMPORTED', 'alpha title'];

    expect(_textsByPosition(tester, [...expected].reversed.toList()), expected);
    expect(find.text('beta title'), findsOneWidget);
  });
}

void _automationFlowsPage_should_showOnlyTheImportedSectionUnderImported() {
  testWidgets('AutomationFlowsPage should show only the imported section '
      'under Imported', (tester) async {
    await _pumpImported(tester);
    await tester.tap(find.text(sampleStrings.importedFilter(2)));
    await tester.pumpAndSettle();

    expect(find.text('items flow'), findsNothing);
    expect(find.text('ITEMS'), findsNothing);
    expect(find.text('IMPORTED'), findsOneWidget);
    expect(find.text('alpha title'), findsOneWidget);

    await tester.tap(find.text(sampleStrings.allFilter));
    await tester.pumpAndSettle();

    expect(find.text('items flow'), findsOneWidget);
  });
}

void _automationFlowsPage_should_countOnlyTheFlowsTheTesterCanStart() {
  testWidgets('AutomationFlowsPage should count only the flows the tester '
      'can start', (tester) async {
    await _pumpImported(tester);

    expect(find.text(sampleStrings.importedFilter(2)), findsOneWidget);
    expect(find.text(sampleStrings.importedFilter(3)), findsNothing);
  });
}

void _automationFlowsPage_should_drawAGreyCardForAnUnavailableFlow() {
  testWidgets('AutomationFlowsPage should draw a grey card for an unavailable '
      'flow', (tester) async {
    await _pumpImported(tester);

    const reason = 'This build lacks targets: login.button.gone';

    expect(find.text('gone title'), findsOneWidget);
    expect(find.text(reason), findsOneWidget);
    expect(find.text('Recorded on 0.5.41 (231)'), findsOneWidget);
    expect(find.byTooltip(sampleStrings.deleteImportedFlow), findsOneWidget);
    expect(
      find.ancestor(
        of: find.text('gone title'),
        matching: find.byType(AutomationFlowTile),
      ),
      findsNothing,
    );
  });
}

void _automationFlowsPage_should_keepTheCardsUnderImportedZero() {
  testWidgets('AutomationFlowsPage should keep the cards under Imported (0)', (
    tester,
  ) async {
    await _pumpImported(tester, hasAvailable: false);

    expect(find.text(sampleStrings.importedFilter(0)), findsOneWidget);

    await tester.tap(find.text(sampleStrings.importedFilter(0)));
    await tester.pumpAndSettle();

    expect(find.text('gone title'), findsOneWidget);
    expect(find.text(sampleStrings.noImportedFlows), findsNothing);
  });
}

void _automationFlowsPage_should_dropTheImportedLabelWithoutACard() {
  testWidgets('AutomationFlowsPage should leave out the imported label when '
      'the search leaves no card', (tester) async {
    await _pumpImported(tester);

    expect(find.text('IMPORTED'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'items');
    await tester.pumpAndSettle();

    expect(find.text('items flow'), findsOneWidget);
    expect(find.text('IMPORTED'), findsNothing);
  });
}

void _automationFlowsPage_should_hintTheHeaderIconWhenNothingIsImported() {
  testWidgets('AutomationFlowsPage should hint the header icon when nothing '
      'is imported', (tester) async {
    await _pumpImported(tester, hasAvailable: false, hasUnavailable: false);

    expect(find.text(sampleStrings.noImportedFlows), findsNothing);

    await tester.tap(find.text(sampleStrings.importedFilter(0)));
    await tester.pumpAndSettle();

    expect(find.text(sampleStrings.noImportedFlows), findsOneWidget);
    expect(
      find.textContaining(
        sampleStrings.noImportedFlowsHintBefore.trim(),
        findRichText: true,
      ),
      findsOneWidget,
    );
    expect(find.text('items flow'), findsNothing);
  });
}

void _automationFlowsPage_should_deleteAnUnavailableFlowWithoutARestart() {
  testWidgets('AutomationFlowsPage should delete an unavailable flow without '
      'a restart', (tester) async {
    final sample = await _pumpImported(tester);

    await tester.tap(find.byTooltip(sampleStrings.deleteImportedFlow));
    await tester.pumpAndSettle();
    await tester.tap(find.text(sampleStrings.delete));
    await settleWhile(tester, find.text('gone title'));

    expect(find.text('gone title'), findsNothing);
    expect(find.text('alpha title'), findsOneWidget);
    expect(sample.isRestartRequired.value, isFalse);
    expect(await _listFiles(tester, sample), ['alpha', 'beta']);
  });
}

Future<List<String>> _listFiles(WidgetTester tester, SamplePanel sample) async {
  final names = await tester.runAsync(() => sample.store.listImportedFlows());

  return names ?? const [];
}

void _automationFlowsPage_should_hideTheFilterWithoutAStateStore() {
  testWidgets('AutomationFlowsPage should hide the filter without a state '
      'store', (tester) async {
    await _pumpImported(tester, hasStateStore: false);

    expect(find.text(sampleStrings.allFilter), findsNothing);
    expect(find.text('items flow'), findsOneWidget);
    expect(find.text('IMPORTED'), findsNothing);
  });
}
