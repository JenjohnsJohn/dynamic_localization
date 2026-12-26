import 'package:dynamic_localization/dynamic_localization.dart';
import 'package:dynamic_localization/src/pattern.dart';
import 'package:test/test.dart';

Localizer build({
  Map<String, Object?> en = const {},
  Map<String, Object?> de = const {},
  Map<String, PluralRule> pluralRules = const {},
}) => Localizer(
  locale: 'en',
  pluralRules: pluralRules,
  messages: {
    'en': {
      'greeting': 'Hello {name}!',
      'files': '{count, plural, =0{No files} one{# file} other{# files}}',
      'place': '{n, selectordinal, one{#st} two{#nd} few{#rd} other{#th}}',
      ...en,
    },
    'de': {'greeting': 'Hallo {name}!', ...de},
  },
);

/// The sentence for the one key `files` of `en`.
String? files(String message) =>
    build(en: {'files': message}).unreachablePluralCases('en')['files'];

void main() {
  group('unreachablePluralCases', () {
    test('is empty when every case can be chosen', () {
      expect(build().unreachablePluralCases('en'), isEmpty);
      expect(build().unreachablePluralCases('de'), isEmpty);
    });

    test('lists a case written with a capital', () {
      expect(
        files('{count, plural, One{# file} other{# files}}'),
        'plural of {count} has the case One that no number reaches',
      );
    });

    test('lists a misspelt case', () {
      expect(
        files('{count, plural, on{# file} other{# files}}'),
        'plural of {count} has the case on that no number reaches',
      );
    });

    test('lists a number without its equals sign', () {
      expect(
        files('{count, plural, 1{One file} other{# files}}'),
        'plural of {count} has the case 1 that no number reaches',
      );
    });

    test('lists an exact case that is not how a number is written', () {
      for (final name in ['=01', '=1.0', '=1e3', '=+1', '=', '=one', '=1,5']) {
        expect(
          files('{count, plural, $name{x} other{# files}}'),
          'plural of {count} has the case $name that no number reaches',
          reason: name,
        );
      }
    });

    test('an exact case that a number is written as is not listed', () {
      for (final name in ['=0', '=1', '=12', '=-1', '=1.5', '=0.25']) {
        expect(
          files('{count, plural, $name{x} other{# files}}'),
          isNull,
          reason: name,
        );
      }
    });

    test('the six categories are not listed, whatever the language has', () {
      expect(
        files('{count, plural, zero{a} one{b} two{c} few{d} many{e} other{f}}'),
        isNull,
      );
    });

    test('several cases of one block are named in the order written', () {
      expect(
        files('{count, plural, One{a} =0{b} 2{c} other{d}}'),
        'plural of {count} has the cases One, 2 that no number reaches',
      );
    });

    test('a selectordinal is named as one', () {
      expect(
        build(
          en: {'place': '{n, selectordinal, One{#st} other{#th}}'},
        ).unreachablePluralCases('en'),
        {
          'place':
              'selectordinal of {n} has the case One that no number reaches',
        },
      );
    });

    test('the cases of a select are values and are left alone', () {
      expect(
        build(
          en: {'who': '{role, select, Admin{a} 1{b} =x{c} other{d}}'},
        ).unreachablePluralCases('en'),
        isEmpty,
      );
    });

    test('blocks inside a case are looked at', () {
      expect(
        build(
          en: {
            'who':
                '{role, select, admin{{count, plural, ONE{a} other{b}}} '
                'other{{count, plural, one{a} other{b}}}}',
          },
        ).unreachablePluralCases('en'),
        {'who': 'plural of {count} has the case ONE that no number reaches'},
      );
    });

    test('two blocks of one message are joined, the same sentence once', () {
      expect(
        build(
          en: {
            'both':
                '{a, plural, One{x} other{y}} {b, plural, 1{x} other{y}} '
                '{a, plural, One{z} other{y}}',
          },
        ).unreachablePluralCases('en')['both'],
        'plural of {a} has the case One that no number reaches; '
        'plural of {b} has the case 1 that no number reaches',
      );
    });

    test('keys come in the order of the messages', () {
      final l10n = build(
        en: {
          'b': '{n, plural, One{x} other{y}}',
          'a': '{n, plural, 1{x} other{y}}',
        },
      );
      expect(l10n.unreachablePluralCases('en').keys, ['b', 'a']);
    });

    test('only the locale itself is read, written in any way', () {
      final l10n = build(de: {'files': '{count, plural, Eins{x} other{y}}'});
      expect(l10n.unreachablePluralCases('en'), isEmpty);
      expect(l10n.unreachablePluralCases('DE').keys, ['files']);
      expect(l10n.unreachablePluralCases('de-AT'), isEmpty);
      expect(l10n.unreachablePluralCases('fr'), isEmpty);
    });

    test('the listed case is one that t never writes', () {
      final l10n = build(
        en: {'files': '{count, plural, One{DEAD} 1{DEAD} other{# files}}'},
      );
      expect(l10n.unreachablePluralCases('en'), contains('files'));
      for (final n in <num>[0, 1, 1.0, 1.5, 2, 5, 21, 100, 1000000]) {
        expect(
          l10n.t('files', args: {'count': n}),
          isNot(contains('DEAD')),
          reason: '$n',
        );
      }
    });

    test('a case that is not listed is written for its number', () {
      final l10n = build(
        en: {'files': '{count, plural, =1.5{HALF} =-1{MINUS} other{#}}'},
      );
      expect(l10n.unreachablePluralCases('en'), isEmpty);
      expect(l10n.t('files', args: {'count': 1.5}), 'HALF');
      expect(l10n.t('files', args: {'count': -1}), 'MINUS');
    });

    test('a rule of the app is not asked', () {
      var calls = 0;
      final l10n = build(
        en: {'files': '{count, plural, One{x} other{#}}'},
        pluralRules: {
          'en': (n) {
            calls++;
            return 'other';
          },
        },
      );
      expect(l10n.unreachablePluralCases('en').keys, ['files']);
      expect(calls, 0);
    });

    test('a rule with a name of its own reaches a listed case', () {
      // The limit the documentation names: the six categories are taken
      // to be all a rule answers with.
      final l10n = build(
        en: {'files': '{count, plural, dual{BOTH} other{#}}'},
        pluralRules: {'en': (n) => n == 2 ? 'dual' : 'other'},
      );
      expect(l10n.unreachablePluralCases('en').keys, ['files']);
      expect(l10n.t('files', args: {'count': 2}), 'BOTH');
    });

    test('follows an update and a revert', () {
      final l10n = build();
      final report = l10n.update('de', {
        'files': '{count, plural, Eins{# Datei} other{# Dateien}}',
      });
      expect(report.applied, ['files']);
      expect(l10n.unreachablePluralCases('de'), {
        'files': 'plural of {count} has the case Eins that no number reaches',
      });
      l10n.revert('de');
      expect(l10n.unreachablePluralCases('de'), isEmpty);
    });

    test('the answer can be changed without changing the next one', () {
      final l10n = build(en: {'files': '{count, plural, One{x} other{y}}'});
      l10n.unreachablePluralCases('en').clear();
      expect(l10n.unreachablePluralCases('en'), hasLength(1));
    });
  });

  group('Pattern.unreachableCases', () {
    test('is empty for a message without blocks', () {
      expect(Pattern.parse('Hello {name}!').unreachableCases, isEmpty);
    });

    test('has one sentence per block', () {
      expect(
        Pattern.parse('{n, plural, offset:1 One{x} other{y}}').unreachableCases,
        ['plural of {n} has the case One that no number reaches'],
      );
    });

    test('cannot be changed', () {
      final cases = Pattern.parse(
        '{n, plural, One{x} other{y}}',
      ).unreachableCases;
      expect(() => cases.add('x'), throwsUnsupportedError);
    });
  });
}
