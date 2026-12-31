import 'package:dynamic_localization/dynamic_localization.dart';
import 'package:test/test.dart';

Localizer localizer(
  Map<String, Object?> de, {
  Map<String, Object?> en = const {
    'terms': 'Terms of use',
    'greeting': 'Hello {name}!',
    'cart': {'checkout': 'Check out'},
  },
  Map<String, Map<String, Object?>> more = const {},
}) => Localizer(locale: 'en', messages: {'en': en, 'de': de, ...more});

void main() {
  group('emptyMessages', () {
    test('lists an empty message, with the README sentence', () {
      final l10n = localizer({'terms': '', 'greeting': 'Hallo {name}!'});
      expect(l10n.emptyMessages('de'), {'terms': 'Empty, en has a text'});
    });

    test('says so when the message has spaces, tabs or line breaks alone', () {
      for (final blank in [' ', '   ', '\t', '\n', ' \r\n\t ', '\u00a0']) {
        final l10n = localizer({'terms': blank});
        expect(l10n.emptyMessages('de'), {
          'terms': 'Only spaces, en has a text',
        }, reason: 'for ${blank.codeUnits}');
      }
    });

    test('a message with a text is not listed', () {
      final l10n = localizer({
        'terms': 'Nutzungsbedingungen',
        'greeting': ' Hallo {name}! ',
        'cart': {'checkout': '.'},
      });
      expect(l10n.emptyMessages('de'), isEmpty);
    });

    test('a nested key is listed with its dotted name', () {
      final l10n = localizer({
        'cart': {'checkout': ''},
      });
      expect(l10n.emptyMessages('de').keys, ['cart.checkout']);
    });

    test('is in the order of the messages of the locale', () {
      final l10n = localizer({
        'greeting': '',
        'cart': {'checkout': ' '},
        'terms': '',
      });
      expect(l10n.emptyMessages('de').keys, [
        'greeting',
        'cart.checkout',
        'terms',
      ]);
    });

    test('the reader does get the empty text, and the key is not missing', () {
      final l10n = localizer({'terms': ''});
      l10n.locale = 'de';
      expect(l10n.t('terms'), '');
      expect(l10n.has('terms'), isTrue);
      expect(l10n.missingKeys('de'), isNot(contains('terms')));
      expect(l10n.differingArguments('de'), isEmpty);
    });

    test('with arguments in the fallback text the key is in two lists', () {
      final l10n = localizer({'greeting': ''});
      expect(l10n.emptyMessages('de').keys, ['greeting']);
      expect(l10n.differingArguments('de').keys, ['greeting']);
    });

    test('a message that is empty in the fallback locale too is meant so', () {
      final l10n = localizer(
        {'suffix': '', 'prefix': ' ', 'unit': ''},
        en: {'suffix': '', 'prefix': '', 'unit': '  '},
      );
      expect(l10n.emptyMessages('de'), isEmpty);
    });

    test('a text where the fallback locale has none is not listed', () {
      final l10n = localizer({'suffix': 'Uhr'}, en: {'suffix': ''});
      expect(l10n.emptyMessages('de'), isEmpty);
    });

    test('a key the fallback locale does not have is left to extraKeys', () {
      final l10n = localizer({'old': ''});
      expect(l10n.emptyMessages('de'), isEmpty);
      expect(l10n.extraKeys('de'), {'old'});
    });

    test('an argument or a block is a text, whatever it writes', () {
      final l10n = localizer(
        {
          'a': '{name}',
          'b': '{n, plural, other{}}',
          'c': '{g, select, other{ }}',
          'd': '{n, number}',
        },
        en: {
          'a': 'Hello {name}',
          'b': '{n, plural, one{# file} other{# files}}',
          'c': '{g, select, female{She} other{They}}',
          'd': 'Total {n, number}',
        },
      );
      expect(l10n.emptyMessages('de'), isEmpty);
    });

    test('a quoted brace and a doubled apostrophe are a text', () {
      final l10n = localizer(
        {'a': "'{'", 'b': "''", 'c': "'"},
        en: {'a': 'A', 'b': 'B', 'c': 'C'},
      );
      expect(l10n.emptyMessages('de'), isEmpty);
    });

    test('the fallback locale has nothing to report', () {
      final l10n = localizer({}, en: {'terms': '', 'other': ' '});
      expect(l10n.emptyMessages('en'), isEmpty);
    });

    test('a locale without messages, or one nobody knows, has nothing', () {
      final l10n = localizer({});
      expect(l10n.emptyMessages('de'), isEmpty);
      expect(l10n.emptyMessages('fr'), isEmpty);
      expect(l10n.emptyMessages(''), isEmpty);
    });

    test('the locale is taken as t takes it', () {
      final l10n = localizer({'terms': ''});
      expect(l10n.emptyMessages('DE').keys, ['terms']);
      expect(
        localizer(
          {},
          more: {
            'de_AT': {'terms': ''},
          },
        ).emptyMessages('de-at').keys,
        ['terms'],
      );
    });

    test('parents are not looked at', () {
      final l10n = localizer(
        {'terms': ''},
        more: {
          'de-AT': {'greeting': ' '},
        },
      );
      expect(l10n.emptyMessages('de').keys, ['terms']);
      expect(l10n.emptyMessages('de-AT').keys, ['greeting']);
    });

    test(
      'a regional text over an empty parent is not listed for the region',
      () {
        final l10n = localizer(
          {'terms': ''},
          more: {
            'de-AT': {'terms': 'AGB'},
          },
        );
        expect(l10n.emptyMessages('de-AT'), isEmpty);
        l10n.locale = 'de-AT';
        expect(l10n.t('terms'), 'AGB');
      },
    );

    test('another fallback locale is the one that is asked and named', () {
      final l10n = Localizer(
        locale: 'de',
        fallbackLocale: 'de',
        messages: {
          'de': {'terms': 'Nutzungsbedingungen'},
          'en': {'terms': ''},
        },
      );
      expect(l10n.emptyMessages('en'), {'terms': 'Empty, de has a text'});
      expect(l10n.emptyMessages('de'), isEmpty);
    });

    test('an update can bring an empty message, and a text takes it away', () {
      final l10n = localizer({'terms': 'Nutzungsbedingungen'});
      expect(l10n.emptyMessages('de'), isEmpty);
      final report = l10n.update('de', {'terms': ''});
      expect(report.hasRejections, isFalse);
      expect(l10n.emptyMessages('de').keys, ['terms']);
      l10n.update('de', {'terms': 'AGB'});
      expect(l10n.emptyMessages('de'), isEmpty);
    });

    test('a revert takes a downloaded empty message away again', () {
      final l10n = localizer({'terms': 'Nutzungsbedingungen'});
      l10n.update('de', {'terms': '  '});
      expect(l10n.emptyMessages('de'), {'terms': 'Only spaces, en has a text'});
      l10n.revert('de');
      expect(l10n.emptyMessages('de'), isEmpty);
    });

    test('an update of the fallback locale changes what is asked', () {
      final l10n = localizer({'suffix': ''}, en: {'suffix': ''});
      expect(l10n.emptyMessages('de'), isEmpty);
      l10n.update('en', {'suffix': "o'clock"});
      expect(l10n.emptyMessages('de').keys, ['suffix']);
    });

    test('calls nothing the app passed in', () {
      var calls = 0;
      final l10n = Localizer(
        locale: 'en',
        messages: {
          'en': {'terms': 'Terms', 'n': '{n, plural, other{#}}'},
          'de': {'terms': '', 'n': '{n, plural, other{#}}'},
        },
        onMissing: (_, _) => calls++,
        formatNumber: (_, _) => '${calls++}',
        pluralRules: {'de': (_) => '${calls++}'},
      );
      expect(l10n.emptyMessages('de').keys, ['terms']);
      expect(calls, 0);
    });

    test('the answer is a list of its own', () {
      final l10n = localizer({'terms': ''});
      final first = l10n.emptyMessages('de')..clear();
      expect(first, isEmpty);
      expect(l10n.emptyMessages('de').keys, ['terms']);
    });
  });

  group('check() with emptyMessage', () {
    test('finds the empty message, after the other checks of the locale', () {
      final l10n = localizer({'terms': '', 'greeting': 'Hallo {nmae}!'});
      final report = l10n.check(without: {Check.missingKey});
      expect(report.findings, const [
        Finding(
          locale: 'de',
          key: 'greeting',
          check: Check.differingArguments,
          sentence: 'Arguments {nmae} differ from {name} in en',
        ),
        Finding(
          locale: 'de',
          key: 'terms',
          check: Check.emptyMessage,
          sentence: 'Empty, en has a text',
        ),
      ]);
      expect('${report.findings.last}', 'de/terms: Empty, en has a text');
    });

    test('of(Check.emptyMessage) has what the method has', () {
      final l10n = localizer({
        'terms': ' ',
        'cart': {'checkout': ''},
      });
      expect({
        for (final f in l10n.check().of(Check.emptyMessage)) f.key: f.sentence,
      }, l10n.emptyMessages('de'));
    });

    test('without: leaves it out, only: asks it alone', () {
      final l10n = localizer({'terms': ''});
      expect(
        l10n.check(without: {Check.emptyMessage}).of(Check.emptyMessage),
        isEmpty,
      );
      final alone = l10n.check(only: {Check.emptyMessage});
      expect(alone.findings, hasLength(1));
      expect(alone.findings.single.check, Check.emptyMessage);
    });

    test('is the last of seven checks', () {
      expect(Check.values, hasLength(7));
      expect(Check.values.last, Check.emptyMessage);
    });
  });
}
