import 'package:dynamic_localization/dynamic_localization.dart';
import 'package:test/test.dart';

Map<num, String> of(PluralRule rule, List<num> numbers) => {
  for (final n in numbers) n: rule(n),
};

void main() {
  group('pluralRuleFromCldr', () {
    test('a number that fits no condition is other', () {
      final rule = pluralRuleFromCldr({'one': 'n = 1'});
      expect(of(rule, [0, 1, 1.5, 2]), {
        0: 'other',
        1: 'one',
        1.5: 'other',
        2: 'other',
      });
    });

    test('no conditions at all give other for every number', () {
      expect(pluralRuleFromCldr({})(1), 'other');
      expect(pluralRuleFromCldr({'other': ''})(1), 'other');
    });

    test('the categories are tried from zero to many, whatever the order of '
        'the map', () {
      final rule = pluralRuleFromCldr({
        'many': 'n = 0..10',
        'few': 'n = 0..5',
        'zero': 'n = 0',
      });
      expect(of(rule, [0, 3, 7, 11]), {
        0: 'zero',
        3: 'few',
        7: 'many',
        11: 'other',
      });
    });

    test('a list holds numbers and ranges', () {
      final rule = pluralRuleFromCldr({'few': 'n = 3,5..7, 10'});
      expect(of(rule, [2, 3, 4, 5, 6, 7, 8, 10]), {
        2: 'other',
        3: 'few',
        4: 'other',
        5: 'few',
        6: 'few',
        7: 'few',
        8: 'other',
        10: 'few',
      });
    });

    test('a range holds whole numbers only', () {
      final rule = pluralRuleFromCldr({'few': 'n = 2..4'});
      expect(rule(2.5), 'other');
      expect(rule(3), 'few');
      expect(rule(3.0), 'few');
    });

    test('!= is true for a fraction, and for a number outside the list', () {
      final rule = pluralRuleFromCldr({'many': 'n != 2..4,6'});
      expect(of(rule, [1, 2, 2.5, 4, 5, 6]), {
        1: 'many',
        2: 'other',
        2.5: 'many',
        4: 'other',
        5: 'many',
        6: 'other',
      });
    });

    test('% takes the remainder before the comparison', () {
      final rule = pluralRuleFromCldr({'one': 'n % 10 = 1 and n % 100 != 11'});
      expect(of(rule, [1, 11, 21, 101, 111, 1.5]), {
        1: 'one',
        11: 'other',
        21: 'one',
        101: 'one',
        111: 'other',
        1.5: 'other',
      });
    });

    test('and binds more tightly than or', () {
      final rule = pluralRuleFromCldr({'one': 'n = 1 or n = 2 and v = 5'});
      expect(rule(1), 'one');
      expect(rule(2), 'other');
      final both = pluralRuleFromCldr({'one': 'v = 5 and n = 2 or n = 1'});
      expect(both(1), 'one');
    });

    test('i, v and f are the whole part, the count of digits after the '
        'point and those digits', () {
      expect(pluralRuleFromCldr({'one': 'i = 1'})(1.75), 'one');
      expect(pluralRuleFromCldr({'one': 'v = 2'})(1.75), 'one');
      expect(pluralRuleFromCldr({'one': 'v = 2'})(1.5), 'other');
      expect(pluralRuleFromCldr({'one': 'f = 75'})(1.75), 'one');
      expect(pluralRuleFromCldr({'one': 'v = 0'})(3), 'one');
    });

    test('w and t are v and f, because Dart prints no zeros at the end', () {
      expect(pluralRuleFromCldr({'one': 'w = 1'})(1.5), 'one');
      expect(pluralRuleFromCldr({'one': 't = 5'})(1.5), 'one');
      expect(pluralRuleFromCldr({'one': 'w = 0 and t = 0'})(1.0), 'one');
    });

    test('c and e are always 0', () {
      final rule = pluralRuleFromCldr({
        'many': 'e = 0 and i != 0 and i % 1000000 = 0 and v = 0 or e != 0..5',
      });
      expect(rule(1000000), 'many');
      expect(rule(1000001), 'other');
      expect(rule(0), 'other');
      expect(pluralRuleFromCldr({'one': 'c = 0'})(7), 'one');
    });

    test('the sign is ignored', () {
      final rule = pluralRuleFromCldr({'one': 'n = 1', 'few': 'i = 2'});
      expect(rule(-1), 'one');
      expect(rule(-2.5), 'few');
    });

    test('the samples behind a condition are ignored', () {
      final rule = pluralRuleFromCldr({
        'one': 'i = 1 and v = 0 @integer 1',
        'other':
            ' @integer 0, 2~16, 100, 1000, … '
            '@decimal 0.0~1.5, 10.0, 100.0, …',
      });
      expect(rule(1), 'one');
      expect(rule(2), 'other');
    });

    test('spaces are optional', () {
      final rule = pluralRuleFromCldr({'one': '  n%10=1   and n%100!=11 '});
      expect(rule(21), 'one');
      expect(rule(11), 'other');
    });

    test('never throws for a number that is not a number', () {
      final rule = pluralRuleFromCldr({
        'one': 'n % 10 = 1 or n != 5',
        'few': 'i = 0',
      });
      expect(() => rule(double.nan), returnsNormally);
      expect(() => rule(double.infinity), returnsNormally);
      expect(() => rule(double.negativeInfinity), returnsNormally);
    });
  });

  group('pluralRuleFromCldr gives what the built-in rule gives', () {
    final numbers = <num>[
      for (var i = 0; i <= 250; i++) i,
      1000,
      1000000,
      0.1,
      1.1,
      1.5,
      2.3,
      1.01,
      5.11,
      10.21,
    ];

    void same(String language, Map<String, String> conditions) {
      final fromText = pluralRuleFromCldr(conditions);
      final builtIn = pluralRuleFor(language);
      for (final n in numbers) {
        expect(fromText(n), builtIn(n), reason: '$language, $n');
      }
    }

    test('Polish', () {
      same('pl', {
        'one': 'i = 1 and v = 0',
        'few': 'v = 0 and i % 10 = 2..4 and i % 100 != 12..14',
        'many':
            'v = 0 and i != 1 and i % 10 = 0..1 or v = 0 and i % 10 = 5..9 '
            'or v = 0 and i % 100 = 12..14',
      });
    });

    test('Arabic', () {
      same('ar', {
        'zero': 'n = 0',
        'one': 'n = 1',
        'two': 'n = 2',
        'few': 'n % 100 = 3..10',
        'many': 'n % 100 = 11..99',
      });
    });

    test('Latvian', () {
      same('lv', {
        'zero': 'n % 10 = 0 or n % 100 = 11..19 or v = 2 and f % 100 = 11..19',
        'one':
            'n % 10 = 1 and n % 100 != 11 or v = 2 and f % 10 = 1 and '
            'f % 100 != 11 or v != 2 and f % 10 = 1',
      });
    });

    test('French', () {
      same('fr', {
        'one': 'i = 0,1',
        'many': 'e = 0 and i != 0 and i % 1000000 = 0 and v = 0 or e != 0..5',
      });
    });

    test('positions in English', () {
      final fromText = pluralRuleFromCldr({
        'one': 'n % 10 = 1 and n % 100 != 11',
        'two': 'n % 10 = 2 and n % 100 != 12',
        'few': 'n % 10 = 3 and n % 100 != 13',
      });
      final builtIn = ordinalRuleFor('en');
      for (var i = 0; i <= 250; i++) {
        expect(fromText(i), builtIn(i), reason: '$i');
      }
    });
  });

  group('pluralRuleFromCldr rejects', () {
    Matcher throwsFormat(String part) => throwsA(
      isA<FormatException>().having(
        (e) => e.message,
        'message',
        contains(part),
      ),
    );

    test('a category that does not exist', () {
      expect(
        () => pluralRuleFromCldr({'several': 'n = 3'}),
        throwsFormat('Unknown plural category "several"'),
      );
    });

    test('a condition for other', () {
      expect(
        () => pluralRuleFromCldr({'other': 'n = 3'}),
        throwsFormat('cannot have a condition'),
      );
    });

    test('a category without a condition', () {
      expect(
        () => pluralRuleFromCldr({'one': ''}),
        throwsFormat('"one" has no condition'),
      );
      expect(
        () => pluralRuleFromCldr({'one': ' @integer 1'}),
        throwsFormat('"one" has no condition'),
      );
    });

    test('an operand that does not exist', () {
      expect(
        () => pluralRuleFromCldr({'one': 'x = 1'}),
        throwsFormat('Unknown operand "x"'),
      );
    });

    test('the older words of the syntax', () {
      expect(
        () => pluralRuleFromCldr({'one': 'n is 1'}),
        throwsFormat('Expected "=" or "!="'),
      );
      expect(
        () => pluralRuleFromCldr({'one': 'n mod 10 = 1'}),
        throwsFormat('Expected "=" or "!="'),
      );
    });

    test('a condition that stops early', () {
      expect(() => pluralRuleFromCldr({'one': 'n'}), throwsFormat('missing'));
      expect(() => pluralRuleFromCldr({'one': 'n ='}), throwsFormat('missing'));
      expect(
        () => pluralRuleFromCldr({'one': 'n = 1 and'}),
        throwsFormat('missing'),
      );
      expect(
        () => pluralRuleFromCldr({'one': 'n = 1,'}),
        throwsFormat('missing'),
      );
      expect(
        () => pluralRuleFromCldr({'one': 'n = 1..'}),
        throwsFormat('missing'),
      );
    });

    test('text behind a condition', () {
      expect(
        () => pluralRuleFromCldr({'one': 'n = 1 2'}),
        throwsFormat('Unexpected "2"'),
      );
      expect(
        () => pluralRuleFromCldr({'one': 'n = 1 n = 2'}),
        throwsFormat('Unexpected "n"'),
      );
    });

    test('a range that runs backwards, a remainder of 0', () {
      expect(
        () => pluralRuleFromCldr({'one': 'n = 4..2'}),
        throwsFormat('runs backwards'),
      );
      expect(
        () => pluralRuleFromCldr({'one': 'n % 0 = 1'}),
        throwsFormat('remainder of 0'),
      );
    });

    test('a character that is not part of the syntax', () {
      expect(
        () => pluralRuleFromCldr({'one': 'n = 1.5'}),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => pluralRuleFromCldr({'one': '(n = 1)'}),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => pluralRuleFromCldr({'one': 'N = 1'}),
        throwsA(isA<FormatException>()),
      );
    });
  });

  test('a rule from CLDR text can be given to a Localizer', () {
    final l10n = Localizer(
      locale: 'tlh',
      messages: {
        'tlh': {'ships': '{n, plural, two{a pair} other{# ships}}'},
      },
      pluralRules: {
        'tlh': pluralRuleFromCldr({'two': 'n = 2'}),
      },
    );
    expect(l10n.t('ships', args: {'n': 2}), 'a pair');
    expect(l10n.t('ships', args: {'n': 3}), '3 ships');
  });
}
