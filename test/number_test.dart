import 'package:dynamic_localization/dynamic_localization.dart';
import 'package:dynamic_localization/src/pattern.dart';
import 'package:test/test.dart';

/// Groups of three with a point, the way German writes whole numbers.
String dots(num value) {
  final text = '$value';
  final whole = text.split('.').first;
  final out = StringBuffer();
  for (var i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 == 0) out.write('.');
    out.write(whole[i]);
  }
  return text.contains('.') ? '$out,${text.split('.').last}' : '$out';
}

String format(
  String source,
  Map<String, Object?> args, {
  String Function(num value)? formatNumber,
  String language = 'en',
}) => Pattern.parse(source).format(
  args,
  pluralRuleFor(language),
  ordinalRule: ordinalRuleFor(language),
  formatNumber: formatNumber,
);

void main() {
  group('{n, number}', () {
    test('without a formatter is written the way Dart prints it', () {
      expect(format('{n, number} km', {'n': 1234567}), '1234567 km');
      expect(format('{n, number} km', {'n': 2.0}), '2 km');
      expect(format('{ n , number } km', {'n': 1.5}), '1.5 km');
    });

    test('is written by the formatter', () {
      expect(
        format('{n, number} km', {'n': 1234567}, formatNumber: dots),
        '1.234.567 km',
      );
      expect(
        format('{n, number} km', {'n': 1234.5}, formatNumber: dots),
        '1.234,5 km',
      );
    });

    test('a plain argument is never formatted', () {
      expect(
        format('Order {id}, {n, number} items', {
          'id': 20261224,
          'n': 20261224,
        }, formatNumber: dots),
        'Order 20261224, 20.261.224 items',
      );
    });

    test('a whole double reaches the formatter as an int', () {
      final seen = <num>[];
      String note(num value) {
        seen.add(value);
        return '$value';
      }

      expect(format('{n, number}', {'n': 3.0}, formatNumber: note), '3');
      expect(format('{n, number}', {'n': 3.25}, formatNumber: note), '3.25');
      expect(seen[0], isA<int>());
      expect(seen[1], 3.25);
    });

    test('text is written as it is and the formatter is not asked', () {
      var calls = 0;
      String count(num value) {
        calls++;
        return '$value';
      }

      expect(
        format('{n, number} km', {'n': '12,5'}, formatNumber: count),
        '12,5 km',
      );
      expect(calls, 0);
    });

    test('a missing argument stays visible', () {
      expect(format('{n, number} km', {}, formatNumber: dots), '{n} km');
    });

    test('is one of the arguments of the message', () {
      expect(Pattern.parse('{a} of {b, number}').arguments, {'a', 'b'});
    });

    test('works inside the case of a plural and of a select', () {
      const source =
          '{unit, select, km{{d, number} km} other{{d, number} mi}}, '
          '{n, plural, one{# stop} other{# stops of {max, number}}}';
      expect(
        format(source, {
          'unit': 'km',
          'd': 1500,
          'n': 2000,
          'max': 10000,
        }, formatNumber: dots),
        '1.500 km, 2.000 stops of 10.000',
      );
    });

    test('takes no style', () {
      expect(
        () => Pattern.parse('{n, number, integer}'),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            '"number" takes no style: "{n, number}" is the whole block',
          ),
        ),
      );
      expect(() => Pattern.parse('{n, number'), throwsFormatException);
      expect(() => Pattern.parse('{n, numbers}'), throwsFormatException);
    });
  });

  group('# with a formatter', () {
    const files = '{n, plural, =1000{A thousand} one{# file} other{# files}}';

    test('is written by the formatter', () {
      expect(format(files, {'n': 25000}, formatNumber: dots), '25.000 files');
      expect(format(files, {'n': 1}, formatNumber: dots), '1 file');
    });

    test('an exact case still compares the number itself', () {
      expect(format(files, {'n': 1000}, formatNumber: dots), 'A thousand');
    });

    test('gets what is left after the offset', () {
      const likes = '{n, plural, offset:1 =1{{who}} other{{who} and # others}}';
      expect(
        format(likes, {'n': 12001, 'who': 'Mia'}, formatNumber: dots),
        'Mia and 12.000 others',
      );
    });

    test('is written for a position too', () {
      expect(
        format('{n, selectordinal, one{#st} two{#nd} few{#rd} other{#th}}', {
          'n': 1002,
        }, formatNumber: dots),
        '1.002nd',
      );
    });

    test('outside a plural # is text', () {
      expect(
        format('# {n, number}', {'n': 1000}, formatNumber: dots),
        '# 1.000',
      );
    });
  });

  group('a formatter that throws', () {
    String broken(num value) => throw ArgumentError('no such locale');

    test('costs the formatting of that number and nothing else', () {
      expect(
        format(
          'About {d, number} km, {n, plural, one{# stop} other{# stops}}',
          {'d': 1500, 'n': 2000.0},
          formatNumber: broken,
        ),
        'About 1500 km, 2000 stops',
      );
    });

    test('only for the numbers it cannot write', () {
      String picky(num value) =>
          value > 999 ? throw StateError('too long') : '<$value>';
      expect(
        format('{a, number} {b, number}', {
          'a': 5,
          'b': 5000,
        }, formatNumber: picky),
        '<5> 5000',
      );
    });
  });

  group('Localizer(formatNumber:)', () {
    final messages = {
      'en': {
        'steps': '{n, plural, one{# step} other{# steps}}',
        'distance': '{d, number} km',
        'only_en': '{d, number} miles',
      },
      'de': {
        'steps': '{n, plural, one{# Schritt} other{# Schritte}}',
        'distance': '{d, number} km',
      },
      'de-CH': {'steps': '{n, plural, one{# Schritt} other{# Schritte}}'},
    };

    late List<String> asked;
    Localizer localizer(String locale) {
      asked = [];
      return Localizer(
        locale: locale,
        messages: messages,
        formatNumber: (value, locale) {
          asked.add(locale);
          return '$locale:$value';
        },
      );
    }

    test('is null by default and numbers are printed plainly', () {
      final l10n = Localizer(locale: 'de', messages: messages);
      expect(l10n.formatNumber, isNull);
      expect(l10n.t('steps', args: {'n': 12000}), '12000 Schritte');
    });

    test('is asked for the current locale for its own messages', () {
      final l10n = localizer('de_CH');
      expect(l10n.t('steps', args: {'n': 12000}), 'de-ch:12000 Schritte');
    });

    test('is asked for the current locale for a message of a parent', () {
      final l10n = localizer('de-CH');
      expect(l10n.t('distance', args: {'d': 1500}), 'de-ch:1500 km');
      expect(asked, ['de-ch']);
    });

    test('is asked for the fallback locale for a fallback text', () {
      final l10n = localizer('de-CH');
      expect(l10n.t('only_en', args: {'d': 1500}), 'en:1500 miles');
    });

    test('a region of the fallback language keeps its own numbers', () {
      final l10n = localizer('en-GB');
      expect(l10n.t('only_en', args: {'d': 1500}), 'en-gb:1500 miles');
    });

    test('follows a change of the locale', () {
      final l10n = localizer('de');
      expect(l10n.t('distance', args: {'d': 2}), 'de:2 km');
      l10n.locale = 'en';
      expect(l10n.t('distance', args: {'d': 2}), 'en:2 km');
    });

    test('is not asked for a message without numbers to write', () {
      final l10n = Localizer(
        locale: 'en',
        messages: {
          'en': {'hello': 'Hello {name}, {n}'},
        },
        formatNumber: (value, locale) => fail('asked for $value'),
      );
      expect(l10n.t('hello', args: {'name': 'Mia', 'n': 5}), 'Hello Mia, 5');
    });

    test('an update may write an argument as a number', () {
      final l10n = Localizer(
        locale: 'de',
        messages: {
          'en': {'score': 'Score: {points}'},
        },
        formatNumber: (value, locale) => dots(value),
      );
      final report = l10n.update('de', {
        'score': 'Punkte: {points, number}',
        'bad': '{points, number, integer}',
      });
      expect(report.applied, ['score']);
      expect(report.rejected, {
        'bad': '"number" takes no style: "{points, number}" is the whole block',
      });
      expect(l10n.t('score', args: {'points': 1234567}), 'Punkte: 1.234.567');
    });
  });

  group('numbers that are not finite or very large', () {
    const cart = '{n, plural, =0{Empty} one{# item} other{# items}}';

    test('NaN and infinity take the other case and do not throw', () {
      expect(format(cart, {'n': double.nan}), 'NaN items');
      expect(format(cart, {'n': double.infinity}), 'Infinity items');
      expect(format(cart, {'n': double.negativeInfinity}), '-Infinity items');
    });

    test('also in a language whose rule calls 0 one', () {
      const jours = '{n, plural, one{# jour} many{# de jours} other{# jours}}';
      expect(format(jours, {'n': 0}, language: 'fr'), '0 jour');
      expect(format(jours, {'n': double.nan}, language: 'fr'), 'NaN jours');
      expect(
        format(jours, {'n': double.infinity}, language: 'fr'),
        'Infinity jours',
      );
    });

    test('and as a position', () {
      const place = '{n, selectordinal, one{#st} other{#th}}';
      expect(format(place, {'n': double.nan}), 'NaNth');
      expect(format(place, {'n': double.infinity}), 'Infinityth');
    });

    test('reach the formatter as they are', () {
      expect(
        format('{n, number}', {
          'n': double.infinity,
        }, formatNumber: (n) => '<$n>'),
        '<Infinity>',
      );
      expect(format('{n, number}', {'n': double.nan}), 'NaN');
    });

    test('a double too large for an int is written as Dart prints it', () {
      expect(format(cart, {'n': 1e21}), '1e+21 items');
      expect(format('{n, number}', {'n': 1e21}), '1e+21');
      expect(format('{n, number}', {'n': 4e15}), '4000000000000000');
    });

    test(
      'a double too large for an int keeps its last digits for the rule',
      () {
        // 1e21 is a whole number of millions: `many` in French.
        expect(pluralRuleFor('fr')(1e21), 'many');
        expect(pluralRuleFor('fr')(1e21 + 262144), 'other');
        expect(pluralRuleFor('en')(1e21), 'other');
        expect(pluralRuleFor('ru')(1e21), 'many');
        // 2^70 ends in ...424: `few` in Russian, 4th in English.
        const big = 1180591620717411303424.0;
        expect(pluralRuleFor('ru')(big), 'few');
        expect(pluralRuleFor('pl')(-big), 'few');
        expect(ordinalRuleFor('en')(big), 'other');
        // Seven steps of 2^18 further on it ends in ...432.
        expect(ordinalRuleFor('en')(big + 7 * 262144), 'two');
      },
    );

    test('positions that are not finite are other', () {
      expect(ordinalRuleFor('en')(double.infinity), 'other');
      expect(ordinalRuleFor('en')(double.nan), 'other');
      expect(ordinalRuleFor('cy')(double.negativeInfinity), 'other');
    });

    // Compiled to JavaScript an int is a double, and 2^53 + 1 does not
    // exist: the literals would not compile there, so they are parsed.
    test('a large int is not turned into a double', testOn: 'vm', () {
      final odd = int.parse('9007199254740993');
      expect(format('{n, number}', {'n': odd}), '9007199254740993');
      expect(pluralRuleFor('ru')(odd), 'few');
      expect(pluralRuleFor('ru')(odd + 2), 'many');
    });

    test('a rule from CLDR text does not throw for them either', () {
      final rule = pluralRuleFromCldr({
        'one': 'n % 10 = 1 and n % 100 != 11',
        'many': 'i % 1000000 = 0 and v = 0 and i != 0..5',
        'few': 'n = 2..4',
      });
      expect(rule(double.nan), 'other');
      expect(rule(double.infinity), 'other');
      expect(rule(1e21), 'many');
    });
  });
}
