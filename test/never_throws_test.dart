import 'package:dynamic_localization/dynamic_localization.dart';
import 'package:dynamic_localization/src/pattern.dart';
import 'package:test/test.dart';

/// A rule with a mistake in it: it cannot count past ten.
String upToTen(num n) {
  if (n > 10) throw RangeError.range(n, 0, 10, 'n');
  return n == 1 ? 'one' : 'other';
}

Never broken(num n) => throw StateError('no rule');

const items = '{count, plural, =0 {none} one {# item} other {# items}}';
const place = '{n, selectordinal, one {#st} two {#nd} other {#th}}';

void main() {
  group('a plural rule that throws', () {
    test('gives the other case, with the number in it', () {
      final message = Pattern.parse(items);
      expect(message.format({'count': 1}, upToTen), '1 item');
      expect(message.format({'count': 10}, upToTen), '10 items');
      expect(message.format({'count': 11}, upToTen), '11 items');
      expect(message.format({'count': 5}, broken), '5 items');
    });

    test('is not asked when the message has the exact case', () {
      expect(Pattern.parse(items).format({'count': 0}, broken), 'none');
    });

    test('is asked about the number after the offset', () {
      final seen = <num>[];
      String rule(num n) {
        seen.add(n);
        throw StateError('no rule');
      }

      const source =
          '{n, plural, offset:1 one {you and # other} '
          'other {you and # others}}';
      expect(Pattern.parse(source).format({'n': 2}, rule), 'you and 1 others');
      expect(seen, [1]);
    });

    test('still gets its number written by the formatter', () {
      expect(
        Pattern.parse(
          items,
        ).format({'count': 1200}, broken, formatNumber: (n) => '<$n>'),
        '<1200> items',
      );
    });

    test('does not stop the rest of the message', () {
      const source =
          'A {a, plural, one {x} other {y}} B '
          '{b, plural, one {x} other {y}} C {name}';
      expect(
        Pattern.parse(source).format({'a': 1, 'b': 11, 'name': 'Z'}, upToTen),
        'A x B y C Z',
      );
    });

    test('inside another case costs only its own choice', () {
      const source =
          '{kind, select, cart {{n, plural, one {# thing} '
          'other {# things}} in the cart} other {nothing}}';
      expect(
        Pattern.parse(source).format({'kind': 'cart', 'n': 12}, upToTen),
        '12 things in the cart',
      );
    });

    test('an error is caught like an exception', () {
      String rule(num n) => <String>[][n.toInt()];
      expect(Pattern.parse(items).format({'count': 3}, rule), '3 items');
    });
  });

  group('an ordinal rule that throws', () {
    test('gives the other case', () {
      final message = Pattern.parse(place);
      expect(
        message.format({'n': 1}, pluralRuleFor('en'), ordinalRule: broken),
        '1th',
      );
    });

    test('leaves the plural of the same message alone', () {
      const source = '{n, plural, one {# try} other {# tries}}, $place';
      expect(
        Pattern.parse(
          source,
        ).format({'n': 1}, pluralRuleFor('en'), ordinalRule: broken),
        '1 try, 1th',
      );
    });

    test('and a plural rule that throws leaves the ordinal alone', () {
      const source = '{n, plural, one {# try} other {# tries}}, $place';
      expect(
        Pattern.parse(
          source,
        ).format({'n': 1}, broken, ordinalRule: ordinalRuleFor('en')),
        '1 tries, 1st',
      );
    });
  });

  group('a rule that names a case the message does not have', () {
    test('gives the other case', () {
      expect(
        Pattern.parse(items).format({'count': 4}, (n) => 'few'),
        '4 items',
      );
      expect(
        Pattern.parse(items).format({'count': 4}, (n) => 'plenty'),
        '4 items',
      );
    });
  });

  group('Localizer.t', () {
    Localizer localizer({
      Map<String, PluralRule> pluralRules = const {},
      Map<String, PluralRule> ordinalRules = const {},
      void Function(String key, String locale)? onMissing,
    }) => Localizer(
      locale: 'xx',
      messages: {
        'en': {'items': items, 'place': place},
        'xx': {'items': '{count, plural, one {# xa} other {# xas}}'},
      },
      pluralRules: pluralRules,
      ordinalRules: ordinalRules,
      onMissing: onMissing,
    );

    test('does not throw when the rule of the app does', () {
      final l10n = localizer(pluralRules: {'xx': upToTen});
      expect(l10n.t('items', args: {'count': 1}), '1 xa');
      expect(l10n.t('items', args: {'count': 11}), '11 xas');
    });

    test('a rule that throws does not reach the fallback text', () {
      final l10n = localizer(
        pluralRules: {'xx': broken},
        ordinalRules: {'xx': broken},
      );
      // The English message is counted the English way.
      expect(l10n.t('place', args: {'n': 2}), '2nd');
    });

    test('does not throw when the ordinal rule of the app does', () {
      final l10n = localizer(ordinalRules: {'en': broken});
      expect(l10n.t('place', args: {'n': 2}), '2th');
    });

    test('the next message is counted again', () {
      var calls = 0;
      final l10n = localizer(
        pluralRules: {
          'xx': (n) {
            calls++;
            if (calls == 1) throw StateError('first call');
            return n == 1 ? 'one' : 'other';
          },
        },
      );
      expect(l10n.t('items', args: {'count': 1}), '1 xas');
      expect(l10n.t('items', args: {'count': 1}), '1 xa');
    });

    test('returns the key when onMissing throws', () {
      final seen = <String>[];
      final l10n = localizer(
        onMissing: (key, locale) {
          seen.add('$locale/$key');
          throw StateError('the report failed');
        },
      );
      expect(l10n.t('nowhere'), 'nowhere');
      expect(l10n.t('nowhere.else'), 'nowhere.else');
      expect(seen, ['xx/nowhere', 'xx/nowhere.else']);
    });

    test('onMissing is not called for a key that has a message', () {
      final l10n = localizer(
        onMissing: (key, locale) => throw StateError('not missing'),
      );
      expect(l10n.t('items', args: {'count': 2}), '2 xas');
      expect(l10n.t('place', args: {'n': 1}), '1st');
    });
  });

  group('an update', () {
    test('with a plural is accepted while the rule throws', () {
      final l10n = Localizer(
        locale: 'xx',
        messages: {
          'en': {'items': items},
        },
        pluralRules: {'xx': broken},
      );
      final report = l10n.update('xx', {
        'items': '{count, plural, one {# xa} other {# xas}}',
      });
      expect(report.rejected, isEmpty);
      expect(l10n.t('items', args: {'count': 1}), '1 xas');
    });
  });
}
