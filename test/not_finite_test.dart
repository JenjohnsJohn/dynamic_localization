import 'package:dynamic_localization/dynamic_localization.dart';
import 'package:test/test.dart';

/// `t` never throws. Compiled to JavaScript it did for infinity: every
/// whole number is an `int` there, `double.infinity is int` is true, and the
/// number was truncated to be written. These run on the VM and, in CI,
/// compiled to JavaScript (`dart test -p node`), with the same answers.
void main() {
  const infinite = [double.infinity, double.negativeInfinity];
  const notFinite = [...infinite, double.nan];

  Localizer localizer({String Function(num value)? formatNumber}) => Localizer(
    locale: 'en',
    messages: const {
      'en': {
        'cart': '{n, plural, =0 {nothing} one {# item} other {# items}}',
        'place': '{n, selectordinal, one {#st} two {#nd} other {#th}}',
        'price': '<{n, number}>',
        'left': '{n, plural, offset:1 one {you and # more} other {# more}}',
      },
    },
    formatNumber: formatNumber == null
        ? null
        : (value, locale) => formatNumber(value),
  );

  group('a number that is not finite', () {
    test('takes the other case of a plural', () {
      final l10n = localizer();
      expect(l10n.t('cart', args: {'n': double.infinity}), 'Infinity items');
      expect(
        l10n.t('cart', args: {'n': double.negativeInfinity}),
        '-Infinity items',
      );
      expect(l10n.t('cart', args: {'n': double.nan}), 'NaN items');
    });

    test('takes the other case of a selectordinal', () {
      final l10n = localizer();
      expect(l10n.t('place', args: {'n': double.infinity}), 'Infinityth');
      expect(l10n.t('place', args: {'n': double.nan}), 'NaNth');
    });

    test('is written as Dart prints it by {n, number}', () {
      final l10n = localizer();
      expect(l10n.t('price', args: {'n': double.infinity}), '<Infinity>');
      expect(
        l10n.t('price', args: {'n': double.negativeInfinity}),
        '<-Infinity>',
      );
      expect(l10n.t('price', args: {'n': double.nan}), '<NaN>');
    });

    test('stays what it is behind an offset', () {
      final l10n = localizer();
      expect(l10n.t('left', args: {'n': double.infinity}), 'Infinity more');
      expect(
        l10n.t('left', args: {'n': double.negativeInfinity}),
        '-Infinity more',
      );
    });

    test('reaches formatNumber as it is, not truncated', () {
      final seen = <num>[];
      final l10n = localizer(
        formatNumber: (value) {
          seen.add(value);
          return '[$value]';
        },
      );
      for (final n in notFinite) {
        l10n.t('price', args: {'n': n});
      }
      expect(seen, hasLength(3));
      expect(seen[0], double.infinity);
      expect(seen[1], double.negativeInfinity);
      expect(seen[2], isNaN);
      expect(l10n.t('price', args: {'n': double.infinity}), '<[Infinity]>');
    });

    test('is written plainly when formatNumber throws for it', () {
      final l10n = localizer(formatNumber: (value) => throw StateError('no'));
      expect(l10n.t('price', args: {'n': double.infinity}), '<Infinity>');
      expect(l10n.t('cart', args: {'n': double.nan}), 'NaN items');
    });

    test('asks missingPluralCases for nothing', () {
      final l10n = localizer();
      expect(l10n.missingPluralCases('en', numbers: notFinite), isEmpty);
    });
  });

  group('next to it, nothing changed', () {
    test('a whole double is written without a fraction in a plural', () {
      final l10n = localizer();
      expect(l10n.t('cart', args: {'n': 1.0}), '1 item');
      expect(l10n.t('cart', args: {'n': 0.0}), 'nothing');
      expect(l10n.t('cart', args: {'n': -0.0}), 'nothing');
      expect(l10n.t('place', args: {'n': 2.0}), '2nd');
    });

    test('a fraction keeps its digits', () {
      final l10n = localizer();
      expect(l10n.t('cart', args: {'n': 2.5}), '2.5 items');
      expect(l10n.t('price', args: {'n': -0.25}), '<-0.25>');
    });

    test('an int is written as it is', () {
      final l10n = localizer();
      expect(l10n.t('cart', args: {'n': 1}), '1 item');
      expect(l10n.t('price', args: {'n': -1200}), '<-1200>');
    });
  });
}
