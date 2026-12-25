import 'package:dynamic_localization/dynamic_localization.dart';
import 'package:test/test.dart';

Localizer build({String fallbackLocale = 'en'}) => Localizer(
  locale: 'de-AT',
  fallbackLocale: fallbackLocale,
  messages: {
    'en': {
      'greeting': 'Hello {name}!',
      'cart': {
        'items': '{count, plural, one{# item} other{# items}}',
        'total': 'Total: {amount}',
        'checkout': 'Check out',
      },
      'route': '{from} to {to}',
    },
    'de': {
      'greeting': 'Hallo {nmae}!',
      'cart': {
        'items': '{count, plural, one{# Artikel} other{# Artikel}}',
        'total': 'Summe',
        'checkout': 'Zur Kasse, {name}',
        'sum': 'Summe: {betrag}',
      },
      'route': '{to} von {from}',
    },
    'de-AT': {'greeting': 'Servus {name}!', 'route': 'Nach {to}'},
  },
);

void main() {
  group('differingArguments', () {
    test('lists a message with another argument name', () {
      expect(
        build().differingArguments('de')['greeting'],
        'Arguments {nmae} differ from {name} in en',
      );
    });

    test('lists a message that leaves an argument out', () {
      expect(
        build().differingArguments('de')['cart.total'],
        'Arguments {} differ from {amount} in en',
      );
    });

    test('lists a message with an argument the fallback does not have', () {
      expect(
        build().differingArguments('de')['cart.checkout'],
        'Arguments {name} differ from {} in en',
      );
    });

    test('lists a message that has one argument of two', () {
      expect(build().differingArguments('de-AT'), {
        'route': 'Arguments {to} differ from {from, to} in en',
      });
    });

    test('lists exactly these, in the order of the messages', () {
      expect(build().differingArguments('de').keys.toList(), [
        'greeting',
        'cart.total',
        'cart.checkout',
      ]);
    });

    test('the same arguments in another order are fine', () {
      expect(build().differingArguments('de'), isNot(contains('route')));
    });

    test('leaves out a key the fallback locale does not have', () {
      final l10n = build();
      expect(l10n.differingArguments('de'), isNot(contains('cart.sum')));
      expect(l10n.extraKeys('de'), {'cart.sum'});
    });

    test('looks at exactly the locale, not at its parents', () {
      final l10n = build();
      expect(l10n.differingArguments('de-AT').keys, ['route']);
      expect(l10n.differingArguments('de-CH'), isEmpty);
    });

    test('is empty for the fallback locale', () {
      expect(build().differingArguments('en'), isEmpty);
    });

    test('is empty for a locale without messages', () {
      expect(build().differingArguments('fr'), isEmpty);
    });

    test('reads the locale as the constructor does', () {
      final l10n = build();
      expect(l10n.differingArguments('de_at').keys, ['route']);
      expect(l10n.differingArguments(' DE-AT ').keys, ['route']);
      expect(l10n.differingArguments(' EN '), isEmpty);
    });

    test('does not depend on the current locale', () {
      final l10n = build()..locale = 'en';
      expect(l10n.differingArguments('de'), hasLength(3));
    });

    test('follows another fallback locale', () {
      final l10n = build(fallbackLocale: 'de');
      expect(l10n.differingArguments('de'), isEmpty);
      expect(l10n.differingArguments('en'), {
        'greeting': 'Arguments {name} differ from {nmae} in de',
        'cart.total': 'Arguments {amount} differ from {} in de',
        'cart.checkout': 'Arguments {} differ from {name} in de',
      });
      expect(l10n.differingArguments('de-AT'), {
        'greeting': 'Arguments {name} differ from {nmae} in de',
        'route': 'Arguments {to} differ from {from, to} in de',
      });
    });

    test('is empty when the fallback locale has no messages', () {
      final l10n = Localizer(
        locale: 'de',
        messages: {
          'de': {'greeting': 'Hallo {name}'},
        },
      );
      expect(l10n.differingArguments('de'), isEmpty);
    });

    test('says what the page shows for such a message', () {
      final l10n = build()..locale = 'de';
      expect(l10n.t('greeting', args: {'name': 'Mia'}), 'Hallo {nmae}!');
      expect(l10n.t('cart.total', args: {'amount': '12 €'}), 'Summe');
    });
  });

  group('differingArguments compares names', () {
    Localizer of(String en, String de) => Localizer(
      locale: 'de',
      messages: {
        'en': {'k': en},
        'de': {'k': de},
      },
    );

    test('an argument used twice counts once', () {
      expect(of('{a}', '{a} und {a}').differingArguments('de'), isEmpty);
    });

    test('an argument in one plural case only counts', () {
      final l10n = of(
        '{n, plural, one{# file of {owner}} other{# files of {owner}}}',
        '{n, plural, one{# Datei} other{# Dateien von {owner}}}',
      );
      expect(l10n.differingArguments('de'), isEmpty);
    });

    test('a plural without an argument of the other cases is listed', () {
      final l10n = of(
        '{n, plural, one{# file of {owner}} other{# files of {owner}}}',
        '{n, plural, one{# Datei} other{# Dateien}}',
      );
      expect(l10n.differingArguments('de'), {
        'k': 'Arguments {n} differ from {n, owner} in en',
      });
    });

    test('the kind of an argument does not count', () {
      expect(of('{n, number} km', '{n} km').differingArguments('de'), isEmpty);
      expect(
        of(
          '{n, plural, one{# day} other{# days}}',
          '{n} Tage',
        ).differingArguments('de'),
        isEmpty,
      );
    });

    test('the argument of a select counts', () {
      final l10n = of('{who, select, me{My} other{Their}} order', 'Bestellung');
      expect(l10n.differingArguments('de'), {
        'k': 'Arguments {} differ from {who} in en',
      });
    });

    test('a name in quoted text is not an argument', () {
      expect(of("Type '{name}'", 'Tippe {name}').differingArguments('de'), {
        'k': 'Arguments {name} differ from {} in en',
      });
    });

    test('names are compared as written', () {
      expect(of('{name}', '{Name}').differingArguments('de'), {
        'k': 'Arguments {Name} differ from {name} in en',
      });
    });
  });

  group('differingArguments and updates', () {
    test('gives the sentence an update is rejected with', () {
      final l10n = build();
      final report = l10n.update('fr', {'greeting': 'Salut {nmae} !'});
      expect(
        report.rejected['greeting'],
        build().differingArguments('de')['greeting'],
      );
    });

    test('an update of the locale that is rejected changes nothing', () {
      final l10n = build();
      final before = l10n.differingArguments('de');
      final report = l10n.update('de', {'route': 'Nach {to}'});
      expect(report.rejected.keys, ['route']);
      expect(l10n.differingArguments('de'), before);
    });

    test('an update of the locale can repair a message', () {
      final l10n = build();
      l10n.update('de', {'greeting': 'Hallo {name}!'});
      expect(l10n.differingArguments('de').keys, [
        'cart.total',
        'cart.checkout',
      ]);
    });

    test('a revert brings the shipped mistake back', () {
      final l10n = build();
      l10n.update('de', {'greeting': 'Hallo {name}!'});
      l10n.revert('de');
      expect(l10n.differingArguments('de'), contains('greeting'));
    });

    test('an update of the fallback locale can put translations off', () {
      final l10n = build();
      expect(l10n.differingArguments('de'), isNot(contains('route')));
      final report = l10n.update('en', {'route': '{from} to {to} via {stop}'});
      expect(report.rejected, isEmpty);
      expect(l10n.differingArguments('de')['route'], contains('{from, to}'));
      expect(l10n.differingArguments('de-AT')['route'], contains('{to}'));
    });

    test('an update of the fallback locale can adopt a translation', () {
      final l10n = build();
      l10n.update('en', {'greeting': 'Hello {nmae}!'});
      expect(l10n.differingArguments('de'), isNot(contains('greeting')));
      expect(l10n.differingArguments('de-AT'), contains('greeting'));
    });

    test('a downloaded key the fallback gets later is checked', () {
      final l10n = build();
      l10n.update('de', {'promo': 'Neu für {name}'});
      expect(l10n.differingArguments('de'), isNot(contains('promo')));
      l10n.update('en', {'promo': 'New'});
      expect(
        l10n.differingArguments('de')['promo'],
        'Arguments {name} differ from {} in en',
      );
    });

    test('a key taken back from the fallback locale is checked no more', () {
      final l10n = build();
      l10n.update('de', {'promo': 'Neu für {name}'});
      l10n.update('en', {'promo': 'New'});
      l10n.update('en', const {}, removed: ['promo']);
      expect(l10n.differingArguments('de'), isNot(contains('promo')));
    });

    test('a saved update is checked after a restart as well', () {
      final store = MemoryUpdateStore();
      Localizer start() => Localizer(
        locale: 'de',
        messages: const {
          'en': {'route': '{from} to {to}'},
          'de': {'route': '{from} nach {to}'},
        },
        store: store,
      );
      start().update('en', {'route': 'To {to}'});
      expect(start().differingArguments('de'), {
        'route': 'Arguments {from, to} differ from {to} in en',
      });
    });

    test('calls neither onMissing nor a rule nor formatNumber', () {
      var calls = 0;
      final l10n = Localizer(
        locale: 'de',
        messages: const {
          'en': {'k': '{n, plural, one{#} other{#}} {x}'},
          'de': {'k': '{n, plural, one{#} other{#}}'},
        },
        pluralRules: {
          'de': (n) {
            calls++;
            return 'other';
          },
        },
        onMissing: (key, locale) => calls++,
        formatNumber: (n, locale) {
          calls++;
          return '$n';
        },
      );
      expect(l10n.differingArguments('de').keys, ['k']);
      expect(calls, 0);
    });

    test('the answer is a copy', () {
      final l10n = build();
      l10n.differingArguments('de').clear();
      expect(l10n.differingArguments('de'), hasLength(3));
    });
  });
}
