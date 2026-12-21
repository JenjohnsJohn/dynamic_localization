import 'package:dynamic_localization/dynamic_localization.dart';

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

  // Later: new texts arrive from a server.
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

  // With a version, the next request can ask only for what changed since.
  // It is recorded when every message of the update applied.
  l10n.update('de', {
    'cart.checkout': 'Jetzt zur Kasse',
  }, version: '2026-12-21');
  print('versions to send with the next request: ${l10n.versions}');
}
