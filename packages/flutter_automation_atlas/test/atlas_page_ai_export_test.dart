import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_automation_atlas/flutter_automation_atlas.dart';
import 'package:flutter_automation_atlas/src/atlas_page_renderer.dart';
import 'package:flutter_automation_atlas/src/atlas_snapshot_store.dart';

import 'test_utils/create_atlas_snapshot.dart';
import 'test_utils/headless_chrome.dart';
import 'test_utils/test_atlas_root.dart';

const _flow = 'catalog_flow';
const _variant = 'openItem';
const _pubspec = '''
name: sample
flutter_automation:
  defaultLocale: uk
  atlas:
    maxBundleBytes: 15728640
    maxBundleImages: 500
    editions:
      lite: [flowStages, screenDescriptions]
''';
const _tapEvent = {
  'kind': 'analytics',
  'target': 'console',
  'name': 'item_tap',
  'parameters': {'item_id': 7},
};
const _openEvent = {
  'kind': 'analytics',
  'target': 'console',
  'name': 'screen_opened',
  'parameters': {'screen_name': 'details-route'},
};
const _request = {'kind': 'request', 'path': '/items/7', 'status': 200};
const _eventRow = {
  'name': 'item_tap',
  'status': 'onFrames',
  'usages': ['lib/items/items_view.dart:12'],
  'stages': {
    '$_flow/$_variant': [0],
  },
};
const _waitForPage = '''
new Promise((resolve) => {
  const check = () => document.querySelector('.flow-tab-title')
    ? resolve(true) : setTimeout(check, 50);
  check();
})
''';
const _readExport = '''
(async () => {
  let blob = null;
  const create = URL.createObjectURL;
  URL.createObjectURL = (value) => { blob = value; return create.call(URL, value); };
  document.querySelector('[data-export=ai]').click();
  await new Promise((resolve) => setTimeout(resolve, 100));
  URL.createObjectURL = create;
  return blob.text();
})()
''';

void main() {
  group('Atlas Page AI Export Tests', () {
    _atlasPage_should_exportTheScenariosWithoutRequests();
    _atlasPage_should_offerNoAiExportWithoutJournalRecords();
  });
}

void _atlasPage_should_exportTheScenariosWithoutRequests() {
  test('AtlasPage should export the scenarios without requests', () async {
    await _withPage((chrome) async {
      final export =
          jsonDecode(await chrome.evaluate(_readExport) as String) as Map;

      expect(export['about'], isNotEmpty);
      expect(export['tables'], {
        'events': [
          {
            for (final MapEntry(:key, :value) in _eventRow.entries)
              if (key != 'stages') key: value,
          },
        ],
      });

      final scenario = (export['scenarios'] as List).single as Map;

      expect(scenario['flow'], _flow);
      expect(scenario['scenario'], _variant);
      expect(scenario['steps'], [
        {
          'screen': 'items-route',
          'action': 'tap',
          'actionTitle': 'open',
          'element': 'items.button.open',
          'afterAction': [_tapEvent],
        },
        {
          'screen': 'details-route',
          'onScreenOpen': [_openEvent],
        },
      ]);
    });
  }, skip: _resolveSkip());
}

void _atlasPage_should_offerNoAiExportWithoutJournalRecords() {
  test('AtlasPage should offer no AI export without journal records', () async {
    await _withPage(edition: AtlasEdition.liteName, (chrome) async {
      expect(
        await chrome.evaluate("document.querySelectorAll('.navlist').length"),
        greaterThan(0),
      );
      expect(
        await chrome.evaluate(
          "document.querySelectorAll('[data-export=ai]').length",
        ),
        0,
      );
    });
  }, skip: _resolveSkip());
}

Object _resolveSkip() {
  return tryFindChrome() == null ? 'Chrome is not installed' : false;
}

AtlasTable _createTable(String id, String journalKind) {
  return AtlasTable(
    id: id,
    title: const {'en': 'Records', 'uk': 'Записи'},
    columns: const [
      AtlasTableColumn(key: 'name', title: {'en': 'Name', 'uk': 'Назва'}),
    ],
    rows: const [_eventRow],
    journalKind: journalKind,
  );
}

Future<void> _withPage(
  Future<void> Function(HeadlessChrome chrome) body, {
  String edition = AtlasEdition.fullName,
}) {
  return TestAtlasRoot.run((root) async {
    _writeCatalogue(root);
    root.project.tablesToReturn.addAll([
      _createTable('events', 'analytics'),
      _createTable('requests', 'request'),
    ]);

    await AtlasPageRenderer(
      root.paths,
    ).render(edition: root.paths.pageConfig.resolveEdition(edition));

    final chrome = await HeadlessChrome.open(
      tryFindChrome() ?? '',
      File(root.paths.pagePath).uri,
    );

    try {
      await chrome.evaluate(_waitForPage);
      await body(chrome);
    } finally {
      await chrome.close();
    }
  });
}

void _writeCatalogue(TestAtlasRoot root) {
  root
    ..writeSource('pubspec.yaml', _pubspec)
    ..writePublishedVariants({
      _flow: [_variant],
    })
    ..writeTranslations('uk', const {})
    ..writeTranslations('en', const {})
    ..writeFlow(_flow, {
      'variants': {
        _variant: {
          'items': [
            {
              'action': 'tap',
              'label': 'open',
              'finder': {'by': 'valueKey', 'value': 'items.button.open'},
            },
          ],
        },
      },
    });

  AtlasSnapshotStore(root.paths)
    ..write(_createSnapshot('uk'))
    ..write(_createSnapshot('en'));
}

AtlasSnapshot _createSnapshot(String locale) {
  return createAtlasSnapshot(
    flow: _flow,
    variant: _variant,
    locale: locale,
    stages: const [
      AtlasStage(
        label: 'open',
        action: 'tap',
        journal: [_tapEvent, _request, _openEvent],
        ok: true,
        target: {'by': 'valueKey', 'value': 'items.button.open'},
        block: null,
        targetRect: null,
        screen: 'items-route',
        designScreen: null,
        shot: null,
        error: null,
      ),
    ],
    end: const AtlasEnd(
      screen: 'details-route',
      designScreen: null,
      shot: null,
    ),
  );
}
