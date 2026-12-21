# dynamic_localization

[![CI](https://github.com/JenjohnsJohn/dynamic_localization/actions/workflows/ci.yml/badge.svg)](https://github.com/JenjohnsJohn/dynamic_localization/actions/workflows/ci.yml)
[![pub package](https://img.shields.io/pub/v/dynamic_localization.svg)](https://pub.dev/packages/dynamic_localization)

Translations that can change while the app runs. Ship the messages with the app, replace single texts
later from a server, and be sure that a broken download cannot take a screen down: every incoming
message is checked before it replaces the one that works. Pure Dart, no dependencies, no Flutter.

> Status: published on [pub.dev](https://pub.dev/packages/dynamic_localization). The API may still change before 1.0.

## Example

```dart
import 'package:dynamic_localization/dynamic_localization.dart';

final l10n = Localizer(
  locale: 'de-AT',
  messages: {
    'en': {
      'greeting': 'Hello {name}!',
      'cart': {
        'items': '{count, plural, =0{Your cart is empty} one{# item} other{# items}}',
        'checkout': 'Check out',
      },
    },
    'de': {
      'greeting': 'Hallo {name}!',
      'cart': {'items': '{count, plural, =0{Dein Warenkorb ist leer} one{# Artikel} other{# Artikel}}'},
    },
    'de-AT': {'greeting': 'Servus {name}!'},
  },
);

l10n.t('greeting', args: {'name': 'Mia'}); // Servus Mia!   (de-AT)
l10n.t('cart.items', args: {'count': 3});  // 3 Artikel     (de)
l10n.t('cart.checkout');                   // Check out     (en, the fallback)
```

New texts arrive later, for example as JSON from your backend:

```dart
final report = l10n.update('de', {
  'cart': {
    'checkout': 'Zur Kasse',
    'items': '{anzahl, plural, one{# Artikel} other{# Artikel}}', // wrong argument name
  },
  'greeting': 'Hallo {name', // does not parse
});

report.applied;   // [cart.checkout]
report.rejected;  // {cart.items: Arguments {anzahl} differ from {count} in en,
                  //  greeting: "{" is not closed}
l10n.t('cart.items', args: {'count': 1}); // 1 Artikel - still the shipped text
```

The package does not download anything. Fetching, caching and deciding when to ask again belong to
the app; `update` takes the decoded map.

## Asking only for what changed

Give an update the version the server calls it, and read the versions back for the next request:

```dart
l10n.update('de', downloaded, version: response.version);

l10n.versions;        // {de: 2026-12-21T09:00Z} - send this along next time
l10n.versionOf('de'); // 2026-12-21T09:00Z
```

- A version is text: a number, a timestamp, an ETag. It is stored and handed back, never compared.
- It is recorded only when every message of the update applied. After a rejection the locale stays
  at its old version, `report.version` is null, and the next request asks from the old version
  again. The messages that were fine are in use either way.
- An update with no messages records the version too: "nothing new up to here".
- `de` and `de-AT` are separate downloads with separate versions.
- `Localizer(versions: {'en': '41'})` takes the versions the shipped files were exported at.

Versions live in memory, like the updates themselves. Keeping both across a restart is on the roadmap.

## Install

```sh
dart pub add dynamic_localization
```

## Messages

| Syntax | Meaning |
| --- | --- |
| `Hello {name}` | An argument. |
| `{n, plural, =0{none} one{# file} other{# files}}` | Chosen by number: an exact `=n` case first, then the plural category of the language, then `other`. `#` is the number. |
| `{n, plural, offset:1 =1{{who}} one{{who} and one other} other{{who} and # others}}` | `offset:` is taken off the number before the category is chosen and before `#` is written; exact `=n` cases still compare the number itself. With `n` = 3: "Mia and 2 others". |
| `{n, selectordinal, one{#st} two{#nd} few{#rd} other{#th}}` | Chosen by position: 1st, 2nd, 3rd, 4th, 21st. Exact `=n` cases, `#` and `offset:` work as in `plural`; the category comes from the ordinal rule of the language. |
| `{role, select, admin{...} other{...}}` | Chosen by text. |
| `'{'`, `'}'`, `'#'`, `''` | Literal braces, `#` and apostrophe. An apostrophe inside a word needs no quoting; one directly before `{` does (`l''{name}`). |

`plural`, `selectordinal` and `select` need an `other` case and can be nested. Messages are given as maps, one per
locale; nested maps become dotted keys (`cart.items`).

Plural categories are built in for Arabic, Czech, Dutch, English, Finnish, French, German, Greek,
Hungarian, Indonesian, Japanese, Korean, Norwegian Bokmål, Polish, Russian, Slovak, Swedish, Thai,
Turkish, Ukrainian, Vietnamese and Chinese. For another language pass your own:
`Localizer(pluralRules: {'lt': (n) => ...})`.

Positions (`selectordinal`) have their own rules, and most languages need none: German, Dutch,
Polish or Japanese write every position the same way, so `{n, selectordinal, other{#.}}` is the
whole message. Rules with more than one form are built in for English, French, Hungarian, Italian,
Swedish, Ukrainian and Vietnamese; a language that is not built in has the single form `other`.
Pass your own with `Localizer(ordinalRules: {'ca': (n) => ...})`.

## In a Flutter app

`Localizer` knows nothing about widgets. Listen to `changes` to rebuild:

```dart
StreamBuilder<void>(
  stream: l10n.changes,
  builder: (context, _) => Text(l10n.t('cart.checkout')),
);
```

`changes` fires when the locale is set to a different one and when an update applied at least one message.

## Decisions

- **Shipped messages fail fast, downloaded ones fail soft.** A message in the constructor that does
  not parse throws with its locale and key: that is a bug to fix before release. The same mistake in
  `update` rejects that one message, reports it and leaves the working text in place.
- **The fallback locale is the contract.** The code calls `t('cart.items', args: {'count': n})`, so
  every translation of `cart.items` has to use exactly `count`. An update with other arguments is
  rejected; the fallback locale itself may change, because that comes with a code change.
- **One bad message does not block the rest.** Translators fix texts one at a time; an update is
  applied per key and the report says which keys did not make it.
- **Nothing throws while a page is built.** A missing key is returned as the key, a missing argument
  is shown as `{name}`. Both are visible on screen and `onMissing` reports the key.
- **A version is a claim about the whole locale.** "German is at version 8" is false while one
  message of version 8 was refused, so the version is not recorded then. The price is that the
  same download is asked for again until the text is fixed; the gain is that the fix arrives
  without anybody resetting anything.
- **Messages are parsed once**, when they are added, not on every lookup.
- **The plural rule comes from the locale the message was found in.** A Polish user who sees an
  English fallback text gets English plural forms for it. The same holds for positions.
- **An unknown language counts like English but has no ordinal forms.** For plurals the English
  rule is the common case. For positions a wrong guess would print "2nd" forms into a language
  that has none, so the default is the single form `other`.

## Limits of 0.4.0

- Numbers and dates are written with `toString()`; there is no number, date or currency formatting.
- Plural rules cover whole numbers exactly; fractions follow the simplified rules in the API docs.
- Ordinal rules are built in for seven languages; a position that is a fraction or below zero is `other`.
- Locale matching is by prefix (`de-AT`, then `de`); there is no script or region inference.
- Updates and versions are kept in memory and are gone after a restart.

## Roadmap

- Persisting applied updates and versions (a store interface, so an update survives a restart)
- A small Flutter example with a language switch

## Develop

```sh
dart pub get
dart format --output=none --set-exit-if-changed .
dart analyze --fatal-infos
dart test
dart run example/dynamic_localization_example.dart
```

## Licence

[MIT](LICENSE)
