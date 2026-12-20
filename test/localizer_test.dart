import 'package:dynamic_localization/dynamic_localization.dart';
import 'package:test/test.dart';

Localizer build({
  String locale = 'de-AT',
  void Function(String, String)? onMissing,
}) => Localizer(
  locale: locale,
  onMissing: onMissing,
  messages: {
    'en': {
      'greeting': 'Hello {name}!',
      'cart': {
        'items': '{count, plural, one{# item} other{# items}}',
        'checkout': 'Check out',
      },
    },
    'de': {
      'greeting': 'Hallo {name}!',
      'cart': {'items': '{count, plural, one{# Artikel} other{# Artikel}}'},
    },
    'de-AT': {'greeting': 'Servus {name}!'},
  },
);

void main() {
  group('lookup', () {
    test('goes from the region to the language to the fallback locale', () {
      final l10n = build();
      expect(l10n.t('greeting', args: {'name': 'Mia'}), 'Servus Mia!');
      expect(l10n.t('cart.items', args: {'count': 2}), '2 Artikel');
      expect(l10n.t('cart.checkout'), 'Check out');
    });

    test('accepts de_AT and DE-at for the same locale', () {
      expect(build(locale: 'de_AT').locale, 'de-at');
      expect(
        build(locale: 'DE-at').t('greeting', args: {'name': 'Mia'}),
        'Servus Mia!',
      );
    });

    test('an unknown locale uses the fallback locale', () {
      expect(build(locale: 'ja').t('cart.checkout'), 'Check out');
    });

    test('a key that is nowhere is returned and reported', () {
      final missing = <String>[];
      final l10n = build(
        onMissing: (key, locale) => missing.add('$key@$locale'),
      );
      expect(l10n.t('nope'), 'nope');
      expect(l10n.has('nope'), isFalse);
      expect(l10n.has('cart.checkout'), isTrue);
      expect(missing, ['nope@de-at']);
    });

    test('uses the plural rule of the locale the message came from', () {
      final l10n = Localizer(
        locale: 'pl',
        messages: {
          'en': {'files': '{n, plural, one{# file} other{# files}}'},
          'pl': {
            'files':
                '{n, plural, one{# plik} few{# pliki} many{# plików} other{# pliku}}',
          },
        },
      );
      expect(l10n.t('files', args: {'n': 3}), '3 pliki');
      expect(l10n.t('files', args: {'n': 5}), '5 plików');
      l10n.locale = 'en';
      expect(l10n.t('files', args: {'n': 5}), '5 files');
    });

    test('takes a plural rule for a language that is not built in', () {
      final l10n = Localizer(
        locale: 'xx',
        pluralRules: {'xx': (n) => n == 2 ? 'two' : 'other'},
        messages: {
          'xx': {'n': '{n, plural, two{pair} other{#}}'},
        },
      );
      expect(l10n.t('n', args: {'n': 2}), 'pair');
    });
  });

  group('constructor', () {
    test('a shipped message that does not parse names its locale and key', () {
      expect(
        () => Localizer(
          locale: 'en',
          messages: {
            'en': {
              'cart': {'total': 'Total {amount'},
            },
          },
        ),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            startsWith('en/cart.total: '),
          ),
        ),
      );
    });

    test('a value that is not text or a group is refused', () {
      expect(
        () => Localizer(
          locale: 'en',
          messages: {
            'en': {'count': 3},
          },
        ),
        throwsFormatException,
      );
    });
  });

  group('update', () {
    test('replaces and adds messages', () {
      final l10n = build();
      final report = l10n.update('de', {
        'cart': {'checkout': 'Zur Kasse'},
        'greeting': 'Guten Tag {name}!',
      });
      expect(report.applied, unorderedEquals(['cart.checkout', 'greeting']));
      expect(report.hasRejections, isFalse);
      expect(l10n.t('cart.checkout'), 'Zur Kasse');
      // de-AT still has its own greeting.
      expect(l10n.t('greeting', args: {'name': 'Mia'}), 'Servus Mia!');
    });

    test('rejects a message that does not parse and keeps the old text', () {
      final l10n = build(locale: 'de');
      final report = l10n.update('de', {'greeting': 'Hallo {name'});
      expect(report.applied, isEmpty);
      expect(report.rejected.keys, ['greeting']);
      expect(l10n.t('greeting', args: {'name': 'Mia'}), 'Hallo Mia!');
    });

    test(
      'rejects a message whose arguments differ from the fallback locale',
      () {
        final l10n = build(locale: 'de');
        final report = l10n.update('de', {
          'greeting': 'Hallo {vorname}!',
          'cart': {'checkout': 'Zur Kasse'},
        });
        expect(report.applied, ['cart.checkout']);
        expect(
          report.rejected['greeting'],
          'Arguments {vorname} differ from {name} in en',
        );
        expect(l10n.t('greeting', args: {'name': 'Mia'}), 'Hallo Mia!');
      },
    );

    test('accepts a key the fallback locale does not have', () {
      final l10n = build(locale: 'de');
      expect(l10n.update('de', {'new': 'Neu: {x}'}).applied, ['new']);
      expect(l10n.t('new', args: {'x': 1}), 'Neu: 1');
    });

    test('the fallback locale itself may change its arguments', () {
      final l10n = build(locale: 'en');
      expect(l10n.update('en', {'greeting': 'Hi!'}).applied, ['greeting']);
      expect(l10n.t('greeting'), 'Hi!');
    });

    test('can add a locale that was not shipped', () {
      final l10n = build(locale: 'fr');
      l10n.update('fr', {'greeting': 'Bonjour {name} !'});
      expect(l10n.t('greeting', args: {'name': 'Mia'}), 'Bonjour Mia !');
    });

    test('a malformed tree rejects the whole update', () {
      final l10n = build();
      final report = l10n.update('de', {
        'greeting': 'Guten Tag {name}!',
        'count': 3,
      });
      expect(report.applied, isEmpty);
      expect(report.rejected.keys, ['*']);
      expect(l10n.t('greeting', args: {'name': 'Mia'}), 'Servus Mia!');
    });
  });

  group('changes', () {
    test(
      'fires for a new locale and for an applied update, not otherwise',
      () async {
        final l10n = build();
        var events = 0;
        final subscription = l10n.changes.listen((_) => events++);

        l10n.locale = 'de-AT'; // same locale
        l10n.update('de', {'greeting': 'Hallo {name'}); // rejected
        await Future<void>.delayed(Duration.zero);
        expect(events, 0);

        l10n.locale = 'en';
        l10n.update('de', {'cart.checkout': 'Zur Kasse'});
        await Future<void>.delayed(Duration.zero);
        expect(events, 2);

        await subscription.cancel();
        await l10n.dispose();
      },
    );
  });

  test('missingKeys lists what a locale still takes from the fallback', () {
    final l10n = build();
    expect(l10n.missingKeys('de-AT'), {'cart.checkout'});
    expect(l10n.missingKeys('en'), isEmpty);
    expect(l10n.missingKeys('fr'), {'greeting', 'cart.items', 'cart.checkout'});
  });
}
