import 'package:dynamic_localization/dynamic_localization.dart';
import 'package:dynamic_localization/src/pattern.dart';
import 'package:test/test.dart';

const _enPronoun =
    '{gender, select, female{She replied} male{He replied} '
    'other{They replied}}';

Localizer build({
  Map<String, Object?> en = const {},
  Map<String, Object?> de = const {},
  Map<String, Object?> deAt = const {},
  UpdateStore? store,
}) => Localizer(
  locale: 'de',
  store: store,
  messages: {
    'en': {
      'reply': _enPronoun,
      'greeting': 'Hello {name}!',
      'files': '{count, plural, one{# file} other{# files}}',
      ...en,
    },
    'de': {'greeting': 'Hallo {name}!', ...de},
    'de-AT': deAt,
  },
);

/// The sentence for the one key `reply` of `de`.
String? reply(String german) =>
    build(de: {'reply': german}).unknownSelectCases('de')['reply'];

void main() {
  group('unknownSelectCases', () {
    test('lists a case that was translated along with its text', () {
      expect(
        reply(
          '{gender, select, weiblich{Sie antwortete} male{Er antwortete} '
          'other{Antwort}}',
        ),
        'select of {gender} has the case weiblich that en does not have '
        '(en has female, male)',
      );
    });

    test('lists a misspelt case', () {
      expect(
        reply('{gender, select, femal{Sie} male{Er} other{Antwort}}'),
        startsWith('select of {gender} has the case femal that'),
      );
    });

    test('a capital letter makes another case', () {
      expect(
        reply('{gender, select, Female{Sie} male{Er} other{Antwort}}'),
        contains('the case Female that'),
      );
    });

    test('the listed case is one that t never chooses', () {
      final l10n = build(
        de: {'reply': '{gender, select, weiblich{Sie} other{Antwort}}'},
      );
      expect(l10n.unknownSelectCases('de'), contains('reply'));
      expect(l10n.t('reply', args: {'gender': 'female'}), 'Antwort');
      expect(l10n.t('reply', args: {'gender': 'male'}), 'Antwort');
    });

    test('names several cases in the order they are written', () {
      expect(
        reply(
          '{gender, select, weiblich{Sie} female{Sie} maennlich{Er} '
          'other{Antwort}}',
        ),
        'select of {gender} has the cases weiblich, maennlich that en does '
        'not have (en has female, male)',
      );
    });

    test('leaves out a message with the cases of the fallback locale', () {
      expect(
        reply('{gender, select, male{Er} female{Sie} other{Antwort}}'),
        isNull,
      );
    });

    test('leaves out a message that has fewer cases', () {
      expect(reply('{gender, select, female{Sie} other{Antwort}}'), isNull);
      expect(reply('{gender, select, other{Antwort}}'), isNull);
    });

    test('leaves out a message without a select', () {
      expect(reply('Antwort von {gender}'), isNull);
      expect(build().unknownSelectCases('de'), isEmpty);
    });

    test('other is not a case to compare', () {
      final l10n = build(
        en: {'tone': '{tone, select, other{Hello}}'},
        de: {'tone': '{tone, select, other{Hallo}}'},
      );
      expect(l10n.unknownSelectCases('de'), isEmpty);
    });

    test('says so when the fallback locale has other alone', () {
      final l10n = build(
        en: {'tone': '{tone, select, other{Hello}}'},
        de: {'tone': '{tone, select, formal{Guten Tag} other{Hallo}}'},
      );
      expect(
        l10n.unknownSelectCases('de')['tone'],
        'select of {tone} has the case formal that en does not have '
        '(en has other alone)',
      );
    });

    test('leaves out an argument the fallback locale has no select on', () {
      final l10n = build(
        de: {
          'greeting': '{name, select, Anna{Hallo Anna!} other{Hallo {name}!}}',
          'files': '{count, select, 1{Eine Datei} other{{count} Dateien}}',
        },
      );
      expect(l10n.unknownSelectCases('de'), isEmpty);
    });

    test('leaves out a key the fallback locale does not have', () {
      final l10n = build(
        de: {'extra': '{gender, select, weiblich{Sie} other{Antwort}}'},
      );
      expect(l10n.unknownSelectCases('de'), isEmpty);
      expect(l10n.extraKeys('de'), {'extra'});
    });

    test('a plural case is not a select case', () {
      final l10n = build(
        de: {'files': '{count, plural, one{# Datei} few{x} other{# Dateien}}'},
      );
      expect(l10n.unknownSelectCases('de'), isEmpty);
    });

    test('compares each argument with its own cases', () {
      final l10n = build(
        en: {
          'invite':
              '{host, select, female{She} male{He} other{They}} invited '
              '{guest, select, friend{a friend} other{somebody}}',
        },
        de: {
          'invite':
              '{host, select, friend{Sie} other{Man}} lud '
              '{guest, select, female{eine Freundin} other{jemanden}} ein',
        },
      );
      expect(
        l10n.unknownSelectCases('de')['invite'],
        'select of {host} has the case friend that en does not have '
        '(en has female, male); '
        'select of {guest} has the case female that en does not have '
        '(en has friend)',
      );
    });

    test('finds a select inside a plural case and inside a select case', () {
      final l10n = build(
        en: {
          'likes':
              '{count, plural, one{{gender, select, female{She likes} '
              'other{They like}} it} other{# people like it}}',
          'role':
              '{kind, select, staff{{level, select, lead{Lead} '
              'other{Staff}}} other{Guest}}',
        },
        de: {
          'likes':
              '{count, plural, one{{gender, select, frau{Ihr gefällt} '
              'other{Gefällt}} es} other{# Personen gefällt es}}',
          'role':
              '{kind, select, staff{{level, select, leitung{Leitung} '
              'other{Team}}} other{Gast}}',
        },
      );
      final unknown = l10n.unknownSelectCases('de');
      expect(unknown['likes'], contains('{gender} has the case frau that'));
      expect(unknown['role'], contains('{level} has the case leitung that'));
      expect(unknown['role'], isNot(contains('{kind}')));
    });

    test('puts the cases of two blocks on one argument together', () {
      final l10n = build(
        en: {
          'pair':
              '{gender, select, female{She} other{They}} and '
              '{gender, select, male{his} other{their}} dog',
        },
        de: {
          'pair':
              '{gender, select, male{Er} other{Man}} und '
              '{gender, select, female{ihr} divers{deren} other{der}} Hund',
        },
      );
      expect(
        l10n.unknownSelectCases('de')['pair'],
        'select of {gender} has the case divers that en does not have '
        '(en has female, male)',
      );
    });

    test('keeps the order of the messages of the locale', () {
      final l10n = build(
        en: {'a': _enPronoun, 'b': _enPronoun},
        de: {
          'b': '{gender, select, x{1} other{2}}',
          'reply': '{gender, select, y{1} other{2}}',
          'a': '{gender, select, z{1} other{2}}',
        },
      );
      expect(l10n.unknownSelectCases('de').keys, ['b', 'reply', 'a']);
    });

    test('reads nested groups as dotted keys', () {
      final l10n = build(
        en: {
          'mail': {'reply': _enPronoun},
        },
        de: {
          'mail': {'reply': '{gender, select, frau{Sie} other{Antwort}}'},
        },
      );
      expect(l10n.unknownSelectCases('de').keys, ['mail.reply']);
    });

    test('is empty for the fallback locale', () {
      final l10n = build(en: {'odd': '{gender, select, Female{She} other{-}}'});
      expect(l10n.unknownSelectCases('en'), isEmpty);
    });

    test('is empty for a locale without messages', () {
      expect(build().unknownSelectCases('fr'), isEmpty);
      expect(build().unknownSelectCases('de-AT'), isEmpty);
    });

    test('does not look at parents', () {
      final l10n = build(
        de: {'reply': '{gender, select, weiblich{Sie} other{Antwort}}'},
        deAt: {'greeting': 'Servus {name}!'},
      );
      expect(l10n.unknownSelectCases('de-AT'), isEmpty);
      expect(l10n.unknownSelectCases('de'), hasLength(1));
    });

    test('takes the locale as it is written anywhere', () {
      final l10n = build(
        deAt: {'reply': '{gender, select, weiblich{Sie} other{Antwort}}'},
      );
      expect(l10n.unknownSelectCases(' de_AT '), contains('reply'));
      expect(l10n.unknownSelectCases('DE-at'), contains('reply'));
    });

    test('names the fallback locale that is in use', () {
      final l10n = Localizer(
        locale: 'en',
        fallbackLocale: 'de',
        messages: {
          'de': {'reply': '{gender, select, frau{Sie} other{Antwort}}'},
          'en': {'reply': '{gender, select, woman{She} other{Reply}}'},
        },
      );
      expect(
        l10n.unknownSelectCases('en')['reply'],
        'select of {gender} has the case woman that de does not have '
        '(de has frau)',
      );
      expect(l10n.unknownSelectCases('de'), isEmpty);
    });

    test('does not depend on the current locale', () {
      final l10n = build(
        de: {'reply': '{gender, select, weiblich{Sie} other{Antwort}}'},
      );
      final before = l10n.unknownSelectCases('de');
      l10n.locale = 'en';
      expect(l10n.unknownSelectCases('de'), before);
    });

    test('an update with such a message is applied and then listed', () {
      final l10n = build();
      final report = l10n.update('de', {
        'reply': '{gender, select, weiblich{Sie} other{Antwort}}',
      });
      expect(report.applied, ['reply']);
      expect(report.rejected, isEmpty);
      expect(l10n.unknownSelectCases('de').keys, ['reply']);
    });

    test('an update that fixes the case takes the key off the list', () {
      final l10n = build(
        de: {'reply': '{gender, select, weiblich{Sie} other{Antwort}}'},
      );
      l10n.update('de', {
        'reply': '{gender, select, female{Sie} other{Antwort}}',
      });
      expect(l10n.unknownSelectCases('de'), isEmpty);
      expect(l10n.t('reply', args: {'gender': 'female'}), 'Sie');
    });

    test('a revert brings the shipped mistake back on the list', () {
      final l10n = build(
        de: {'reply': '{gender, select, weiblich{Sie} other{Antwort}}'},
      );
      l10n.update('de', {
        'reply': '{gender, select, female{Sie} other{Antwort}}',
      });
      l10n.revert('de');
      expect(l10n.unknownSelectCases('de').keys, ['reply']);
    });

    test('an update of the fallback locale changes what is known', () {
      final l10n = build(
        de: {
          'reply':
              '{gender, select, female{Sie} male{Er} diverse{Die Person} '
              'other{Antwort}}',
        },
      );
      expect(l10n.unknownSelectCases('de')['reply'], contains('diverse'));
      l10n.update('en', {
        'reply':
            '{gender, select, female{She} male{He} diverse{The person} '
            'other{They}} replied',
      });
      expect(l10n.unknownSelectCases('de'), isEmpty);
    });

    test('a saved update is looked at after a restart', () {
      final store = MemoryUpdateStore();
      build(store: store).update('de', {
        'reply': '{gender, select, weiblich{Sie} other{Antwort}}',
      });
      expect(build(store: store).unknownSelectCases('de').keys, ['reply']);
    });

    test('calls nothing the app passed in', () {
      var calls = 0;
      final l10n = Localizer(
        locale: 'de',
        onMissing: (_, _) => calls++,
        formatNumber: (n, _) => '${calls++}',
        pluralRules: {'de': (n) => '${calls++}'},
        ordinalRules: {'de': (n) => '${calls++}'},
        messages: {
          'en': {'reply': _enPronoun},
          'de': {'reply': '{gender, select, frau{Sie} other{Antwort}}'},
        },
      );
      expect(l10n.unknownSelectCases('de'), hasLength(1));
      expect(calls, 0);
    });

    test('the answer can be changed without changing the next one', () {
      final l10n = build(
        de: {'reply': '{gender, select, weiblich{Sie} other{Antwort}}'},
      );
      l10n.unknownSelectCases('de').clear();
      expect(l10n.unknownSelectCases('de'), hasLength(1));
    });

    test('a quoted brace in a case text is not a block', () {
      expect(
        reply(
          "{gender, select, female{Sie '{x, select, y{}}'} other{Antwort}}",
        ),
        isNull,
      );
    });
  });

  group('Pattern.selectCases', () {
    test('is empty for a message without a select', () {
      expect(Pattern.parse('Hello {name}!').selectCases, isEmpty);
      expect(
        Pattern.parse('{n, plural, one{a} other{b}}').selectCases,
        isEmpty,
      );
      expect(
        Pattern.parse('{n, selectordinal, one{a} other{b}}').selectCases,
        isEmpty,
      );
    });

    test('has the cases by argument, without other, as written', () {
      final cases = Pattern.parse(
        '{b, select, z{1} a{2} other{3}} {a, select, other{4} x{5}}',
      ).selectCases;
      expect(cases.keys, ['b', 'a']);
      expect(cases['b'], ['z', 'a']);
      expect(cases['a'], ['x']);
    });

    test('has an argument whose select has other alone', () {
      final cases = Pattern.parse('{a, select, other{x}}').selectCases;
      expect(cases, {'a': <String>{}});
    });

    test('goes into the branches of every kind of block', () {
      final cases = Pattern.parse(
        '{n, plural, one{{a, select, p{1} other{2}}} '
        'other{{m, selectordinal, one{{b, select, q{1} other{2}}} '
        'other{{c, select, r{{a, select, s{1} other{2}}} other{3}}}}}}',
      ).selectCases;
      expect(cases, {
        'a': {'p', 's'},
        'b': {'q'},
        'c': {'r'},
      });
    });

    test('cannot be changed', () {
      final cases = Pattern.parse('{a, select, x{1} other{2}}').selectCases;
      expect(() => cases['b'] = {'y'}, throwsUnsupportedError);
      expect(() => cases['a']!.add('y'), throwsUnsupportedError);
    });

    test('takes a case name as it is written, trimmed', () {
      final cases = Pattern.parse(
        '{a, select,  true {1}  =1 {2}  Zwei-Wort {3} other{4}}',
      ).selectCases;
      expect(cases['a'], ['true', '=1', 'Zwei-Wort']);
    });
  });
}
