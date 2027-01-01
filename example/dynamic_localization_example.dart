import 'dart:io';

import 'package:dynamic_localization/dynamic_localization.dart';
import 'package:dynamic_localization/file_store.dart';

void main() {
  // The messages the app ships with.
  final l10n = Localizer(
    locale: 'de-AT',
    messages: {
      'en': {
        'greeting': 'Hello {name}!',
        'cart': {
          'items':
              '{count, plural, =0{Your cart is empty} one{# item} other{# items}}',
          'checkout': 'Check out',
        },
        'queue':
            '{place, selectordinal, one{#st} two{#nd} few{#rd} other{#th}} in line',
      },
      'de': {
        'greeting': 'Hallo {name}!',
        'cart': {
          'items':
              '{count, plural, =0{Dein Warenkorb ist leer} one{# Artikel} other{# Artikel}}',
          // The code calls this key `cart.checkout` since a rename.
          'pay': 'Zur Kasse',
        },
        'queue': '{place, selectordinal, other{#.}} in der Warteschlange',
      },
      'de-AT': {'greeting': 'Servus {name}!'},
    },
    onMissing: (key, locale) => print('missing: $key ($locale)'),
  );

  print(l10n.t('greeting', args: {'name': 'Mia'})); // de-AT
  print(l10n.t('cart.items', args: {'count': 0})); // de
  print(l10n.t('cart.items', args: {'count': 3}));
  print(l10n.t('cart.checkout')); // en, the fallback
  print(l10n.t('queue', args: {'place': 2})); // de: every position is "n."
  l10n.locale = 'en';
  print(l10n.t('queue', args: {'place': 2})); // en: 1st, 2nd, 3rd, 4th
  l10n.locale = 'de-AT';
  print('not translated yet: ${l10n.missingKeys('de-AT')}');
  print('left over in de: ${l10n.extraKeys('de')}'); // no such key in en
  // Empty: every German text uses the arguments of the English one.
  print('other arguments in de: ${l10n.differingArguments('de')}');
  // Empty as well: the German plurals have a case for every German form.
  print('plural forms without a case in de: ${l10n.missingPluralCases('de')}');
  // And no German select has a case the English message does not have.
  print('select cases nobody passes in de: ${l10n.unknownSelectCases('de')}');
  // Nor a plural case with a name no number is given, such as "One".
  print(
    'plural cases no number reaches in de: '
    '${l10n.unreachablePluralCases('de')}',
  );

  // Where a text comes from: the locale it is in, and whether it is there
  // only because of the fallback locale.
  print('greeting: ${l10n.originOf('greeting')}');
  print('cart.items: ${l10n.originOf('cart.items')}');
  print('cart.checkout: ${l10n.originOf('cart.checkout')}');

  // Which locale to start with: the reader's languages, most wanted first,
  // as a device lists them. Swiss German reads the German texts.
  print('locales: ${l10n.locales}');
  print('picked: ${l10n.pickLocale(['de-CH', 'fr'])}');
  print('picked: ${l10n.pickLocale(['ja', 'pt'])}'); // nothing fits

  // Later: new texts arrive from a server. A listener is told after the code
  // that made the change has finished, and this example never waits: its
  // five lines are the last ones printed.
  l10n.changes.listen((_) => print('-- messages changed, rebuild'));
  final report = l10n.update('de', {
    'cart': {
      'checkout': 'Zur Kasse',
      // Wrong argument name: the code passes "count".
      'items': '{anzahl, plural, one{# Artikel} other{# Artikel}}',
    },
    'greeting': 'Hallo {name', // does not parse
  });
  print('applied: ${report.applied}');
  report.rejected.forEach((key, reason) => print('rejected $key: $reason'));

  print(l10n.t('cart.checkout'));
  print(l10n.t('cart.items', args: {'count': 1})); // still the shipped text
  print('cart.checkout: ${l10n.originOf('cart.checkout')}'); // downloaded

  // With a version, the next request can ask only for what changed since.
  // It is recorded when every message of the update applied.
  l10n.update('de', {
    'cart.checkout': 'Jetzt zur Kasse',
  }, version: '2026-12-21');
  print('versions to send with the next request: ${l10n.versions}');

  // The answer to "what changed since?" can also name what went away. A
  // text an update had brought goes; a shipped text would come back.
  l10n.update('de', {'promo': 'Nur heute: alles -10 %'});
  final delta = l10n.update(
    'de',
    {},
    removed: ['promo', 'greeting'],
    version: '2026-12-22',
  );
  print('removed: ${delta.removed}, promo: ${l10n.t('promo')}');

  // A downloaded text can be taken back; the shipped one is in use again.
  final taken = l10n.revert('de', keys: ['cart.checkout']);
  print('taken back: ${taken.reverted}, now: ${l10n.t('cart.checkout')}');
  // Without keys every update of the locale goes, and its version with them.
  print('dropped version: ${l10n.revert('de').version}, ${l10n.versions}');

  restart();
  ownRule();
  numbers();
  checks();
}

/// The seven questions about the shipped messages. Six are asked of files
/// with one slip each, the seventh of a file as a translation tool can
/// write it. A test of the app asks the same and expects empty lists, or
/// calls `check()` and expects no findings.
void checks() {
  final l10n = Localizer(
    locale: 'en',
    messages: {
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
        // A misspelt argument: the page shows "Hallo {nmae}!".
        'greeting': 'Hallo {nmae}!',
        // The key is `cart.checkout` since a rename.
        'cart': {'pay': 'Zur Kasse'},
        'files': '{count, plural, one{# Datei} other{# Dateien}}',
        // The case was translated with its text; the code passes "female".
        'reply':
            '{gender, select, weiblich{Sie hat geantwortet} '
            'male{Er hat geantwortet} other{Antwort erhalten}}',
        // "One" is not "one": 1 gets the text of `other`.
        'inbox': '{count, plural, One{# Nachricht} other{# Nachrichten}}',
      },
      'pl': {
        // The two cases of the English text; Polish has four forms.
        'files': '{count, plural, one{# plik} other{# pliki}}',
      },
    },
  );

  void show(String question, Map<String, String> answer) {
    print('$question:');
    answer.forEach((key, sentence) => print('  $key: $sentence'));
  }

  print('missing in de: ${l10n.missingKeys('de')}');
  print('left over in de: ${l10n.extraKeys('de')}');
  show('other arguments in de', l10n.differingArguments('de'));
  show('select cases nobody passes in de', l10n.unknownSelectCases('de'));
  show(
    'plural cases no number reaches in de',
    l10n.unreachablePluralCases('de'),
  );
  // The German "One" is in this list as well: no case is left for 1.
  show('plural forms without a case in de', l10n.missingPluralCases('de'));
  show('plural forms without a case in pl', l10n.missingPluralCases('pl'));
  // All of them for every locale in one call, as a test of the app asks them.
  print(l10n.check());
  // What a reader sees until the files are fixed.
  l10n.locale = 'de';
  print(l10n.t('inbox', args: {'count': 1}));
  l10n.locale = 'pl';
  print(l10n.t('files', args: {'count': 5}));

  // A key nobody has translated yet, written as "" by the tool: it is not
  // missing, so the reader gets a link without a text.
  final exported = Localizer(
    locale: 'en',
    messages: {
      'en': {'terms': 'Terms of use'},
      'de': {'terms': ''},
    },
  );
  show('messages without a text in de', exported.emptyMessages('de'));
}

/// The package has no number formats. The app says how a number is written;
/// in a real app this is one line with `NumberFormat` of package `intl`.
void numbers() {
  String grouped(num value, String separator) => '$value'.replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+$)'),
    (match) => '${match[1]}$separator',
  );

  final l10n = Localizer(
    locale: 'de-CH',
    messages: {
      'en': {'far': '{d, number} miles to go, order {id}'},
      'de': {'steps': '{n, plural, one{# Schritt} other{# Schritte}}'},
    },
    // The locale is the reader's for a text of the reader's language and
    // the fallback locale for a fallback text.
    formatNumber: (value, locale) => switch (locale) {
      'de-ch' => grouped(value, "'"),
      'de' => grouped(value, '.'),
      _ => grouped(value, ','),
    },
  );
  print(l10n.t('steps', args: {'n': 12000})); // a "de" text, Swiss digits
  // An English text gets an English number, and {id} is left alone.
  print(l10n.t('far', args: {'d': 1250, 'id': 20261224}));
}

/// A language the package has no rule for gets one from the text CLDR writes
/// its rules in. The conditions can come from a file or from the server, next
/// to the messages they are for.
void ownRule() {
  final rule = pluralRuleFromCldr({
    'one': 'n % 10 = 1 and n % 100 != 11',
    'few': 'n % 10 = 2..4 and n % 100 != 12..14',
  });
  final l10n = Localizer(
    locale: 'xx',
    messages: {
      'xx': {
        'files': '{count, plural, one{# fail} few{# faila} other{# failu}}',
      },
    },
    pluralRules: {'xx': rule},
  );
  for (final count in [1, 3, 5, 11, 21]) {
    print(l10n.t('files', args: {'count': count}));
  }

  // The text is read when the rule is built, so a mistake shows up there
  // and not when a message is shown.
  try {
    pluralRuleFromCldr({'one': 'n is 1'});
  } on FormatException catch (error) {
    print('not a rule: ${error.message}');
  }
}

/// With a store, applied updates and their versions survive a restart.
void restart() {
  const shipped = {
    'en': {'greeting': 'Hello {name}!', 'checkout': 'Check out'},
    'de': {'greeting': 'Hallo {name}!'},
  };
  // An app would use its documents or support directory.
  final directory = Directory.systemTemp.createTempSync('l10n_example_');
  final file = File('${directory.path}/translations.json');

  final first = Localizer(
    locale: 'de',
    messages: shipped,
    store: FileUpdateStore(file),
    build: '412',
  );
  final report = first.update('de', {'checkout': 'Zur Kasse'}, version: '7');
  print('saved: ${report.saveError == null}');

  // The next start: the saved update is applied over the shipped messages.
  final second = Localizer(
    locale: 'de',
    messages: shipped,
    store: FileUpdateStore(file),
    build: '412',
  );
  print('after a restart: ${second.t('checkout')}, ${second.versions}');
  print('restored: ${second.restored.locales}');

  // After an app update the downloads of the old build are left out, so a
  // text the new release ships is not covered by an older download.
  final updated = Localizer(
    locale: 'de',
    messages: shipped,
    store: FileUpdateStore(file),
    build: '413',
  );
  print('new build: ${updated.t('checkout')}, ${updated.versions}');
  print('left out: ${updated.restored.discarded}');

  // A damaged file is reported, and the app runs on the shipped messages.
  file.writeAsStringSync('{"format": 1, "loc');
  final third = Localizer(
    locale: 'de',
    messages: shipped,
    store: FileUpdateStore(file),
  );
  print('damaged file reported: ${third.restored.error is FormatException}');
  print('shipped text again: ${third.t('checkout')}');

  directory.deleteSync(recursive: true);
}
