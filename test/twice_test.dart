// Uses dart:io, so it runs on the VM and not compiled to JavaScript.
@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:dynamic_localization/dynamic_localization.dart';
import 'package:test/test.dart';

import '../bin/check.dart';

/// What a key says that two entries of one map lead to.
const twice = 'Twice: a name with a dot and a group lead to the same key';

Localizer build({UpdateStore? store}) => Localizer(
  locale: 'de',
  messages: {
    'en': {
      'greeting': 'Hello {name}!',
      'cart': {'total': 'Total', 'tax': 'Tax'},
    },
    'de': {
      'greeting': 'Hallo {name}!',
      'cart': {'total': 'Summe', 'tax': 'Steuer'},
    },
  },
  store: store,
);

/// A store that counts how often it was asked to save.
class _CountingStore extends MemoryUpdateStore {
  int saves = 0;

  @override
  void save(SavedUpdates updates) {
    saves++;
    super.save(updates);
  }
}

Matcher throwsFormat(String message) => throwsA(
  isA<FormatException>().having((e) => e.message, 'message', message),
);

void main() {
  group('the constructor', () {
    Localizer of(Map<String, Object?> en) =>
        Localizer(locale: 'en', messages: {'en': en});

    test('throws for a dotted name and a group that make one key', () {
      expect(
        () => of({
          'cart.total': 'Total',
          'cart': {'total': 'Sum'},
        }),
        throwsFormat('en/cart.total: $twice'),
      );
    });

    test('whichever of the two comes first', () {
      expect(
        () => of({
          'cart': {'total': 'Sum'},
          'cart.total': 'Total',
        }),
        throwsFormat('en/cart.total: $twice'),
      );
    });

    test('also when both have the same text', () {
      expect(
        () => of({
          'cart.total': 'Total',
          'cart': {'total': 'Total'},
        }),
        throwsFormat('en/cart.total: $twice'),
      );
    });

    test('inside a group', () {
      expect(
        () => of({
          'shop': {
            'cart.total': 'Total',
            'cart': {'total': 'Sum'},
          },
        }),
        throwsFormat('en/shop.cart.total: $twice'),
      );
    });

    test('two groups whose names split the key at different dots', () {
      expect(
        () => of({
          'a': {'b.c': 'One'},
          'a.b': {'c': 'Two'},
        }),
        throwsFormat('en/a.b.c: $twice'),
      );
    });

    test('names the locale as it was given and the first key by name', () {
      expect(
        () => Localizer(
          locale: 'en',
          messages: {
            'en': {'ok': 'Fine'},
            'de_AT': {
              'z.z': '1',
              'z': {'z': '2'},
              'b.b': '1',
              'b': {'b': '2'},
            },
          },
        ),
        throwsFormat('de_AT/b.b: $twice'),
      );
    });

    test('a dotted name next to a group is fine when the keys differ', () {
      final l10n = of({
        'cart.total': 'Total',
        'cart': {'tax': 'Tax'},
      });
      expect(l10n.t('cart.total'), 'Total');
      expect(l10n.t('cart.tax'), 'Tax');
    });

    test('the same key in two locales is not twice', () {
      final l10n = Localizer(
        locale: 'de',
        messages: {
          'en': {'cart.total': 'Total'},
          'de': {
            'cart': {'total': 'Summe'},
          },
        },
      );
      expect(l10n.t('cart.total'), 'Summe');
    });
  });

  group('update', () {
    test('rejects the key and keeps its old text', () {
      final l10n = build();
      final report = l10n.update('de', {
        'cart.total': 'Gesamt',
        'cart': {'total': 'Endsumme'},
      });
      expect(report.applied, isEmpty);
      expect(report.rejected, {'cart.total': twice});
      expect(l10n.t('cart.total'), 'Summe');
    });

    test('the other messages of the update still apply', () {
      final l10n = build();
      final report = l10n.update('de', {
        'cart': {'total': 'Endsumme', 'tax': 'MwSt.'},
        'cart.total': 'Gesamt',
        'greeting': 'Guten Tag {name}!',
      });
      expect(report.applied, unorderedEquals(['cart.tax', 'greeting']));
      expect(report.rejected, {'cart.total': twice});
      expect(l10n.t('cart.total'), 'Summe');
      expect(l10n.t('cart.tax'), 'MwSt.');
    });

    test('the version is not recorded', () {
      final l10n = build();
      final report = l10n.update('de', {
        'cart.total': 'Gesamt',
        'cart': {'total': 'Endsumme'},
        'greeting': 'Guten Tag {name}!',
      }, version: '7');
      expect(report.version, isNull);
      expect(l10n.versionOf('de'), isNull);
    });

    test('a key that is twice and also removed is not taken back', () {
      final l10n = build();
      l10n.update('de', {'cart.total': 'Gesamt'});
      final report = l10n.update(
        'de',
        {
          'cart.total': 'Endsumme',
          'cart': {'total': 'Betrag'},
        },
        removed: ['cart.total'],
      );
      expect(report.removed, isEmpty);
      expect(report.rejected.keys, ['cart.total']);
      expect(l10n.t('cart.total'), 'Gesamt');
    });

    test('nothing is announced or saved when it is the only key', () async {
      final store = _CountingStore();
      final l10n = build(store: store);
      var events = 0;
      final subscription = l10n.changes.listen((_) => events++);
      l10n.update('de', {
        'cart.total': 'Gesamt',
        'cart': {'total': 'Endsumme'},
      });
      await Future<void>.delayed(Duration.zero);
      expect(events, 0);
      expect(store.saves, 0);
      await subscription.cancel();
      await l10n.dispose();
    });

    test('a later update with the key once applies', () {
      final l10n = build();
      l10n.update('de', {
        'cart.total': 'Gesamt',
        'cart': {'total': 'Endsumme'},
      });
      final report = l10n.update('de', {
        'cart': {'total': 'Endsumme'},
      });
      expect(report.applied, ['cart.total']);
      expect(l10n.t('cart.total'), 'Endsumme');
    });
  });

  group('the command', () {
    late Directory directory;
    late StringBuffer out;
    late StringBuffer err;

    setUp(() {
      directory = Directory.systemTemp.createTempSync('dynamic_localization_');
      out = StringBuffer();
      err = StringBuffer();
      File('${directory.path}/en.json').writeAsStringSync(
        jsonEncode({
          'greeting': 'Hello {name}!',
          'cart': {'total': 'Total'},
        }),
      );
    });

    tearDown(() => directory.deleteSync(recursive: true));

    void write(String name, Object? content) =>
        File('${directory.path}/$name').writeAsStringSync(jsonEncode(content));

    List<String> lines(StringBuffer sink) =>
        const LineSplitter().convert(sink.toString());

    test('does not check and names the file and the key', () {
      write('de.json', {
        'greeting': 'Hallo {name}!',
        'cart.total': 'Summe',
        'cart': {'total': 'Gesamt'},
      });
      expect(runCheck([directory.path], out: out, err: err), 2);
      expect(lines(err), ['Not checked:', 'de.json: cart.total: $twice']);
      expect(out.toString(), isEmpty);
    });

    test('lists every such key, next to a message that does not parse', () {
      write('de.json', {
        'greeting': 'Hallo {name',
        'cart.total': 'Summe',
        'cart': {'total': 'Gesamt'},
        'a': {'b.c': 'Eins'},
        'a.b': {'c': 'Zwei'},
      });
      expect(runCheck([directory.path], out: out, err: err), 2);
      expect(lines(err), hasLength(4));
      expect(
        lines(err),
        containsAll(['de.json: cart.total: $twice', 'de.json: a.b.c: $twice']),
      );
    });

    test('says what the constructor says', () {
      final de = {
        'cart.total': 'Summe',
        'cart': {'total': 'Gesamt'},
      };
      write('de.json', de);
      runCheck([directory.path], out: out, err: err);
      expect(
        () => Localizer(locale: 'de', messages: {'de': de}),
        throwsFormat(lines(err).last.replaceFirst('de.json: ', 'de/')),
      );
    });

    test('a dotted name without a second entry is checked as before', () {
      write('de.json', {'greeting': 'Hallo {name}!', 'cart.total': 'Summe'});
      expect(runCheck([directory.path], out: out, err: err), 0);
      expect(lines(out), ['Nothing found in de, en']);
    });
  });
}
