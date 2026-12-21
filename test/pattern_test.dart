import 'package:dynamic_localization/dynamic_localization.dart';
import 'package:dynamic_localization/src/pattern.dart';
import 'package:test/test.dart';

String format(String source, [Map<String, Object?> args = const {}]) =>
    Pattern.parse(source).format(args, pluralRuleFor('en'));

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
      '{n, number}',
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

    test(
      'Japanese has one form, an unknown language gets the English rule',
      () {
        expect(pluralRuleFor('ja')(1), 'other');
        expect(pluralRuleFor('xx')(1), 'one');
      },
    );
  });
}
