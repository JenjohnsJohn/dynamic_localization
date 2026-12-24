import 'package:dynamic_localization/dynamic_localization.dart';
import 'package:dynamic_localization/src/pattern.dart';
import 'package:test/test.dart';

String format(
  String source, [
  Map<String, Object?> args = const {},
  String language = 'en',
]) => Pattern.parse(
  source,
).format(args, pluralRuleFor(language), ordinalRule: ordinalRuleFor(language));

void main() {
  group('arguments', () {
    test('are filled in', () {
      expect(format('Hello {name}!', {'name': 'Mia'}), 'Hello Mia!');
      expect(format('{a} and { b }', {'a': 1, 'b': 2}), '1 and 2');
    });

    test('a missing argument stays visible and does not throw', () {
      expect(format('Hello {name}!'), 'Hello {name}!');
    });

    test('are listed, including the ones inside branches', () {
      final pattern = Pattern.parse(
        '{n, plural, one{{who} has # file} other{{who} has # files in {dir}}}',
      );
      expect(pattern.arguments, {'n', 'who', 'dir'});
    });
  });

  group('plural', () {
    const cart = '{n, plural, =0{Empty} one{# item} other{# items}}';

    test('picks the exact case before the category', () {
      expect(format(cart, {'n': 0}), 'Empty');
      expect(format(cart, {'n': 1}), '1 item');
      expect(format(cart, {'n': 12}), '12 items');
    });

    test('writes a whole double without a fraction', () {
      expect(format(cart, {'n': 2.0}), '2 items');
      expect(format(cart, {'n': 1.5}), '1.5 items');
    });

    test('falls back to other when the category has no case', () {
      expect(format('{n, plural, other{# things}}', {'n': 1}), '1 things');
    });

    test('a value that is not a number stays visible', () {
      expect(format(cart, {'n': 'many'}), '{n}');
    });

    test('# belongs to the innermost plural', () {
      const nested =
          '{a, plural, other{# rows, {b, plural, one{# column} other{# columns}}}}';
      expect(format(nested, {'a': 3, 'b': 1}), '3 rows, 1 column');
    });
  });

  group('plural with an offset', () {
    const likes =
        '{n, plural, offset:1 =0{Nobody liked this} =1{{who} liked this} '
        'one{{who} and one other liked this} other{{who} and # others liked this}}';

    test('exact cases look at the number itself', () {
      expect(format(likes, {'n': 0, 'who': 'Mia'}), 'Nobody liked this');
      expect(format(likes, {'n': 1, 'who': 'Mia'}), 'Mia liked this');
    });

    test('the category and # use the number less the offset', () {
      expect(
        format(likes, {'n': 2, 'who': 'Mia'}),
        'Mia and one other liked this',
      );
      expect(
        format(likes, {'n': 12, 'who': 'Mia'}),
        'Mia and 11 others liked this',
      );
    });

    test('the category comes from the language of the message', () {
      // Polish: 2-4 are "few", 5 and more "many" - counted after the offset.
      const polish =
          '{n, plural, offset:1 one{# inna osoba} few{# inne osoby} '
          'many{# innych osób} other{# innej osoby}}';
      String pl(int n) =>
          Pattern.parse(polish).format({'n': n}, pluralRuleFor('pl'));
      expect(pl(2), '1 inna osoba');
      expect(pl(4), '3 inne osoby');
      expect(pl(6), '5 innych osób');
    });

    test('an offset of zero and spaces around it change nothing', () {
      const plain = '{n, plural, one{# item} other{# items}}';
      const zero = '{n, plural,   offset: 0   one{# item} other{# items}}';
      for (final n in [0, 1, 2, 1.5]) {
        expect(format(zero, {'n': n}), format(plain, {'n': n}));
      }
    });

    test('belongs to its own plural only', () {
      const nested =
          '{a, plural, offset:2 other{# more, {b, plural, other{# files}}}}';
      expect(format(nested, {'a': 5, 'b': 4}), '3 more, 4 files');
    });

    test('a fraction keeps its fraction', () {
      expect(
        format('{n, plural, offset:1 other{# left}}', {'n': 2.5}),
        '1.5 left',
      );
    });

    for (final source in [
      '{n, plural, offset: other{#}}',
      '{n, plural, offset:-1 other{#}}',
      '{n, plural, offset:1.5 other{#}}',
      '{n, plural, offset:1other{#}}',
      '{n, plural, offset:1}',
    ]) {
      test('rejects $source', () {
        expect(() => Pattern.parse(source), throwsFormatException);
      });
    }

    test('is only read in a plural', () {
      // In a select "offset:1 other" is one odd case name, so "other" is missing.
      expect(
        () => Pattern.parse('{x, select, offset:1 other{a}}'),
        throwsFormatException,
      );
    });
  });

  group('selectordinal', () {
    const place = '{n, selectordinal, one{#st} two{#nd} few{#rd} other{#th}}';

    test('English positions', () {
      final written = [
        for (final n in [1, 2, 3, 4, 11, 12, 13, 21, 22, 23, 101, 111, 112])
          format(place, {'n': n}),
      ];
      expect(written, [
        '1st',
        '2nd',
        '3rd',
        '4th',
        '11th',
        '12th',
        '13th',
        '21st',
        '22nd',
        '23rd',
        '101st',
        '111th',
        '112th',
      ]);
    });

    test('an exact case comes before the category', () {
      const medal = '{n, selectordinal, =1{Gold} one{#st} other{#th}}';
      expect(format(medal, {'n': 1}), 'Gold');
      expect(format(medal, {'n': 21}), '21st');
    });

    test('uses the ordinal rule, plural uses the cardinal one', () {
      const both =
          '{n, plural, one{# floor} other{# floors}}, '
          '{n, selectordinal, one{#st} two{#nd} few{#rd} other{#th}}';
      expect(format(both, {'n': 2}), '2 floors, 2nd');
      expect(format(both, {'n': 21}), '21 floors, 21st');
    });

    test('French has a form for the first only', () {
      const etage = '{n, selectordinal, one{#er} other{#e}} étage';
      expect(format(etage, {'n': 1}, 'fr'), '1er étage');
      expect(format(etage, {'n': 2}, 'fr'), '2e étage');
      expect(format(etage, {'n': 21}, 'fr'), '21e étage');
    });

    test('a language without ordinal forms takes other', () {
      const platz = '{n, selectordinal, one{wrong} other{#.}} Platz';
      expect(format(platz, {'n': 1}, 'de'), '1. Platz');
    });

    test('without an ordinal rule every position is other', () {
      final pattern = Pattern.parse(place);
      expect(pattern.format({'n': 1}, pluralRuleFor('en')), '1th');
    });

    test('a fraction or a negative number is other', () {
      expect(format(place, {'n': 1.5}), '1.5th');
      expect(format(place, {'n': -1}), '-1th');
    });

    test('a value that is not a number stays visible', () {
      expect(format(place, {'n': 'first'}), '{n}');
    });

    test('takes an offset like a plural', () {
      expect(
        format('{n, selectordinal, offset:1 one{#st} other{#th}}', {'n': 2}),
        '1st',
      );
    });

    test('lists its argument and the ones in its cases', () {
      final pattern = Pattern.parse(
        '{n, selectordinal, one{{who} is #st} other{{who} is #th}}',
      );
      expect(pattern.arguments, {'n', 'who'});
    });

    for (final source in [
      '{n, selectordinal}',
      '{n, selectordinal, one{#st}}',
      '{n, selectordinal, one{a} one{b} other{c}}',
      '{n, selectOrdinal, other{#}}',
    ]) {
      test('rejects $source', () {
        expect(() => Pattern.parse(source), throwsFormatException);
      });
    }
  });

  group('select', () {
    const invite =
        '{role, select, admin{You manage {team}} other{You joined {team}}}';

    test('picks the matching case or other', () {
      expect(
        format(invite, {'role': 'admin', 'team': 'Ops'}),
        'You manage Ops',
      );
      expect(
        format(invite, {'role': 'guest', 'team': 'Ops'}),
        'You joined Ops',
      );
      expect(format(invite, {'team': 'Ops'}), 'You joined Ops');
    });

    test('# is ordinary text outside a plural', () {
      expect(format('{x, select, other{Room #4}}'), 'Room #4');
      expect(format('Ticket #12'), 'Ticket #12');
    });
  });

  group('quoting', () {
    test('an apostrophe in a word is just an apostrophe', () {
      expect(format("Don't stop, {name}", {'name': 'Jo'}), "Don't stop, Jo");
    });

    test('quoted braces are text', () {
      expect(format("Use '{name}' as it is"), 'Use {name} as it is');
      expect(format("Two '' make one"), "Two ' make one");
    });

    test('a quoted # stays a # inside a plural', () {
      expect(format("{n, plural, other{'#'# of #}}", {'n': 2}), '#2 of 2');
    });
  });

  group('messages that are not well formed', () {
    for (final source in [
      'Hello {name',
      'Hello name}',
      '{}',
      '{first name}',
      '{n, date}',
      '{n, plural}',
      '{n, plural, one{# item}}',
      '{n, plural, one{a} one{b} other{c}}',
      '{n, plural, other{# items}',
      "An open '{quote",
    ]) {
      test(source, () {
        expect(() => Pattern.parse(source), throwsFormatException);
      });
    }
  });

  group('plural rules', () {
    Map<num, String> of(String language, List<num> numbers) => {
      for (final n in numbers) n: pluralRuleFor(language)(n),
    };

    test('English and German', () {
      expect(of('en', [0, 1, 2, 1.5]), {
        0: 'other',
        1: 'one',
        2: 'other',
        1.5: 'other',
      });
      expect(pluralRuleFor('DE')(1), 'one');
    });

    test('French counts zero as one', () {
      expect(of('fr', [0, 1, 1.5, 2]), {
        0: 'one',
        1: 'one',
        1.5: 'one',
        2: 'other',
      });
    });

    test('Polish', () {
      expect(of('pl', [1, 2, 4, 5, 12, 22, 25, 1.5]), {
        1: 'one',
        2: 'few',
        4: 'few',
        5: 'many',
        12: 'many',
        22: 'few',
        25: 'many',
        1.5: 'other',
      });
    });

    test('Russian and Ukrainian', () {
      expect(of('ru', [1, 21, 11, 3, 13, 5, 111]), {
        1: 'one',
        21: 'one',
        11: 'many',
        3: 'few',
        13: 'many',
        5: 'many',
        111: 'many',
      });
      expect(pluralRuleFor('uk')(22), 'few');
    });

    test('Czech', () {
      expect(of('cs', [1, 3, 5, 1.5]), {
        1: 'one',
        3: 'few',
        5: 'other',
        1.5: 'many',
      });
    });

    test('Arabic', () {
      expect(of('ar', [0, 1, 2, 7, 11, 99, 100, 102]), {
        0: 'zero',
        1: 'one',
        2: 'two',
        7: 'few',
        11: 'many',
        99: 'many',
        100: 'other',
        102: 'other',
      });
    });

    test('an unknown type names the four that exist', () {
      expect(
        () => Pattern.parse('{n, date}'),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('number, plural, selectordinal and select'),
          ),
        ),
      );
    });

    test(
      'Japanese has one form, an unknown language gets the English rule',
      () {
        expect(pluralRuleFor('ja')(1), 'other');
        expect(pluralRuleFor('xx')(1), 'one');
      },
    );
  });

  group('ordinal rules', () {
    Map<int, String> of(String language, List<int> numbers) => {
      for (final n in numbers) n: ordinalRuleFor(language)(n),
    };

    test('English', () {
      expect(of('en', [0, 1, 2, 3, 4, 11, 12, 13, 21, 102, 113]), {
        0: 'other',
        1: 'one',
        2: 'two',
        3: 'few',
        4: 'other',
        11: 'other',
        12: 'other',
        13: 'other',
        21: 'one',
        102: 'two',
        113: 'other',
      });
      expect(ordinalRuleFor('EN')(1), 'one');
      expect(ordinalRuleFor('kok-Latn')(2), 'two');
      expect(ordinalRuleFor('en_GB')(3), 'few');
    });

    test('Swedish', () {
      expect(of('sv', [1, 2, 3, 11, 12, 21, 22, 112]), {
        1: 'one',
        2: 'one',
        3: 'other',
        11: 'other',
        12: 'other',
        21: 'one',
        22: 'one',
        112: 'other',
      });
    });

    test('Italian', () {
      expect(of('it', [1, 8, 11, 18, 80, 800, 88]), {
        1: 'other',
        8: 'many',
        11: 'many',
        18: 'other',
        80: 'many',
        800: 'many',
        88: 'other',
      });
    });

    test('Hungarian, Ukrainian, French and Vietnamese', () {
      expect(of('hu', [1, 5, 2, 15]), {
        1: 'one',
        5: 'one',
        2: 'other',
        15: 'other',
      });
      expect(of('uk', [3, 13, 23, 4]), {
        3: 'few',
        13: 'other',
        23: 'few',
        4: 'other',
      });
      expect(of('fr', [1, 2, 21]), {1: 'one', 2: 'other', 21: 'other'});
      expect(of('vi', [1, 2]), {1: 'one', 2: 'other'});
    });

    test('Spanish', () {
      expect(of('es', [1, 2, 3, 11, 13, 21, 23, 111, 113]), {
        1: 'one',
        2: 'other',
        3: 'one',
        11: 'other',
        13: 'one',
        21: 'one',
        23: 'one',
        111: 'other',
        113: 'one',
      });
    });

    test('Catalan', () {
      expect(of('ca', [1, 2, 3, 4, 5, 11, 21]), {
        1: 'one',
        2: 'two',
        3: 'one',
        4: 'few',
        5: 'other',
        11: 'other',
        21: 'other',
      });
    });

    test('languages where only the first position differs', () {
      for (final language in ['ro', 'ms', 'ga', 'hy', 'lo', 'fil', 'tl']) {
        expect(of(language, [0, 1, 2, 11, 21, 101]), {
          0: 'other',
          1: 'one',
          2: 'other',
          11: 'other',
          21: 'other',
          101: 'other',
        }, reason: language);
      }
    });

    test('Bulgarian and Macedonian', () {
      expect(of('bg', [1, 2, 3, 4, 5, 11, 12, 13, 14, 21, 24]), {
        1: 'one',
        2: 'two',
        3: 'few',
        4: 'few',
        5: 'other',
        11: 'other',
        12: 'other',
        13: 'other',
        14: 'other',
        21: 'one',
        24: 'few',
      });
      expect(of('mk', [1, 2, 3, 7, 8, 11, 12, 17, 18, 27, 102]), {
        1: 'one',
        2: 'two',
        3: 'other',
        7: 'many',
        8: 'many',
        11: 'other',
        12: 'other',
        17: 'other',
        18: 'other',
        27: 'many',
        102: 'two',
      });
    });

    test('Belarusian, Afrikaans and Albanian', () {
      expect(of('be', [1, 2, 3, 12, 13, 22, 23]), {
        1: 'other',
        2: 'few',
        3: 'few',
        12: 'other',
        13: 'other',
        22: 'few',
        23: 'few',
      });
      expect(of('af', [1, 2, 19, 20, 101, 102, 119, 120]), {
        1: 'other',
        2: 'few',
        19: 'few',
        20: 'other',
        101: 'other',
        102: 'few',
        119: 'few',
        120: 'other',
      });
      expect(of('sq', [1, 4, 14, 24, 11]), {
        1: 'one',
        4: 'many',
        14: 'other',
        24: 'many',
        11: 'other',
      });
    });

    test('Georgian, Kazakh, Turkmen and Azerbaijani', () {
      expect(of('ka', [0, 1, 2, 20, 21, 40, 41, 101, 102, 180]), {
        0: 'many',
        1: 'one',
        2: 'many',
        20: 'many',
        21: 'other',
        40: 'many',
        41: 'other',
        101: 'other',
        102: 'many',
        180: 'many',
      });
      expect(of('kk', [0, 6, 9, 10, 11, 20, 100, 101]), {
        0: 'other',
        6: 'many',
        9: 'many',
        10: 'many',
        11: 'other',
        20: 'many',
        100: 'many',
        101: 'other',
      });
      expect(of('tk', [6, 9, 10, 16, 20, 30]), {
        6: 'few',
        9: 'few',
        10: 'few',
        16: 'few',
        20: 'other',
        30: 'other',
      });
      expect(of('az', [0, 1, 3, 6, 9, 10, 20, 40, 100, 1000, 1100]), {
        0: 'many',
        1: 'one',
        3: 'few',
        6: 'many',
        9: 'other',
        10: 'other',
        20: 'one',
        40: 'many',
        100: 'few',
        1000: 'other',
        1100: 'few',
      });
    });

    test('Hindi, Gujarati, Marathi, Bengali, Assamese, Odia, Nepali', () {
      for (final language in ['hi', 'gu']) {
        expect(of(language, [1, 2, 3, 4, 5, 6, 7, 11]), {
          1: 'one',
          2: 'two',
          3: 'two',
          4: 'few',
          5: 'other',
          6: 'many',
          7: 'other',
          11: 'other',
        }, reason: language);
      }
      expect(of('mr', [1, 2, 3, 4, 5, 6]), {
        1: 'one',
        2: 'two',
        3: 'two',
        4: 'few',
        5: 'other',
        6: 'other',
      });
      for (final language in ['bn', 'as']) {
        expect(of(language, [1, 2, 4, 5, 6, 9, 10, 11]), {
          1: 'one',
          2: 'two',
          4: 'few',
          5: 'one',
          6: 'many',
          9: 'one',
          10: 'one',
          11: 'other',
        }, reason: language);
      }
      expect(of('or', [1, 5, 6, 9, 10]), {
        1: 'one',
        5: 'one',
        6: 'many',
        9: 'one',
        10: 'other',
      });
      expect(of('ne', [0, 1, 4, 5, 11]), {
        0: 'other',
        1: 'one',
        4: 'one',
        5: 'other',
        11: 'other',
      });
    });

    test('Welsh, Scottish Gaelic and Cornish', () {
      expect(of('cy', [0, 1, 2, 3, 4, 5, 6, 7, 9, 10, 17]), {
        0: 'zero',
        1: 'one',
        2: 'two',
        3: 'few',
        4: 'few',
        5: 'many',
        6: 'many',
        7: 'zero',
        9: 'zero',
        10: 'other',
        17: 'other',
      });
      expect(of('gd', [1, 2, 3, 4, 11, 12, 13, 21]), {
        1: 'one',
        2: 'two',
        3: 'few',
        4: 'other',
        11: 'one',
        12: 'two',
        13: 'few',
        21: 'other',
      });
      expect(of('kw', [1, 4, 5, 6, 21, 24, 25, 84, 85, 101, 105, 124]), {
        1: 'one',
        4: 'one',
        5: 'many',
        6: 'other',
        21: 'one',
        24: 'one',
        25: 'other',
        84: 'one',
        85: 'other',
        101: 'one',
        105: 'many',
        124: 'one',
      });
    });

    test('Ligurian and Sicilian count the eighties, Italian does not', () {
      for (final language in ['lij', 'scn']) {
        expect(of(language, [8, 11, 80, 85, 89, 90, 800, 850, 900]), {
          8: 'many',
          11: 'many',
          80: 'many',
          85: 'many',
          89: 'many',
          90: 'other',
          800: 'many',
          850: 'many',
          900: 'other',
        }, reason: language);
      }
      for (final language in ['sc', 'vec', 'lld']) {
        expect(of(language, [8, 80, 85, 800, 850]), {
          8: 'many',
          80: 'many',
          85: 'other',
          800: 'many',
          850: 'other',
        }, reason: language);
      }
    });

    test('Anii has a form for zero', () {
      expect(of('blo', [0, 1, 2, 6, 7]), {
        0: 'zero',
        1: 'one',
        2: 'few',
        6: 'few',
        7: 'other',
      });
    });

    test('a fraction or a negative number is other in every language', () {
      for (final language in ['es', 'ca', 'cy', 'ka', 'az', 'hi']) {
        expect(ordinalRuleFor(language)(1.5), 'other', reason: language);
        expect(ordinalRuleFor(language)(-1), 'other', reason: language);
      }
    });

    test('a Spanish message writes 1.er and 3.er, and 2.º', () {
      const puesto = '{n, selectordinal, one{#.er} other{#.º}} puesto';
      expect(format(puesto, {'n': 1}, 'es'), '1.er puesto');
      expect(format(puesto, {'n': 2}, 'es'), '2.º puesto');
      expect(format(puesto, {'n': 3}, 'es'), '3.er puesto');
      expect(format(puesto, {'n': 11}, 'es'), '11.º puesto');
    });

    test('every other language has one form', () {
      for (final language in ['de', 'nl', 'pl', 'ru', 'ja', 'xx']) {
        expect(of(language, [1, 2, 3]).values.toSet(), {'other'});
      }
    });
  });
}
