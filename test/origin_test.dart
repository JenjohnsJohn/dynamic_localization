import 'package:dynamic_localization/dynamic_localization.dart';
import 'package:test/test.dart';

const shipped = <String, Map<String, Object?>>{
  'en': {
    'hello': 'Hello',
    'cart': {'checkout': 'Checkout', 'empty': 'Your cart is empty'},
    'items': '{count, plural, one {# item} other {# items}}',
  },
  'de': {
    'hello': 'Hallo',
    'cart': {'checkout': 'Zur Kasse'},
  },
  'de-AT': {'hello': 'Servus'},
};

Localizer localizer(
  String locale, {
  String fallbackLocale = 'en',
  UpdateStore? store,
  void Function(String key, String locale)? onMissing,
  Map<String, PluralRule> pluralRules = const {},
}) => Localizer(
  locale: locale,
  fallbackLocale: fallbackLocale,
  messages: shipped,
  store: store,
  onMissing: onMissing,
  pluralRules: pluralRules,
);

const origin = MessageOrigin.new;

void main() {
  group('originOf – the locale', () {
    test('is the reader\'s own when it has the key', () {
      expect(
        localizer('de-AT').originOf('hello'),
        origin(locale: 'de-at', fallback: false, updated: false),
      );
    });

    test('is the parent when only the parent has the key', () {
      expect(
        localizer('de-AT').originOf('cart.checkout'),
        origin(locale: 'de', fallback: false, updated: false),
      );
    });

    test('is the fallback locale when neither has it, and says so', () {
      expect(
        localizer('de-AT').originOf('cart.empty'),
        origin(locale: 'en', fallback: true, updated: false),
      );
      expect(
        localizer('de').originOf('items'),
        origin(locale: 'en', fallback: true, updated: false),
      );
    });

    test('is written like locale, however the reader\'s was passed', () {
      expect(localizer('de_AT').originOf('hello')!.locale, 'de-at');
      expect(localizer(' DE-at ').originOf('cart.checkout')!.locale, 'de');
    });

    test('goes through every parent of a long locale', () {
      final l10n = localizer('de-AT-x-vienna');
      expect(l10n.originOf('hello')!.locale, 'de-at');
      expect(l10n.originOf('cart.checkout')!.locale, 'de');
      expect(l10n.originOf('hello')!.fallback, isFalse);
    });

    test('is the locale t takes the text from', () {
      final l10n = localizer('de-AT');
      for (final key in ['hello', 'cart.checkout', 'cart.empty', 'items']) {
        final from = l10n.originOf(key)!.locale;
        final same = localizer(from);
        expect(
          l10n.t(key, args: {'count': 2}),
          same.t(key, args: {'count': 2}),
          reason: key,
        );
        expect(same.originOf(key)!.locale, from, reason: key);
      }
    });

    test('follows the locale when it is set', () {
      final l10n = localizer('de');
      expect(l10n.originOf('hello')!.locale, 'de');
      l10n.locale = 'de-AT';
      expect(l10n.originOf('hello')!.locale, 'de-at');
      l10n.locale = 'fr';
      expect(
        l10n.originOf('hello'),
        origin(locale: 'en', fallback: true, updated: false),
      );
    });
  });

  group('originOf – fallback', () {
    test('is false for a reader of the fallback locale', () {
      expect(
        localizer('en').originOf('hello'),
        origin(locale: 'en', fallback: false, updated: false),
      );
    });

    test('is false for a child of the fallback locale', () {
      expect(
        localizer('en-GB').originOf('hello'),
        origin(locale: 'en', fallback: false, updated: false),
      );
    });

    test('is false for a parent\'s text when the fallback is the parent', () {
      final l10n = localizer('de-AT', fallbackLocale: 'de');
      expect(l10n.originOf('cart.checkout')!.fallback, isFalse);
    });

    test('is true for a locale without any message', () {
      final at = localizer('fr').originOf('cart.checkout')!;
      expect(at.locale, 'en');
      expect(at.fallback, isTrue);
    });

    test('follows another fallback locale', () {
      final l10n = localizer('fr', fallbackLocale: 'de-AT');
      expect(
        l10n.originOf('hello'),
        origin(locale: 'de-at', fallback: true, updated: false),
      );
      // The fallback locale's parents are not searched for a reader of
      // another language, by t and so by originOf.
      expect(l10n.t('cart.checkout'), 'cart.checkout');
      expect(l10n.originOf('cart.checkout'), isNull);
    });
  });

  group('originOf – a key without a message', () {
    test('is null, as t returns the key', () {
      final l10n = localizer('de');
      expect(l10n.originOf('nowhere'), isNull);
      expect(l10n.originOf(''), isNull);
      expect(l10n.t('nowhere'), 'nowhere');
    });

    test('is null for a group of messages', () {
      expect(localizer('de').originOf('cart'), isNull);
    });

    test('is null without messages', () {
      expect(Localizer(locale: 'en').originOf('hello'), isNull);
    });

    test('does not call onMissing', () {
      final missing = <String>[];
      final l10n = localizer('de', onMissing: (key, _) => missing.add(key));
      expect(l10n.originOf('nowhere'), isNull);
      expect(missing, isEmpty);
      l10n.t('nowhere');
      expect(missing, ['nowhere']);
    });

    test('agrees with has', () {
      final l10n = localizer('de-AT');
      for (final key in ['hello', 'cart.empty', 'cart', 'nowhere']) {
        expect(l10n.originOf(key) != null, l10n.has(key), reason: key);
      }
    });
  });

  group('originOf – updated', () {
    test('is true for a text an update replaced', () {
      final l10n = localizer('de');
      l10n.update('de', {'hello': 'Guten Tag'});
      expect(
        l10n.originOf('hello'),
        origin(locale: 'de', fallback: false, updated: true),
      );
      expect(l10n.originOf('cart.checkout')!.updated, isFalse);
    });

    test('is true for a key an update added, in the locale it was added', () {
      final l10n = localizer('de-AT');
      expect(l10n.originOf('cart.empty')!.locale, 'en');
      l10n.update('de', {
        'cart': {'empty': 'Dein Warenkorb ist leer'},
      });
      expect(
        l10n.originOf('cart.empty'),
        origin(locale: 'de', fallback: false, updated: true),
      );
    });

    test('is about the locale the text is in, not another one', () {
      final l10n = localizer('de-AT');
      l10n.update('de', {'hello': 'Guten Tag'});
      l10n.update('en', {'hello': 'Hi'});
      // de-AT has its own shipped hello; the updates are behind it.
      expect(
        l10n.originOf('hello'),
        origin(locale: 'de-at', fallback: false, updated: false),
      );
      l10n.locale = 'fr';
      expect(
        l10n.originOf('hello'),
        origin(locale: 'en', fallback: true, updated: true),
      );
    });

    test('is true when the update brought the same words', () {
      final l10n = localizer('de');
      l10n.update('de', {'hello': 'Hallo'});
      expect(l10n.originOf('hello')!.updated, isTrue);
    });

    test('stays false for a rejected message', () {
      final l10n = localizer('de');
      final report = l10n.update('de', {'hello': 'Hallo {name}'});
      expect(report.rejected, contains('hello'));
      expect(l10n.originOf('hello')!.updated, isFalse);
    });

    test('is false again after a revert of the key', () {
      final l10n = localizer('de');
      l10n.update('de', {
        'hello': 'Guten Tag',
        'cart': {'checkout': 'Kasse'},
      });
      l10n.revert('de', keys: ['hello']);
      expect(l10n.originOf('hello')!.updated, isFalse);
      expect(l10n.originOf('cart.checkout')!.updated, isTrue);
      l10n.revert('de');
      expect(l10n.originOf('cart.checkout')!.updated, isFalse);
    });

    test('moves back to the fallback when an added key is reverted', () {
      final l10n = localizer('de');
      l10n.update('de', {'items': '{count, plural, other {# Artikel}}'});
      expect(l10n.originOf('items')!.locale, 'de');
      l10n.revert('de');
      expect(
        l10n.originOf('items'),
        origin(locale: 'en', fallback: true, updated: false),
      );
    });

    test('is true for a text the store gave back at the start', () {
      final store = MemoryUpdateStore();
      localizer('de', store: store).update('de', {'hello': 'Guten Tag'});
      final next = localizer('de', store: store);
      expect(next.t('hello'), 'Guten Tag');
      expect(next.originOf('hello')!.updated, isTrue);
      expect(next.originOf('cart.checkout')!.updated, isFalse);
    });

    test('is false when the saved updates were left out for the build', () {
      final store = MemoryUpdateStore();
      Localizer(
        locale: 'de',
        messages: shipped,
        store: store,
        build: '1',
      ).update('de', {'hello': 'Guten Tag'});
      final next = Localizer(
        locale: 'de',
        messages: shipped,
        store: store,
        build: '2',
      );
      expect(next.originOf('hello')!.updated, isFalse);
    });
  });

  group('originOf – nothing else happens', () {
    test('does not fire changes', () async {
      final l10n = localizer('de');
      var fired = 0;
      final subscription = l10n.changes.listen((_) => fired++);
      l10n.originOf('hello');
      l10n.originOf('nowhere');
      await Future<void>.delayed(Duration.zero);
      expect(fired, 0);
      await subscription.cancel();
    });

    test('does not ask a plural rule', () {
      var asked = 0;
      final l10n = localizer(
        'de',
        pluralRules: {
          'en': (n) {
            asked++;
            throw StateError('no rule');
          },
        },
      );
      expect(l10n.originOf('items')!.locale, 'en');
      expect(asked, 0);
    });

    test('gives the same answer twice', () {
      final l10n = localizer('de-AT');
      expect(l10n.originOf('hello'), l10n.originOf('hello'));
    });
  });

  group('MessageOrigin', () {
    test('is equal by its three fields', () {
      const a = MessageOrigin(locale: 'de', fallback: false, updated: true);
      expect(a, origin(locale: 'de', fallback: false, updated: true));
      expect(
        a.hashCode,
        origin(locale: 'de', fallback: false, updated: true).hashCode,
      );
      expect(a, isNot(origin(locale: 'en', fallback: false, updated: true)));
      expect(a, isNot(origin(locale: 'de', fallback: true, updated: true)));
      expect(a, isNot(origin(locale: 'de', fallback: false, updated: false)));
      expect(a == Object(), isFalse);
    });

    test('prints what it holds', () {
      expect(
        origin(locale: 'de', fallback: false, updated: false).toString(),
        'MessageOrigin(de)',
      );
      expect(
        origin(locale: 'en', fallback: true, updated: false).toString(),
        'MessageOrigin(en, fallback)',
      );
      expect(
        origin(locale: 'de', fallback: false, updated: true).toString(),
        'MessageOrigin(de, updated)',
      );
      expect(
        origin(locale: 'en', fallback: true, updated: true).toString(),
        'MessageOrigin(en, fallback, updated)',
      );
    });
  });
}
