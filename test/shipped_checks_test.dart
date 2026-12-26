import 'package:dynamic_localization/dynamic_localization.dart';
import 'package:test/test.dart';

/// The files of the README section "Checking the shipped messages" and of
/// `checks()` in the example: one slip for each of the six questions.
const Map<String, Map<String, Object?>> shipped = {
  'en': {
    'greeting': 'Hello {name}!',
    'cart': {'checkout': 'Check out'},
    'files': '{count, plural, one{# file} other{# files}}',
    'reply':
        '{gender, select, female{She replied} male{He replied} '
        'other{They replied}}',
    'inbox': '{count, plural, one{# message} other{# messages}}',
  },
  'de': {
    'greeting': 'Hallo {nmae}!',
    'cart': {'pay': 'Zur Kasse'},
    'files': '{count, plural, one{# Datei} other{# Dateien}}',
    'reply':
        '{gender, select, weiblich{Sie hat geantwortet} '
        'male{Er hat geantwortet} other{Antwort erhalten}}',
    'inbox': '{count, plural, One{# Nachricht} other{# Nachrichten}}',
  },
  'pl': {'files': '{count, plural, one{# plik} other{# pliki}}'},
};

void main() {
  late Localizer l10n;

  setUp(() => l10n = Localizer(locale: 'en', messages: shipped));

  group('the six checks on one set of files', () {
    test('each slip is in the list of its check, with the README sentence', () {
      expect(l10n.missingKeys('de'), {'cart.checkout'});
      expect(l10n.extraKeys('de'), {'cart.pay'});
      expect(l10n.differingArguments('de'), {
        'greeting': 'Arguments {nmae} differ from {name} in en',
      });
      expect(l10n.unknownSelectCases('de'), {
        'reply':
            'select of {gender} has the case weiblich that en does not have '
            '(en has female, male)',
      });
      expect(l10n.unreachablePluralCases('de'), {
        'inbox': 'plural of {count} has the case One that no number reaches',
      });
      expect(l10n.missingPluralCases('pl'), {
        'files': 'plural of {count} has no case for few (2), many (0)',
      });
    });

    test(
      'a case written One is in two lists: unreachable, and one missing',
      () {
        expect(l10n.unreachablePluralCases('de').keys, ['inbox']);
        expect(l10n.missingPluralCases('de'), {
          'inbox': 'plural of {count} has no case for one (1)',
        });
      },
    );

    test('a slip is in no list but its own', () {
      // `greeting` and `reply` have every key and no plural; `files` is right
      // in German; the misspelt select is no missing key.
      expect(l10n.differingArguments('de').keys, ['greeting']);
      expect(l10n.unknownSelectCases('de').keys, ['reply']);
      expect(l10n.missingPluralCases('de').keys, ['inbox']);
      expect(l10n.missingKeys('de'), isNot(contains('reply')));
      expect(l10n.extraKeys('de'), isNot(contains('inbox')));
    });

    test('the fallback locale has nothing to report', () {
      expect(l10n.missingKeys('en'), isEmpty);
      expect(l10n.extraKeys('en'), isEmpty);
      expect(l10n.differingArguments('en'), isEmpty);
      expect(l10n.unknownSelectCases('en'), isEmpty);
      expect(l10n.unreachablePluralCases('en'), isEmpty);
      expect(l10n.missingPluralCases('en'), isEmpty);
    });

    test('Polish is missing every key but the one it has', () {
      expect(l10n.missingKeys('pl'), {
        'greeting',
        'cart.checkout',
        'reply',
        'inbox',
      });
      expect(l10n.extraKeys('pl'), isEmpty);
      expect(l10n.unreachablePluralCases('pl'), isEmpty);
    });

    test(
      'none of the slips keeps the app from starting or a text from showing',
      () {
        l10n.locale = 'de';
        expect(l10n.t('greeting', args: {'name': 'Mia'}), 'Hallo {nmae}!');
        // The reader the case was written for gets `other`.
        expect(l10n.t('reply', args: {'gender': 'female'}), 'Antwort erhalten');
        expect(l10n.t('reply', args: {'gender': 'male'}), 'Er hat geantwortet');
        expect(l10n.t('inbox', args: {'count': 1}), '1 Nachrichten');
        expect(l10n.t('cart.checkout'), 'Check out');
        l10n.locale = 'pl';
        expect(l10n.t('files', args: {'count': 1}), '1 plik');
        expect(l10n.t('files', args: {'count': 5}), '5 pliki');
      },
    );

    test('with the slips fixed all six are empty', () {
      final fixed = Localizer(
        locale: 'en',
        messages: {
          'en': shipped['en']!,
          'de': {
            'greeting': 'Hallo {name}!',
            'cart': {'checkout': 'Zur Kasse'},
            'files': '{count, plural, one{# Datei} other{# Dateien}}',
            'reply':
                '{gender, select, female{Sie hat geantwortet} '
                'male{Er hat geantwortet} other{Antwort erhalten}}',
            'inbox': '{count, plural, one{# Nachricht} other{# Nachrichten}}',
          },
        },
      );
      expect(fixed.missingKeys('de'), isEmpty);
      expect(fixed.extraKeys('de'), isEmpty);
      expect(fixed.differingArguments('de'), isEmpty);
      expect(fixed.unknownSelectCases('de'), isEmpty);
      expect(fixed.unreachablePluralCases('de'), isEmpty);
      expect(fixed.missingPluralCases('de'), isEmpty);
    });
  });
}
