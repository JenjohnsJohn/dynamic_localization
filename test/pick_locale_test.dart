import 'package:dynamic_localization/dynamic_localization.dart';
import 'package:test/test.dart';

Localizer localizer({
  Map<String, Map<String, Object?>> messages = const {
    'en': {'hello': 'Hello'},
    'de': {'hello': 'Hallo'},
    'pt-BR': {'hello': 'Olá'},
    'pt-PT': {'hello': 'Olá'},
    'zh-Hant': {'hello': '你好'},
  },
  String fallbackLocale = 'en',
  UpdateStore? store,
}) => Localizer(
  locale: fallbackLocale,
  fallbackLocale: fallbackLocale,
  messages: messages,
  store: store,
);

void main() {
  group('locales', () {
    test('lists the locales with messages, sorted and written like locale', () {
      expect(localizer().locales, ['de', 'en', 'pt-br', 'pt-pt', 'zh-hant']);
    });

    test('is empty without messages', () {
      expect(Localizer(locale: 'en').locales, isEmpty);
    });

    test('leaves out a locale whose map is empty', () {
      final l10n = localizer(
        messages: {
          'en': {'hello': 'Hello'},
          'fr': {},
          'it': {'group': <String, Object?>{}},
        },
      );
      expect(l10n.locales, ['en']);
    });

    test('gains a locale an update brings', () {
      final l10n = localizer();
      l10n.update('fr_CA', {'hello': 'Allo'});
      expect(l10n.locales, contains('fr-ca'));
      expect(l10n.locales, hasLength(6));
    });

    test('does not gain a locale whose update was rejected', () {
      final l10n = localizer();
      l10n.update('fr', {'hello': 'Bonjour {'});
      expect(l10n.locales, isNot(contains('fr')));
    });

    test('does not gain a locale that only got a version', () {
      final l10n = localizer();
      l10n.update('fr', const {}, version: '3');
      expect(l10n.versionOf('fr'), '3');
      expect(l10n.locales, isNot(contains('fr')));
    });

    test('loses a locale whose only messages were taken back', () {
      final l10n = localizer();
      l10n.update('fr', {'hello': 'Bonjour'});
      expect(l10n.locales, contains('fr'));
      l10n.revert('fr');
      expect(l10n.locales, isNot(contains('fr')));
    });

    test('keeps a shipped locale after a revert', () {
      final l10n = localizer();
      l10n.update('de', {'hello': 'Servus'});
      l10n.revert('de');
      expect(l10n.locales, contains('de'));
    });

    test('has the locales a store brought back', () {
      final store = MemoryUpdateStore();
      localizer(store: store).update('fr', {'hello': 'Bonjour'});
      expect(localizer(store: store).locales, contains('fr'));
    });

    test('cannot be changed and is a copy', () {
      final l10n = localizer();
      final before = l10n.locales;
      expect(() => before.add('xx'), throwsUnsupportedError);
      l10n.update('fr', {'hello': 'Bonjour'});
      expect(before, isNot(contains('fr')));
    });
  });

  group('pickLocale', () {
    test('takes a locale that has messages', () {
      expect(localizer().pickLocale(['de']), 'de');
    });

    test('writes the answer like locale', () {
      expect(localizer().pickLocale(['pt_BR']), 'pt-br');
      expect(localizer().pickLocale([' DE ']), 'de');
    });

    test('keeps the reader\'s region when the parent has the messages', () {
      expect(localizer().pickLocale(['de-CH']), 'de-ch');
      expect(localizer().pickLocale(['en-GB']), 'en-gb');
    });

    test('goes up more than one step', () {
      expect(localizer().pickLocale(['zh-Hant-TW']), 'zh-hant-tw');
    });

    test('takes another locale of the language when the parent has none', () {
      expect(localizer().pickLocale(['pt']), 'pt-br');
      expect(localizer().pickLocale(['pt-AO']), 'pt-br');
      expect(localizer().pickLocale(['zh-CN']), 'zh-hant');
    });

    test('prefers the exact locale over its neighbours', () {
      expect(localizer().pickLocale(['pt-PT']), 'pt-pt');
    });

    test('does not take a language that only starts with the same letters', () {
      final l10n = localizer(
        messages: {
          'en': {'hello': 'Hello'},
          'deu': {'hello': 'Hallo'},
          'fil-PH': {'hello': 'Kumusta'},
        },
      );
      expect(l10n.pickLocale(['de']), 'en');
      expect(l10n.pickLocale(['de-AT']), 'en');
      expect(l10n.pickLocale(['fi']), 'en');
      expect(l10n.pickLocale(['fil']), 'fil-ph');
    });

    test('tries the languages in the reader\'s order', () {
      expect(localizer().pickLocale(['fr', 'de', 'pt-BR']), 'de');
      expect(localizer().pickLocale(['pt-BR', 'de']), 'pt-br');
    });

    test('takes a neighbour of the first language before the second', () {
      expect(localizer().pickLocale(['pt-AO', 'de']), 'pt-br');
    });

    test('takes the fallback locale when the reader lists it', () {
      expect(localizer().pickLocale(['fr', 'en', 'de']), 'en');
    });

    test('gives the fallback locale when nothing fits', () {
      expect(localizer().pickLocale(['fr', 'ja-JP']), 'en');
      expect(localizer(fallbackLocale: 'de').pickLocale(['fr']), 'de');
    });

    test('gives the fallback locale for an empty list', () {
      expect(localizer().pickLocale(const []), 'en');
    });

    test('skips empty entries', () {
      expect(localizer().pickLocale(['', '  ', 'de']), 'de');
      expect(localizer().pickLocale(['', '-']), 'en');
    });

    test('gives the fallback locale also when it has no messages', () {
      expect(Localizer(locale: 'de').pickLocale(['de']), 'en');
    });

    test('takes an iterable that is not a list', () {
      expect(localizer().pickLocale({'fr', 'de'}.map((tag) => tag)), 'de');
    });

    test('does not change the locale or fire changes', () async {
      final l10n = localizer();
      var fired = 0;
      final sub = l10n.changes.listen((_) => fired++);
      l10n.pickLocale(['de']);
      await Future<void>.delayed(Duration.zero);
      expect(l10n.locale, 'en');
      expect(fired, 0);
      await sub.cancel();
    });

    test('follows an update that brings a new locale', () {
      final l10n = localizer();
      expect(l10n.pickLocale(['fr-CA', 'de']), 'de');
      l10n.update('fr', {'hello': 'Bonjour'});
      expect(l10n.pickLocale(['fr-CA', 'de']), 'fr-ca');
    });

    test('follows a revert that takes a locale away', () {
      final l10n = localizer();
      l10n.update('fr', {'hello': 'Bonjour'});
      l10n.revert('fr');
      expect(l10n.pickLocale(['fr', 'de']), 'de');
    });

    test('the answer can be set as the locale and reads the parent', () {
      final l10n = localizer();
      l10n.locale = l10n.pickLocale(['de-CH', 'fr']);
      expect(l10n.locale, 'de-ch');
      expect(l10n.t('hello'), 'Hallo');
    });

    test('the formatter hears the reader\'s own locale', () {
      final heard = <String>[];
      final l10n = Localizer(
        locale: 'en',
        messages: {
          'en': {'far': '{d, number} miles'},
          'de': {'far': '{d, number} Meilen'},
        },
        formatNumber: (value, locale) {
          heard.add(locale);
          return '$value';
        },
      );
      l10n.locale = l10n.pickLocale(['de_CH']);
      expect(l10n.t('far', args: {'d': 2}), '2 Meilen');
      expect(heard, ['de-ch']);
    });
  });
}
