import 'package:dynamic_localization/dynamic_localization.dart';
import 'package:test/test.dart';

Localizer build({
  Map<String, PluralRule> pluralRules = const {},
  Map<String, PluralRule> ordinalRules = const {},
}) => Localizer(
  locale: 'pl',
  pluralRules: pluralRules,
  ordinalRules: ordinalRules,
  messages: {
    'en': {
      'files': '{count, plural, one{# file} other{# files}}',
      'days': '{count, plural, other{# days}}',
      'place': '{n, selectordinal, one{#st} two{#nd} few{#rd} other{#th}}',
      'floor': '{n, selectordinal, one{#st} other{#th}}',
      'greeting': 'Hello {name}!',
      'cart': {
        'guests':
            '{count, plural, offset:1 =0{Nobody} =1{{host}} '
            'one{{host} and one guest} other{{host} and # guests}}',
      },
    },
    'pl': {
      'files': '{count, plural, one{# plik} other{# pliki}}',
      'days':
          '{count, plural, one{# dzień} few{# dni} many{# dni} other{# dnia}}',
      'place': '{n, selectordinal, other{#.}}',
      'greeting': 'Cześć {name}!',
    },
    'de': {
      'files': '{count, plural, one{# Datei} other{# Dateien}}',
      'place': '{n, selectordinal, other{#.}}',
    },
    'de-AT': {'days': '{count, plural, other{# Tage}}'},
  },
);

/// A `Localizer` whose only messages are [messages] of [locale].
Localizer only(String locale, Map<String, Object?> messages) => Localizer(
  locale: locale,
  fallbackLocale: locale,
  messages: {locale: messages},
);

void main() {
  group('missingPluralCases', () {
    test('lists a plural without the forms of its language', () {
      expect(
        build().missingPluralCases('pl')['files'],
        'plural of {count} has no case for few (2), many (0)',
      );
    });

    test('leaves out a plural that has every form', () {
      expect(build().missingPluralCases('pl'), isNot(contains('days')));
    });

    test('leaves out messages without a plural', () {
      expect(build().missingPluralCases('pl'), isNot(contains('greeting')));
    });

    test('lists exactly these for a locale', () {
      expect(build().missingPluralCases('pl'), {
        'files': 'plural of {count} has no case for few (2), many (0)',
      });
    });

    test('is empty when every message fits', () {
      expect(build().missingPluralCases('de'), isEmpty);
    });

    test('a language with one form needs only other', () {
      final l10n = only('ja', {'files': '{count, plural, other{#個}}'});
      expect(l10n.missingPluralCases('ja'), isEmpty);
    });

    test('names the forms in the order zero, one, two, few, many', () {
      final l10n = only('ar', {'files': '{count, plural, other{#}}'});
      expect(
        l10n.missingPluralCases('ar')['files'],
        'plural of {count} has no case for '
        'zero (0), one (1), two (2), few (3), many (11)',
      );
    });

    test('gives the first number that asked for a form', () {
      final l10n = only('ru', {
        'files': '{count, plural, =0{нет} =1{один} few{#} many{#} other{#}}',
      });
      // 1 has its exact case; 21 is the next number of the form.
      expect(
        l10n.missingPluralCases('ru')['files'],
        'plural of {count} has no case for one (21)',
      );
    });

    test('an exact case covers a form that has only that number', () {
      final l10n = only('en', {
        'files': '{count, plural, =1{One file} other{# files}}',
      });
      expect(l10n.missingPluralCases('en'), isEmpty);
    });

    test('an exact case does not cover a form with more numbers', () {
      final l10n = only('lv', {
        'files': '{count, plural, =0{nav} one{#} other{#}}',
      });
      expect(
        l10n.missingPluralCases('lv')['files'],
        'plural of {count} has no case for zero (10)',
      );
    });

    test('the fallback locale is checked like any other', () {
      expect(build().missingPluralCases('en'), {
        'days': 'plural of {count} has no case for one (1)',
        'floor': 'selectordinal of {n} has no case for two (2), few (3)',
      });
    });

    test('keeps the order of the messages', () {
      expect(build().missingPluralCases('en').keys, ['days', 'floor']);
    });

    test('names nested messages by their dotted key', () {
      final l10n = only('en', {
        'cart': {'items': '{count, plural, other{# items}}'},
      });
      expect(l10n.missingPluralCases('en').keys, ['cart.items']);
    });

    test('does not look at parents', () {
      expect(build().missingPluralCases('de-AT'), {
        'days': 'plural of {count} has no case for one (1)',
      });
    });

    test('takes the locale as it is written elsewhere', () {
      expect(
        build().missingPluralCases('de_AT'),
        build().missingPluralCases('de-at'),
      );
      expect(build().missingPluralCases(' PL '), hasLength(1));
    });

    test('is empty for a locale without messages', () {
      expect(build().missingPluralCases('fr'), isEmpty);
    });

    test('does not depend on the current locale', () {
      final l10n = build()..locale = 'de';
      expect(l10n.missingPluralCases('pl'), hasLength(1));
    });

    test('the result is a new map', () {
      final l10n = build();
      l10n.missingPluralCases('pl').clear();
      expect(l10n.missingPluralCases('pl'), hasLength(1));
    });
  });

  group('missingPluralCases with selectordinal', () {
    test('lists the forms of positions', () {
      final l10n = only('en', {'place': '{n, selectordinal, other{#th}}'});
      expect(
        l10n.missingPluralCases('en')['place'],
        'selectordinal of {n} has no case for one (1), two (2), few (3)',
      );
    });

    test('a language that writes all positions alike needs only other', () {
      expect(build().missingPluralCases('pl'), isNot(contains('place')));
      expect(build().missingPluralCases('de'), isNot(contains('place')));
    });

    test('uses the ordinal rule and not the plural rule', () {
      // Polish counts with few and many, and writes every position alike.
      final l10n = only('pl', {
        'place': '{n, selectordinal, other{#.}}',
        'files': '{n, plural, one{#} few{#} many{#} other{#}}',
      });
      expect(l10n.missingPluralCases('pl'), isEmpty);
    });

    test('a plural is not checked with the ordinal rule', () {
      // English has two and few for positions only.
      final l10n = only('en', {'files': '{n, plural, one{#} other{#}}'});
      expect(l10n.missingPluralCases('en'), isEmpty);
    });
  });

  group('missingPluralCases with an offset', () {
    test('takes the form of what is left after the offset', () {
      expect(build().missingPluralCases('en'), isNot(contains('cart.guests')));
    });

    test('lists the number that was passed, not what is left', () {
      final l10n = only('en', {
        'guests': '{count, plural, offset:1 =0{Nobody} =1{{host}} other{#}}',
      });
      // 2 leaves one guest, and there is no case for one.
      expect(
        l10n.missingPluralCases('en')['guests'],
        'plural of {count} has no case for one (2)',
      );
    });

    test('an exact case looks at the number itself', () {
      final l10n = only('en', {
        'guests': '{count, plural, offset:1 =2{a guest} other{# guests}}',
      });
      // 2 is covered by =2; 0 leaves -1, which counts like 1.
      expect(
        l10n.missingPluralCases('en')['guests'],
        'plural of {count} has no case for one (0)',
      );
    });
  });

  group('missingPluralCases in branches', () {
    test('finds a plural inside a select', () {
      final l10n = only('en', {
        'invite':
            '{gender, select, female{She has {n, plural, other{# files}}} '
            'other{They have {n, plural, one{# file} other{# files}}}}',
      });
      expect(
        l10n.missingPluralCases('en')['invite'],
        'plural of {n} has no case for one (1)',
      );
    });

    test('finds a plural inside a plural', () {
      final l10n = only('en', {
        'both':
            '{a, plural, one{{b, plural, other{# b}}} other{{b, plural, '
            'one{# b} other{# bs}}}}',
      });
      expect(
        l10n.missingPluralCases('en')['both'],
        'plural of {b} has no case for one (1)',
      );
    });

    test('joins the blocks of one message', () {
      final l10n = only('en', {
        'both':
            '{a, plural, other{#}} of {b, selectordinal, one{#st} other{#th}}',
      });
      expect(
        l10n.missingPluralCases('en')['both'],
        'plural of {a} has no case for one (1); '
        'selectordinal of {b} has no case for two (2), few (3)',
      );
    });

    test('lists two blocks with the same gap once', () {
      final l10n = only('en', {
        'invite':
            '{gender, select, female{She has {n, plural, other{# files}}} '
            'other{They have {n, plural, other{# files}}}}',
      });
      expect(
        l10n.missingPluralCases('en')['invite'],
        'plural of {n} has no case for one (1)',
      );
    });

    test('a select alone is never listed', () {
      final l10n = only('en', {
        'who': '{gender, select, female{she} other{they}}',
      });
      expect(l10n.missingPluralCases('en'), isEmpty);
    });

    test('quoted text is not a block', () {
      final l10n = only('en', {
        'help': "Write '{n, plural, other{#}}' for a count",
      });
      expect(l10n.missingPluralCases('en'), isEmpty);
    });
  });

  group('missingPluralCases with numbers', () {
    test('tries the whole numbers up to 200 by default', () {
      // French has a form for a million, which is not among them.
      final l10n = only('fr', {
        'files': '{n, plural, one{# fichier} other{# fichiers}}',
      });
      expect(l10n.missingPluralCases('fr'), isEmpty);
    });

    test('tries the numbers it is given', () {
      final l10n = only('fr', {
        'files': '{n, plural, one{# fichier} other{# fichiers}}',
      });
      expect(l10n.missingPluralCases('fr', numbers: [0, 1, 2, 1000000]), {
        'files': 'plural of {n} has no case for many (1000000)',
      });
    });

    test('tries only the numbers it is given', () {
      expect(build().missingPluralCases('pl', numbers: [1]), isEmpty);
      expect(build().missingPluralCases('pl', numbers: [5]), {
        'files': 'plural of {count} has no case for many (5)',
      });
    });

    test('a fraction asks for the form of fractions', () {
      final l10n = only('cs', {'files': '{n, plural, one{#} few{#} other{#}}'});
      expect(l10n.missingPluralCases('cs'), isEmpty);
      expect(
        l10n.missingPluralCases('cs', numbers: [1.5])['files'],
        'plural of {n} has no case for many (1.5)',
      );
    });

    test('a whole double is written without a fraction', () {
      expect(
        build().missingPluralCases('pl', numbers: [5.0])['files'],
        'plural of {count} has no case for many (5)',
      );
    });

    test('an exact case covers a whole double', () {
      final l10n = only('en', {'files': '{n, plural, =1{one} other{#}}'});
      expect(l10n.missingPluralCases('en', numbers: [1.0]), isEmpty);
    });

    test('no numbers, no answer', () {
      expect(build().missingPluralCases('pl', numbers: []), isEmpty);
    });

    test('infinity and NaN ask for nothing', () {
      expect(
        build().missingPluralCases(
          'pl',
          numbers: [double.infinity, double.negativeInfinity, double.nan],
        ),
        isEmpty,
      );
    });

    test('numbers that are read once are enough', () {
      Iterable<num> once() sync* {
        yield 5;
      }

      expect(build().missingPluralCases('pl', numbers: once()), hasLength(1));
    });
  });

  group('missingPluralCases with rules of the app', () {
    test('uses a plural rule given to the constructor', () {
      final l10n = build(pluralRules: {'pl': (n) => n == 1 ? 'one' : 'other'});
      expect(l10n.missingPluralCases('pl'), isEmpty);
    });

    test('uses the rule of the language for a regional locale', () {
      final l10n = build(pluralRules: {'de': (n) => n == 2 ? 'two' : 'other'});
      expect(l10n.missingPluralCases('de-AT'), {
        'days': 'plural of {count} has no case for two (2)',
      });
    });

    test('uses an ordinal rule given to the constructor', () {
      final l10n = build(ordinalRules: {'de': (n) => n == 1 ? 'one' : 'other'});
      expect(l10n.missingPluralCases('de'), {
        'place': 'selectordinal of {n} has no case for one (1)',
      });
    });

    test('a rule that throws says nothing about that number', () {
      final l10n = build(
        pluralRules: {
          'pl': (n) =>
              n == 5 ? throw StateError('no') : (n == 2 ? 'few' : 'other'),
        },
      );
      expect(l10n.missingPluralCases('pl'), {
        'files': 'plural of {count} has no case for few (2)',
      });
    });

    test('a rule is not asked about infinity, as in t', () {
      final l10n = build(pluralRules: {'pl': (n) => 'few'});
      expect(
        l10n.missingPluralCases('pl', numbers: [double.infinity]),
        isEmpty,
      );
      expect(
        l10n.t('files', args: {'count': double.infinity}),
        'Infinity pliki',
      );
      expect(l10n.missingPluralCases('pl', numbers: [7]), hasLength(1));
    });

    test('a rule that always throws lists nothing', () {
      final l10n = build(pluralRules: {'pl': (n) => throw StateError('no')});
      expect(l10n.missingPluralCases('pl'), isEmpty);
    });

    test('an answer that is not a form is not listed', () {
      final l10n = build(
        pluralRules: {'pl': (n) => n == 3 ? 'three' : 'other'},
      );
      expect(l10n.missingPluralCases('pl'), isEmpty);
    });
  });

  group('missingPluralCases after an update', () {
    test('lists a downloaded message', () {
      final l10n = build();
      final report = l10n.update('pl', {
        'days': '{count, plural, one{# dzień} other{# dni}}',
      });
      expect(report.applied, ['days']);
      expect(
        l10n.missingPluralCases('pl')['days'],
        'plural of {count} has no case for few (2), many (0)',
      );
    });

    test('an update that brings the forms takes the entry away', () {
      final l10n = build();
      l10n.update('pl', {
        'files':
            '{count, plural, one{# plik} few{# pliki} many{# plików} '
            'other{# pliku}}',
      });
      expect(l10n.missingPluralCases('pl'), isEmpty);
    });

    test('a revert brings the shipped answer back', () {
      final l10n = build();
      l10n.update('pl', {
        'files':
            '{count, plural, one{# plik} few{# pliki} many{# plików} '
            'other{# pliku}}',
      });
      l10n.revert('pl');
      expect(l10n.missingPluralCases('pl'), hasLength(1));
    });

    test('does not fire changes', () async {
      final l10n = build();
      var fired = 0;
      final subscription = l10n.changes.listen((_) => fired++);
      l10n.missingPluralCases('pl');
      await Future<void>.delayed(Duration.zero);
      expect(fired, 0);
      await subscription.cancel();
    });

    test('does not call onMissing', () {
      var called = 0;
      final l10n = Localizer(
        locale: 'en',
        onMissing: (_, _) => called++,
        messages: {
          'en': {'files': '{n, plural, other{#}}'},
        },
      );
      l10n.missingPluralCases('en');
      l10n.missingPluralCases('xx');
      expect(called, 0);
    });
  });

  group('missingPluralCases and what t writes', () {
    test('the listed number gets the other case', () {
      final l10n = build();
      expect(l10n.t('files', args: {'count': 2}), '2 pliki');
      expect(l10n.t('files', args: {'count': 0}), '0 pliki');
    });

    test('for every listed form the listed number is written by other', () {
      final l10n = only('ar', {
        'files': '{count, plural, one{one} other{OTHER}}',
      });
      final sentence = l10n.missingPluralCases('ar')['files']!;
      final numbers = RegExp(r'\((\d+)\)').allMatches(sentence);
      expect(numbers, hasLength(4));
      for (final match in numbers) {
        final n = int.parse(match.group(1)!);
        expect(l10n.t('files', args: {'count': n}), 'OTHER');
      }
    });
  });
}
