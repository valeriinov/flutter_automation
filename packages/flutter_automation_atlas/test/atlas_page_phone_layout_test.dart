import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_automation_atlas/src/atlas_page_renderer.dart';
import 'package:flutter_automation_atlas/src/atlas_snapshot.dart';
import 'package:flutter_automation_atlas/src/atlas_snapshot_store.dart';

import 'test_utils/create_atlas_snapshot.dart';
import 'test_utils/headless_chrome.dart';
import 'test_utils/test_atlas_root.dart';

const _flow = 'shelf_flow';
const _variant = 'openItem';
const _shortCaption = 'Open';
const _longCaption = 'Open the settings of the notifications of the shelf';
const _stepCount = 3;
const _surface = 'rgb(255, 255, 255)';
const _shot =
    '1111111111111111111111111111111111111111111111111111111111111111';
// A PNG of one transparent pixel: the page replaces a shot it cannot decode
// with a placeholder.
final _shotBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA'
  '60e6kgAAAABJRU5ErkJggg==',
);
const _pubspec = '''
name: sample
flutter_automation:
  defaultLocale: uk
  atlas:
    maxBundleBytes: 15728640
    maxBundleImages: 500
''';
const _waitForPage = '''
new Promise((resolve) => {
  const check = () => document.querySelector('.m-steps button')
    ? resolve(true) : setTimeout(check, 50);
  check();
})
''';

void main() {
  group('Atlas Page Phone Layout Tests', () {
    _atlasPage_should_keepTheViewerArrowsInPlaceOnAPhone();
    _atlasPage_should_keepTheViewerArrowsInPlaceInTheDockedViewer();
    _atlasPage_should_endWithTheFooterOnAShortPage();
    _atlasPage_should_endWithTheFooterOnALongPage();
  });
}

void _atlasPage_should_keepTheViewerArrowsInPlaceOnAPhone() {
  test('AtlasPage should keep the viewer arrows in place on a phone', () async {
    await _withPage(width: 393, height: 852, (chrome) async {
      final steps = await _readSteps(chrome, host: '#viewer');

      _expectTheSameArrows(steps);
    });
  }, skip: _resolveSkip());
}

void _atlasPage_should_keepTheViewerArrowsInPlaceInTheDockedViewer() {
  test(
    'AtlasPage should keep the viewer arrows in place in the docked viewer',
    () async {
      await _withPage(width: 768, height: 1024, (chrome) async {
        final steps = await _readSteps(chrome, host: '.m-detail');

        _expectTheSameArrows(steps);
      });
    },
    skip: _resolveSkip(),
  );
}

void _atlasPage_should_endWithTheFooterOnAShortPage() {
  test('AtlasPage should end with the footer on a short page', () async {
    await _withPage(width: 393, height: 4000, (chrome) async {
      final bottom = await _readBottom(chrome);

      expect(bottom, _footerBottom);
    });
  }, skip: _resolveSkip());
}

void _atlasPage_should_endWithTheFooterOnALongPage() {
  test('AtlasPage should end with the footer on a long page', () async {
    await _withPage(width: 393, height: 400, (chrome) async {
      final bottom = await _readBottom(chrome);

      expect(bottom, _footerBottom);
    });
  }, skip: _resolveSkip());
}

const _footerBottom = {
  'footer': _surface,
  'body': _surface,
  'canvas': _surface,
  'gapUnderFooter': 0,
};

Object _resolveSkip() {
  return tryFindChrome() == null ? 'Chrome is not installed' : false;
}

void _expectTheSameArrows(List<Object?> steps) {
  expect(steps, hasLength(_stepCount));
  expect(steps.map((step) => (step as Map)['caption']), [
    _shortCaption,
    _longCaption,
    null,
  ]);
  expect(
    steps.map((step) => (step as Map)['arrows']),
    everyElement((steps.first as Map)['arrows']),
  );
}

/// Returns the caption of each step and the centres of its arrows, measured
/// from the top left corner of the phone frame and from the left edge of the
/// page.
Future<List<Object?>> _readSteps(
  HeadlessChrome chrome, {
  required String host,
}) async {
  final steps = await chrome.evaluate('''
(async () => {
  document.getElementById('lang-en').click();
  document.querySelector('.m-steps button').click();
  const find = (selector) => document.querySelector('$host ' + selector);
  const steps = [];
  for (let index = 0; index < $_stepCount; index++) {
    document.querySelectorAll('$host .v-seg')[index].click();
    await new Promise((resolve) => setTimeout(resolve, 100));
    const frame = find('.v-shot').getBoundingClientRect();
    const arrows = [...document.querySelectorAll('$host .v-nav')].map((nav) => {
      const box = nav.getBoundingClientRect();
      return {
        page: Math.round(box.left + box.width / 2),
        x: Math.round(box.left + box.width / 2 - frame.left),
        y: Math.round(box.top + box.height / 2 - frame.top),
      };
    });
    steps.push({ caption: find('.v-callout')?.innerText ?? null, arrows });
  }
  return steps;
})()
''');

  return steps as List<Object?>;
}

Future<Object?> _readBottom(HeadlessChrome chrome) {
  return chrome.evaluate('''
(() => {
  const footer = document.querySelector('footer');
  const color = (node) => getComputedStyle(node).backgroundColor;
  return {
    footer: color(footer),
    body: color(document.body),
    canvas: color(document.documentElement),
    gapUnderFooter: Math.round(document.body.getBoundingClientRect().bottom
      - footer.getBoundingClientRect().bottom),
  };
})()
''');
}

Future<void> _withPage(
  Future<void> Function(HeadlessChrome chrome) body, {
  required int width,
  required int height,
}) {
  return TestAtlasRoot.run((root) async {
    _writeCatalogue(root);

    await AtlasPageRenderer(root.paths, sourceLabel: '1.0.0').render();

    final chrome = await HeadlessChrome.open(
      tryFindChrome() ?? '',
      File(root.paths.pagePath).uri,
    );

    try {
      await chrome.resize(width: width, height: height);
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
    ..writeShot(_shot, _shotBytes)
    ..writeTranslations('uk', const {})
    ..writeTranslations('en', const {})
    ..writePublishedVariants({
      _flow: [_variant],
    })
    ..writeFlow(_flow, {
      'title': {'en': 'Browse the shelf', 'uk': 'Переглянути полицю'},
      'variants': {
        _variant: {
          'title': {'en': 'Open an item', 'uk': 'Відкрити товар'},
          'items': [
            for (final caption in [_shortCaption, _longCaption])
              {
                'action': 'tap',
                'label': caption,
                'finder': {'by': 'valueKey', 'value': 'items.button.open'},
              },
          ],
        },
      },
    });

  AtlasSnapshotStore(root.paths).write(
    createAtlasSnapshot(
      flow: _flow,
      variant: _variant,
      locale: 'uk',
      stages: [_createStage(_shortCaption), _createStage(_longCaption)],
      end: const AtlasEnd(
        screen: 'items-route',
        designScreen: null,
        shot: _shot,
      ),
    ),
  );
}

AtlasStage _createStage(String label) {
  return AtlasStage(
    label: label,
    action: 'tap',
    journal: const [],
    ok: true,
    target: const {'by': 'valueKey', 'value': 'items.button.open'},
    block: null,
    targetRect: null,
    screen: 'items-route',
    designScreen: null,
    shot: _shot,
    error: null,
  );
}
