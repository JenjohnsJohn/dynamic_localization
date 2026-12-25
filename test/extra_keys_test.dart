import 'package:dynamic_localization/dynamic_localization.dart';
import 'package:test/test.dart';

Localizer build({String fallbackLocale = 'en'}) => Localizer(
  locale: 'de-AT',
  fallbackLocale: fallbackLocale,
  messages: {
    'en': {
      'greeting': 'Hello {name}!',
      'cart': {'checkout': 'Check out', 'total': 'Total'},
    },
    'de': {
      'greeting': 'Hallo {name}!',
      'cart': {'checkout': 'Zur Kasse', 'sum': 'Summe'},
      'legacy': {'banner': 'Nur heute'},
    },
    'de-AT': {'greeting': 'Servus {name}!', 'cart.bag': 'Sackerl'},
  },
);

void main() {
  group('extraKeys', () {
    test('lists the keys of a locale that the fallback locale lacks', () {
      expect(build().extraKeys('de'), {'cart.sum', 'legacy.banner'});
    });

    test('keeps the order of the locale\'s messages', () {
      expect(build().extraKeys('de').toList(), ['cart.sum', 'legacy.banner']);
    });

    test('looks at exactly the locale, not at its parents', () {
      final l10n = build();
      expect(l10n.extraKeys('de-AT'), {'cart.bag'});
      expect(l10n.extraKeys('de-CH'), isEmpty);
    });

    test('is empty for the fallback locale', () {
      expect(build().extraKeys('en'), isEmpty);
    });

    test('is empty for a locale without messages', () {
      expect(build().extraKeys('fr'), isEmpty);
    });

    test('reads the locale as the constructor does', () {
      final l10n = build();
      expect(l10n.extraKeys('de_at'), {'cart.bag'});
      expect(l10n.extraKeys(' DE-AT '), {'cart.bag'});
    });

    test('does not depend on the current locale', () {
      final l10n = build()..locale = 'en';
      expect(l10n.extraKeys('de'), {'cart.sum', 'legacy.banner'});
    });

    test('follows another fallback locale', () {
      final l10n = build(fallbackLocale: 'de');
      expect(l10n.extraKeys('en'), {'cart.total'});
      expect(l10n.extraKeys('de'), isEmpty);
      expect(l10n.extraKeys('de-AT'), {'cart.bag'});
    });

    test('lists every key when the fallback locale has no messages', () {
      final l10n = Localizer(
        locale: 'de',
        messages: {
          'de': {'greeting': 'Hallo'},
        },
      );
      expect(l10n.extraKeys('de'), {'greeting'});
    });

    test('is the other half of missingKeys', () {
      final l10n = build();
      expect(l10n.missingKeys('de'), {'cart.total'});
      expect(l10n.extraKeys('de'), {'cart.sum', 'legacy.banner'});
    });

    test('a key that is only extra is shown to its own readers alone', () {
      final l10n = build();
      expect(l10n.t('cart.sum'), 'Summe');
      l10n.locale = 'en';
      expect(l10n.t('cart.sum'), 'cart.sum');
    });
  });

  group('extraKeys and updates', () {
    test('a key an update brought counts', () {
      final l10n = build();
      l10n.update('de', {'promo.banner': 'Neu'});
      expect(l10n.extraKeys('de'), {
        'cart.sum',
        'legacy.banner',
        'promo.banner',
      });
    });

    test('a key an update took away again is gone', () {
      final l10n = build();
      l10n.update('de', {'promo.banner': 'Neu'});
      l10n.update('de', const {}, removed: ['promo.banner']);
      expect(l10n.extraKeys('de'), {'cart.sum', 'legacy.banner'});
    });

    test('a revert takes the downloaded keys out and leaves the shipped', () {
      final l10n = build();
      l10n.update('de', {'promo.banner': 'Neu', 'cart.sum': 'Gesamt'});
      l10n.revert('de');
      expect(l10n.extraKeys('de'), {'cart.sum', 'legacy.banner'});
      expect(l10n.t('cart.sum'), 'Summe');
    });

    test('an update of the fallback locale can adopt a key', () {
      final l10n = build();
      l10n.update('en', {'cart.sum': 'Sum'});
      expect(l10n.extraKeys('de'), {'legacy.banner'});
    });

    test('a rejected message does not count', () {
      final l10n = build();
      final report = l10n.update('de', {'promo.banner': 'Neu {'});
      expect(report.rejected.keys, ['promo.banner']);
      expect(l10n.extraKeys('de'), {'cart.sum', 'legacy.banner'});
    });

    test('an update for a new locale is listed under that locale', () {
      final l10n = build();
      l10n.update('fr', {'greeting': 'Salut {name} !', 'promo.banner': 'Neuf'});
      expect(l10n.extraKeys('fr'), {'promo.banner'});
    });

    test('a saved update counts after a restart', () {
      final store = MemoryUpdateStore();
      final first = Localizer(
        locale: 'de',
        messages: const {
          'en': {'greeting': 'Hello'},
          'de': {'greeting': 'Hallo'},
        },
        store: store,
      );
      first.update('de', {'promo.banner': 'Neu'});
      final second = Localizer(
        locale: 'de',
        messages: const {
          'en': {'greeting': 'Hello'},
          'de': {'greeting': 'Hallo'},
        },
        store: store,
      );
      expect(second.extraKeys('de'), {'promo.banner'});
    });

    test('calls neither onMissing nor a rule', () {
      var calls = 0;
      final l10n = Localizer(
        locale: 'de',
        messages: const {
          'en': {'greeting': 'Hello'},
          'de': {'old': '{n, plural, one{#} other{#}}'},
        },
        pluralRules: {
          'de': (n) {
            calls++;
            return 'other';
          },
        },
        onMissing: (key, locale) => calls++,
      );
      expect(l10n.extraKeys('de'), {'old'});
      expect(calls, 0);
    });
  });
}
