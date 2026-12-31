import 'package:dynamic_localization/dynamic_localization.dart';
import 'package:test/test.dart';

/// The files of `checks()` in the example: one slip for each check.
const Map<String, Map<String, Object?>> shipped = {
  'en': {
    'greeting': 'Hello {name}!',
    'cart': {'checkout': 'Check out'},
    'files': '{count, plural, one{# file} other{# files}}',
    'reply':
        '{gender, select, female{She replied} male{He replied} '
        'other{They replied}}',
    'inbox': '{count, plural, one{# message} other{# messages}}',
  },
  'de': {
    'greeting': 'Hallo {nmae}!',
    'cart': {'pay': 'Zur Kasse'},
    'files': '{count, plural, one{# Datei} other{# Dateien}}',
    'reply':
        '{gender, select, weiblich{Sie hat geantwortet} '
        'male{Er hat geantwortet} other{Antwort erhalten}}',
    'inbox': '{count, plural, One{# Nachricht} other{# Nachrichten}}',
  },
  'pl': {'files': '{count, plural, one{# plik} other{# pliki}}'},
};

const Map<String, Object?> germanFixed = {
  'greeting': 'Hallo {name}!',
  'cart': {'checkout': 'Zur Kasse'},
  'files': '{count, plural, one{# Datei} other{# Dateien}}',
  'reply':
      '{gender, select, female{Sie hat geantwortet} '
      'male{Er hat geantwortet} other{Antwort erhalten}}',
  'inbox': '{count, plural, one{# Nachricht} other{# Nachrichten}}',
};

Finding finding(String locale, String key, Check check, String sentence) =>
    Finding(locale: locale, key: key, check: check, sentence: sentence);

void main() {
  late Localizer l10n;

  setUp(() => l10n = Localizer(locale: 'en', messages: shipped));

  group('check', () {
    test('lists every slip of every locale, in order', () {
      final report = l10n.check();
      expect(report.locales, ['de', 'en', 'pl']);
      expect(report.isClean, isFalse);
      expect(report.findings, [
        finding(
          'de',
          'cart.checkout',
          Check.missingKey,
          'No message, shown in en',
        ),
        finding('de', 'cart.pay', Check.extraKey, 'Not a key of en'),
        finding(
          'de',
          'greeting',
          Check.differingArguments,
          'Arguments {nmae} differ from {name} in en',
        ),
        finding(
          'de',
          'inbox',
          Check.missingPluralCase,
          'plural of {count} has no case for one (1)',
        ),
        finding(
          'de',
          'inbox',
          Check.unreachablePluralCase,
          'plural of {count} has the case One that no number reaches',
        ),
        finding(
          'de',
          'reply',
          Check.unknownSelectCase,
          'select of {gender} has the case weiblich that en does not have '
              '(en has female, male)',
        ),
        finding('pl', 'greeting', Check.missingKey, 'No message, shown in en'),
        finding(
          'pl',
          'cart.checkout',
          Check.missingKey,
          'No message, shown in en',
        ),
        finding('pl', 'reply', Check.missingKey, 'No message, shown in en'),
        finding('pl', 'inbox', Check.missingKey, 'No message, shown in en'),
        finding(
          'pl',
          'files',
          Check.missingPluralCase,
          'plural of {count} has no case for few (2), many (0)',
        ),
      ]);
    });

    test('has what the seven methods have, for every locale', () {
      final report = l10n.check();
      for (final locale in l10n.locales) {
        final mine = report.forLocale(locale);
        Map<String, String> of(Check check) => {
          for (final f in mine)
            if (f.check == check) f.key: f.sentence,
        };
        expect(of(Check.missingKey).keys, l10n.missingKeys(locale));
        expect(of(Check.extraKey).keys, l10n.extraKeys(locale));
        expect(of(Check.differingArguments), l10n.differingArguments(locale));
        expect(of(Check.missingPluralCase), l10n.missingPluralCases(locale));
        expect(
          of(Check.unreachablePluralCase),
          l10n.unreachablePluralCases(locale),
        );
        expect(of(Check.unknownSelectCase), l10n.unknownSelectCases(locale));
        expect(of(Check.emptyMessage), l10n.emptyMessages(locale));
      }
    });

    test('is clean for files without a slip', () {
      final report = Localizer(
        locale: 'en',
        messages: {'en': shipped['en']!, 'de': germanFixed},
      ).check();
      expect(report.findings, isEmpty);
      expect(report.isClean, isTrue);
      expect(report.locales, ['de', 'en']);
      expect('$report', 'Nothing found in de, en');
    });

    test('is clean and names no locale without messages', () {
      final report = Localizer(locale: 'en').check();
      expect(report.isClean, isTrue);
      expect(report.locales, isEmpty);
      expect('$report', 'Nothing found in no locale');
    });

    test('the fallback locale is asked the two checks that need no other', () {
      final report = Localizer(
        locale: 'en',
        messages: {
          'en': {
            'files': '{count, plural, other{# files}}',
            'inbox': '{count, plural, on{# message} other{# messages}}',
          },
        },
      ).check();
      expect(report.findings, [
        finding(
          'en',
          'files',
          Check.missingPluralCase,
          'plural of {count} has no case for one (1)',
        ),
        finding(
          'en',
          'inbox',
          Check.missingPluralCase,
          'plural of {count} has no case for one (1)',
        ),
        finding(
          'en',
          'inbox',
          Check.unreachablePluralCase,
          'plural of {count} has the case on that no number reaches',
        ),
      ]);
    });

    test('names another fallback locale in its sentences', () {
      final report = Localizer(
        locale: 'de',
        fallbackLocale: 'de',
        messages: {
          'de': {'hello': 'Hallo', 'bye': 'Tschüss'},
          'en': {'hello': 'Hello', 'later': 'See you'},
        },
      ).check();
      expect(report.findings, [
        finding('en', 'bye', Check.missingKey, 'No message, shown in de'),
        finding('en', 'later', Check.extraKey, 'Not a key of de'),
      ]);
    });

    test('a regional locale is missing only what its parent lacks too', () {
      final report = Localizer(
        locale: 'en',
        messages: {
          'en': {'hello': 'Hello', 'bye': 'Bye', 'bag': 'Bag'},
          'de': {'hello': 'Hallo', 'bag': 'Tüte'},
          'de_AT': {'bag': 'Sackerl', 'servus': 'Servus'},
        },
      ).check();
      expect(report.locales, ['de', 'de-at', 'en']);
      expect(report.findings, [
        finding('de', 'bye', Check.missingKey, 'No message, shown in en'),
        finding('de-at', 'bye', Check.missingKey, 'No message, shown in en'),
        finding('de-at', 'servus', Check.extraKey, 'Not a key of en'),
      ]);
      expect(report.forLocale('de_AT'), hasLength(2));
      expect(report.forLocale('DE-at'), report.forLocale('de-at'));
      expect(report.forLocale('fr'), isEmpty);
    });

    test('only: asks the named checks and no other', () {
      final report = l10n.check(
        only: {Check.differingArguments, Check.unknownSelectCase},
      );
      expect([for (final f in report.findings) f.key], ['greeting', 'reply']);
      expect(report.locales, ['de', 'en', 'pl']);
      for (final check in Check.values) {
        final alone = l10n.check(only: {check});
        expect(alone.findings, l10n.check().of(check), reason: '$check');
        expect(alone.findings.every((f) => f.check == check), isTrue);
      }
      expect(l10n.check(only: {}).isClean, isTrue);
    });

    test('without missingKey a half translated locale is clean', () {
      final half = Localizer(
        locale: 'en',
        messages: {
          'en': shipped['en']!,
          'de': {'greeting': 'Hallo {name}!'},
        },
      );
      expect(half.check().of(Check.missingKey), hasLength(4));
      expect(half.check(without: {Check.missingKey}).isClean, isTrue);
      final all = Check.values.toSet()..remove(Check.missingKey);
      expect(half.check(only: all).isClean, isTrue);
    });

    test('without: leaves the named checks out and asks every other', () {
      final whole = l10n.check();
      for (final check in Check.values) {
        final rest = l10n.check(without: {check});
        expect(rest.of(check), isEmpty, reason: '$check');
        expect(rest.findings, [
          for (final finding in whole.findings)
            if (finding.check != check) finding,
        ], reason: '$check');
        expect(rest.locales, whole.locales);
      }
      final two = l10n.check(
        without: {Check.missingKey, Check.missingPluralCase},
      );
      expect(
        [for (final f in two.findings) '${f.locale}/${f.key}'],
        ['de/cart.pay', 'de/greeting', 'de/inbox', 'de/reply'],
      );
    });

    test('without: nothing named is the whole report, all seven is none', () {
      expect(l10n.check(without: {}).findings, l10n.check().findings);
      final none = l10n.check(without: Check.values.toSet());
      expect(none.isClean, isTrue);
      expect(none.locales, ['de', 'en', 'pl']);
    });

    test('without: and only: together, a check named in both is left out', () {
      final report = l10n.check(
        only: {Check.extraKey, Check.differingArguments},
        without: {Check.extraKey},
      );
      expect(
        [for (final f in report.findings) f.check],
        [Check.differingArguments],
      );
      // A check that only: did not name is not brought in by without:.
      expect(
        l10n
            .check(only: {Check.extraKey}, without: {Check.missingKey})
            .findings,
        l10n.check(only: {Check.extraKey}).findings,
      );
      expect(
        l10n.check(only: {Check.extraKey}, without: {Check.extraKey}).isClean,
        isTrue,
      );
    });

    test('without: keeps numbers: for the checks that are asked', () {
      final french = Localizer(
        locale: 'en',
        messages: {
          'en': {'files': '{count, plural, one{# file} other{# files}}'},
          'fr': {'files': '{count, plural, one{# fichier} other{# fichiers}}'},
        },
      );
      expect(french.check(without: {Check.missingKey}).isClean, isTrue);
      final million = french.check(
        without: {Check.missingKey},
        numbers: [1000000],
      );
      expect(million.of(Check.missingPluralCase), hasLength(1));
      expect(
        french
            .check(without: {Check.missingPluralCase}, numbers: [1000000])
            .isClean,
        isTrue,
      );
    });

    test('without: does not change the set it is given', () {
      final out = {Check.missingKey};
      final only = {Check.missingKey, Check.extraKey};
      l10n.check(only: only, without: out);
      expect(out, {Check.missingKey});
      expect(only, {Check.missingKey, Check.extraKey});
    });

    test('numbers: reach the forms the default numbers do not', () {
      final french = Localizer(
        locale: 'en',
        messages: {
          'en': {'n': '{n, plural, one{# item} other{# items}}'},
          'fr': {'n': '{n, plural, one{# article} other{# articles}}'},
        },
      );
      expect(french.check().isClean, isTrue);
      expect(french.check(numbers: [1, 2, 1000000]).findings, [
        finding(
          'fr',
          'n',
          Check.missingPluralCase,
          'plural of {n} has no case for many (1000000)',
        ),
      ]);
      expect(
        french.check(numbers: [1000000]).findings,
        french.check(numbers: {1000000}).findings,
      );
    });

    test('uses the plural rules given to the constructor', () {
      final report = Localizer(
        locale: 'en',
        pluralRules: {'en': (n) => n == 2 ? 'two' : 'other'},
        messages: {
          'en': {'n': '{n, plural, one{# item} other{# items}}'},
        },
      ).check();
      expect(report.findings, [
        finding(
          'en',
          'n',
          Check.missingPluralCase,
          'plural of {n} has no case for two (2)',
        ),
      ]);
    });

    test('follows the messages that are there now', () {
      expect(l10n.check().forLocale('de'), hasLength(6));
      final update = l10n.update('de', germanFixed);
      expect(update.rejected, isEmpty);
      // The key of before the rename is still in the shipped file.
      expect(l10n.check().forLocale('de'), [
        finding('de', 'cart.pay', Check.extraKey, 'Not a key of en'),
      ]);
      l10n.revert('de');
      expect(l10n.check().forLocale('de'), hasLength(6));
    });

    test('a locale an update brings is looked at, a reverted one is not', () {
      l10n.update('fr', {'greeting': 'Bonjour {name} !'});
      expect(l10n.check().locales, ['de', 'en', 'fr', 'pl']);
      expect(l10n.check().forLocale('fr'), hasLength(4));
      l10n.revert('fr');
      expect(l10n.check().locales, ['de', 'en', 'pl']);
    });

    test('changes nothing and fires no change', () async {
      var fired = 0;
      final sub = l10n.changes.listen((_) => fired++);
      final before = l10n.check().findings;
      l10n.check(only: {Check.extraKey}, numbers: [1.5]);
      expect(l10n.check().findings, before);
      await Future<void>.delayed(Duration.zero);
      expect(fired, 0);
      expect(l10n.locale, 'en');
      await sub.cancel();
    });
  });

  group('CheckReport', () {
    test('of: the findings of one check, in the order of the report', () {
      final report = l10n.check();
      expect(
        [for (final f in report.of(Check.missingKey)) '${f.locale}/${f.key}'],
        [
          'de/cart.checkout',
          'pl/greeting',
          'pl/cart.checkout',
          'pl/reply',
          'pl/inbox',
        ],
      );
      expect(report.of(Check.missingPluralCase), hasLength(2));
      var total = 0;
      for (final check in Check.values) {
        total += report.of(check).length;
      }
      expect(total, report.findings.length);
    });

    test('toString: the count and the locales, then a line a finding', () {
      final report = l10n.check(
        only: {Check.differingArguments, Check.extraKey},
      );
      expect(
        '$report',
        '2 findings in de, en, pl\n'
            'de/cart.pay: Not a key of en\n'
            'de/greeting: Arguments {nmae} differ from {name} in en',
      );
      expect(
        '${l10n.check(only: {Check.extraKey})}',
        '1 finding in de, en, pl\n'
            'de/cart.pay: Not a key of en',
      );
    });

    test('findings and locales cannot be changed', () {
      final report = l10n.check();
      expect(() => report.findings.clear(), throwsUnsupportedError);
      expect(() => report.locales.add('fr'), throwsUnsupportedError);
      // What `of` and `forLocale` hand out is the caller's.
      report.of(Check.extraKey).clear();
      report.forLocale('de').clear();
      expect(report.of(Check.extraKey), hasLength(1));
    });

    test('a report does not follow a later update', () {
      final report = l10n.check();
      l10n.update('de', germanFixed);
      expect(report.forLocale('de'), hasLength(6));
    });
  });

  group('Finding', () {
    test('equal when all four parts are', () {
      final a = finding('de', 'k', Check.extraKey, 'Not a key of en');
      expect(a, finding('de', 'k', Check.extraKey, 'Not a key of en'));
      expect(
        a.hashCode,
        finding('de', 'k', Check.extraKey, 'Not a key of en').hashCode,
      );
      expect(a, isNot(finding('pl', 'k', Check.extraKey, 'Not a key of en')));
      expect(a, isNot(finding('de', 'j', Check.extraKey, 'Not a key of en')));
      expect(a, isNot(finding('de', 'k', Check.missingKey, 'Not a key of en')));
      expect(a, isNot(finding('de', 'k', Check.extraKey, 'Other')));
    });

    test('toString: locale/key and the sentence', () {
      expect(
        '${finding('de-at', 'cart.pay', Check.extraKey, 'Not a key of en')}',
        'de-at/cart.pay: Not a key of en',
      );
    });
  });
}
