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

The package does not download anything. Fetching and deciding when to ask again belong to the app;
`update` takes the decoded map.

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

Without a store, versions live in memory, like the updates themselves.

### When the server takes a text away

An answer to "what changed since version 7?" has to be able to say that a text is gone: the
campaign is over, or a translation was withdrawn. `removed` takes the keys the server no longer
has for the locale:

```dart
final report = l10n.update(
  'de',
  response.messages,          // what is new or changed, may be empty
  removed: response.removed,  // ['promo.banner', 'greeting']
  version: response.version,
);

report.removed; // [promo.banner] - greeting never came from an update
```

- A key an update had added has no message in the locale afterwards. It is looked up in the
  parents and the fallback locale, as before that update.
- A key the app was built with shows its shipped text again. The server can take back what it
  sent, not what the code asks for.
- A key no update touched is left alone and is not in `report.removed`. So is a key the same
  update brings a message for: it is replaced, or keeps its old text when the new one is rejected.
- Removing cannot fail, so it does not hold the version back. A rejected message in the same
  update still does.
- The store is saved and `changes` fires once for the whole update, however many keys came and
  went. When the messages cannot be read at all (`rejected` has `*`), nothing is removed either.

`removed` is `revert(keys: ...)` inside an update: one save, one rebuild, and the version moves
with it.

## Keeping updates across a restart

Give the `Localizer` a store. Every applied update is saved with its version, and the next start
applies what was saved over the shipped messages:

```dart
import 'dart:io';

import 'package:dynamic_localization/dynamic_localization.dart';
import 'package:dynamic_localization/file_store.dart';

final l10n = Localizer(
  locale: 'de',
  messages: shipped,
  store: FileUpdateStore(File('${directory.path}/translations.json')),
);

l10n.restored.locales; // {de: UpdateReport(applied: 2, rejected: {}, version: 7)}
l10n.restored.error;   // null, or what the store threw when it was read

final report = l10n.update('de', downloaded, version: response.version);
report.saveError;      // null, or what the store threw when it was written
```

- Saved messages get the checks of `update` again on every start, against the messages shipped
  now. One that no longer parses or no longer has the arguments of the fallback locale is skipped
  and listed in `restored`; its locale then starts without the saved version, so the server is
  asked again.
- Nothing in the store makes the constructor throw. A file that is damaged or cannot be read is
  reported in `restored.error` and counts as empty; the next applied update replaces it.
- A save that fails does not undo the update. The texts are in use, `report.saveError` holds the
  error, and the next save writes everything again, because a save is always the whole state.
- `FileUpdateStore` writes a temporary file and renames it over the old one, so a crash in the
  middle leaves the old file. It is in its own library because it needs `dart:io`; the main
  library runs on the web.
- `MemoryUpdateStore` keeps the state in memory. For any other storage implement `UpdateStore`:
  `load` returns a `SavedUpdates`, `save` takes one, and `toJson` and `SavedUpdates.fromJson`
  give the JSON form. Both methods are synchronous; with storage that is read asynchronously,
  read it before the `Localizer` is created and pass a `MemoryUpdateStore` that starts with it.
- A version from `Localizer(versions: ...)` is not saved. A saved version replaces it on start.

### After an app update

A saved download stays over the shipped message for its key. After an app update that can be the
wrong way round: the release ships a newer text and an older download covers it. Tell the
`Localizer` which build is running and it only applies what the same build saved:

```dart
final l10n = Localizer(
  locale: 'de',
  messages: shipped,
  versions: {'de': '6'}, // the version the shipped files were exported at
  store: FileUpdateStore(file),
  build: packageInfo.buildNumber, // any text that changes with a release
);

l10n.restored.discarded;      // [de] - saved by another build, left out
l10n.restored.discardedBuild; // 412
l10n.versionOf('de');         // 6 - the shipped version, so the server is asked from there
```

- Updates of another build are left out as a whole, messages and versions. The app starts with
  what it ships and the next request brings the locale up to date from the shipped version.
- The build is compared as text and never ordered. Going back to an older build starts clean as
  well.
- Updates that were saved without a build are left out too, because nobody knows which release
  they belong to. The first release that passes `build` therefore downloads once more.
- The store is not written on start. The next update or revert that saves replaces what was left
  out; until then every start leaves it out again.
- Without `build` nothing changes: saved updates are applied whatever saved them.

## Taking updates back

`revert` puts the messages the app was built with back in place:

```dart
// A release that ships newer German texts than the saved downloads:
final report = l10n.revert('de');
report.reverted; // [cart.checkout, greeting]
report.version;  // 8 - the version that was dropped
l10n.versionOf('de'); // the version from Localizer(versions: ...), or null

// One downloaded text turned out wrong:
l10n.revert('de', keys: ['cart.checkout']);
```

- Without `keys` every update of the locale goes, and with them the version they recorded. The
  locale is at the version it was shipped with again, so the next request asks the server from
  there.
- With `keys` only those messages go back and the version stays. Asking from the old version
  would bring the same text straight back; this way the key comes again when the server changes
  it.
- A key that an update added and the app does not ship has no message in the locale afterwards.
  It is looked up in the parents and the fallback locale, as before the update.
- With a store the new state is saved, so the next start does not apply what was taken back.
  `report.saveError` holds what the store threw, as after an update.
- `changes` fires once when a message went back. A key no update touched is not in the report.
- Taking back an update of the fallback locale does not check the other locales again, just as
  updating it does not. Their saved messages are checked against it on the next start.

## Which locale to start with

A device lists the reader's languages, most wanted first. `pickLocale` takes the first one the
messages can serve:

```dart
l10n.locales; // [de, en, pt-br] - the locales that have messages

l10n.locale = l10n.pickLocale(['de-CH', 'fr']); // de-ch
l10n.pickLocale(['pt-PT', 'de']);               // pt-br
l10n.pickLocale(['ja']);                        // en, the fallback locale
```

- A language is taken when it has messages itself or one of its parents does. The answer is
  then the reader's own locale, `de-ch`, not `de`: the texts come from `de` either way, and
  `formatNumber` still hears where the reader is.
- Otherwise another locale of the same language is taken when there is one, the first in
  alphabetical order: Brazilian texts for a reader in Portugal, before their second language is
  tried.
- When nothing fits, the answer is the fallback locale.
- Whether the locale has every key is not looked at; `missingKeys` tells (see
  [Checking the shipped messages](#checking-the-shipped-messages)).
- It reads the messages that are there now. After an update that brings a new locale the answer
  can be another one; nothing switches by itself.

## Where a text comes from

`originOf` says which locale the text of a key is in and how it got there:

```dart
final l10n = Localizer(locale: 'de-AT', messages: {...}); // en, de and de-AT

l10n.originOf('greeting');      // MessageOrigin(de-at)
l10n.originOf('cart.items');    // MessageOrigin(de) - from the parent
l10n.originOf('cart.checkout'); // MessageOrigin(en, fallback) - not translated
l10n.originOf('no.such.key');   // null - t returns the key

l10n.update('de', {'cart': {'checkout': 'Zur Kasse'}});
l10n.originOf('cart.checkout'); // MessageOrigin(de, updated) - downloaded
```

- `locale` is the locale `t` takes the text from: the reader's, one of its parents or the
  fallback locale.
- `fallback` is true when neither the reader's locale nor a parent has the key, so the text is
  in another language than the rest of the page. A screen for testers can mark such a line; the
  page can tell a screen reader which language the line is in (in Flutter: `Semantics` with an
  `attributedLabel` that carries a `LocaleStringAttribute`).
- `updated` is true when an update brought the text, also one the store gave back at the start,
  and false for a message the app was built with. `revert` makes it false again.
- It looks the key up the way `t` does and calls nothing else: no `onMissing`, no plural rule,
  no `formatNumber`. It never throws.

## Checking the shipped messages

Seven questions about the messages of a locale. Five are answered against the fallback locale,
which is the one every key exists in; `missingPluralCases` against the plural rules of the
language, and `unreachablePluralCases` by the names of the cases alone:

```dart
final l10n = Localizer(locale: 'en', messages: shipped); // en, de, de-AT and pl

l10n.missingKeys('de'); // {cart.checkout} - in en, not in de: shown in English
l10n.extraKeys('de');   // {cart.pay} - in de, not in en: no code asks for it
l10n.differingArguments('de');
// {greeting: Arguments {nmae} differ from {name} in en} - the page shows "Hallo {nmae}!"
l10n.missingPluralCases('pl');
// {files: plural of {count} has no case for few (2), many (0)} - the page shows "5 pliki"
l10n.unknownSelectCases('de');
// {reply: select of {gender} has the case weiblich that en does not have (en has female, male)}
// - the case is never chosen
l10n.unreachablePluralCases('de');
// {inbox: plural of {count} has the case One that no number reaches} - "One" is not "one"
l10n.emptyMessages('de');
// {terms: Empty, en has a text} - the file has "terms": "", the page shows a link without a text
```

`checks()` in the [example](example/dynamic_localization_example.dart) asks the first six of
files with one slip each and the seventh of a file of its own, and prints these answers;
test/shipped_checks_test.dart and test/empty_messages_test.dart keep the sentences as they are
written here.

- `missingKeys` lists what a reader of the locale still sees in the fallback language. It looks
  at the locale and its parents, as `t` does: `de-AT` is missing only what `de` does not have
  either.
- `extraKeys` lists the keys of exactly that locale that the fallback locale does not have.
  Such a key is usually left over from a rename, or misspelt. The two often come as a pair:
  `cart.pay` extra and `cart.checkout` missing is one renamed key.
- `differingArguments` lists the keys of exactly that locale whose message uses other arguments
  than the fallback locale, each with the sentence `update` rejects such a message with. The code
  passes the arguments of the fallback locale, so a misspelt name stays on the page as `{nmae}`
  and a name that is left out hides what the code passed. An update is checked for this when it
  arrives; the messages in the constructor are not, so that a translator's slip does not keep
  the app from starting. Only the names count: the order, how often a name is used and whether
  it is a plain argument or a `plural` are up to the translation.
- `missingPluralCases` lists the keys of exactly that locale whose `plural` or `selectordinal`
  has no case for a form the language has, each with the forms and a number that asks for each.
  A Polish message with the `one` and `other` of its English original parses, and every number
  gets a text, so nothing rejects it; 2 and 5 get the wrong one. An exact case covers its
  number: `=1{One file} other{# files}` is complete in English, and in Russian 21 still asks
  for `one`. The fallback locale has an answer of its own here, so ask for it as well.
- `unknownSelectCases` lists the keys of exactly that locale whose `select` has a case the same
  key in the fallback locale does not have. The name of a case is not a text: the code passes
  `female`, so a case that was translated along with its text (`weiblich{...}`), misspelt or
  written with a capital is never chosen, and the readers it was written for get `other`. The
  cases are compared by argument, over every `select` of the message. A case the translation
  leaves out is not listed, because `other` writes it and some languages need no word of their
  own there; neither is a `select` on an argument the fallback locale has none on.
- `unreachablePluralCases` lists the keys of exactly that locale whose `plural` or
  `selectordinal` has a case no number is given. A number gets the exact case written as the
  number itself (`=1`), then the case of its form (`one`, `few`, ...), then `other`; any other
  name parses and is never chosen. That is `One` or `on` for `one`, `1` for `=1`, and `=01` or
  `=1.0`, which are not how a number is written. Whether the language has the form is not
  asked, so `few` in an English message is not listed. The fallback locale has an answer of
  its own here too. A message with `One{...}` in place of `one{...}` is usually in this list
  and in the one of `missingPluralCases`.
- `emptyMessages` lists the keys of exactly that locale whose message is empty, or spaces and
  line breaks alone (`Only spaces, en has a text`), while the fallback locale has a text for the
  key. A translation tool often writes `""` for what nobody has translated yet. Such a key is
  not missing: `t` finds the message and writes it, so the reader gets nothing where the
  fallback language would have been better. A message that is empty in the fallback locale too
  is meant to be and is not listed. A message with an argument or a block counts as a text,
  whatever its cases write. `update` accepts an empty message, as before; ask after an update
  when a server should not be able to blank a text.
- All but `missingPluralCases` read the messages that are there now, downloaded ones included,
  and call nothing the app passed in. After an update of the fallback locale that changes the
  arguments or the cases of a key, `differingArguments` and `unknownSelectCases` list the
  translations that have not followed yet. `missingPluralCases` reads the same messages and asks
  the plural and ordinal rules `t` uses for the locale, also the ones given to the constructor.

`missingPluralCases` tries the whole numbers from 0 to 200, which reach every form of every
built-in rule but one: the `many` that French, Spanish, Italian, Portuguese, Catalan and a few
more languages have for a whole number of millions. Pass `numbers:` when the app counts
something else: `[for (var n = 0; n <= 200; n++) n, 1000000]`, or `[1.5]` for an amount with a
fraction, which is `many` in Czech and Lithuanian. A message that leaves a case out on purpose,
because its text would be the one of `other`, is listed as well; the list is for a person to
read.

A test over the files the app ships keeps the seven empty. `check()`, below, asks all of them of
every locale in one line; the methods are for a test that looks at one question or one locale:

```dart
test('nothing in the German file is left over from a rename', () {
  final l10n = Localizer(locale: 'en', messages: shipped);
  expect(l10n.extraKeys('de'), isEmpty);
});
```

### All of them in one call

`check()` asks the seven of every locale that has a message and puts what they find in one list,
so the test needs no list of locales and a locale added next month is covered on the day its
file arrives:

```dart
test('the shipped messages fit together', () {
  final l10n = Localizer(locale: 'en', messages: shipped);
  expect(l10n.check().findings, isEmpty);
});
```

A finding has its `locale`, its `key`, the `check` that found it and a `sentence`, and prints
as one line. The report prints as all of them, which is what a failed test shows:

```text
11 findings in de, en, pl
de/cart.checkout: No message, shown in en
de/cart.pay: Not a key of en
de/greeting: Arguments {nmae} differ from {name} in en
de/inbox: plural of {count} has no case for one (1)
de/inbox: plural of {count} has the case One that no number reaches
de/reply: select of {gender} has the case weiblich that en does not have (en has female, male)
pl/greeting: No message, shown in en
...
```

- Every check counts what its method counts, with the same sentences; a missing and an extra
  key, which have none there, say which locale has or lacks the key. A slip the methods list
  twice is here twice: the `One` of `de/inbox` above.
- `without:` names the checks to leave out. An app that ships a language before it is fully
  translated asks `check(without: {Check.missingKey})`, and a check a later version of the
  package adds is asked as well. `only:` names the checks to ask when a few are wanted; a check
  named in both is left out.
- `numbers:` goes to `missingPluralCases`.
- `report.of(Check.extraKey)` and `report.forLocale('de')` narrow the list afterwards, and
  `report.locales` says which locales were looked at. A locale without a message is not one of
  them, so a file that was never loaded shows as an absent locale, not as a finding.

### From the command line

The same report without a test: for a CI step in an app that has no test over its files yet,
and for whoever edits the files. The command reads a directory with one JSON file per locale,
named after the locale (`en.json`, `de.json`, `de-AT.json`), and asks `check()`:

```sh
dart run dynamic_localization:check assets/l10n
```

```text
4 findings in de, en
de/cart.checkout: No message, shown in en
de/cart.pay: Not a key of en
de/greeting: Arguments {nmae} differ from {name} in en
de/terms: Empty, en has a text
```

- The exit code is 0 when nothing was found, 1 when something was, with the report on stdout,
  and 2 when the files were not checked, with the reasons on stderr.
- `--fallback=de` names the fallback locale when it is not `en`. `--without=missingKey,extraKey`
  and `--only=emptyMessage` are the `without:` and `only:` of `check()`, with the names of
  `Check`. `--help` prints them.
- Not checked means the app could not start with the files, or the answer would say less than
  it seems to. A message that does not parse is listed with its file and key,
  `de.json: cart.items: "plural" needs an "other" case`, and so is every other one: the
  constructor stops at the first, the command reads on. The same for a value that is neither a
  text nor a group, for a key that a name with a dot and a group both lead to
  (`de.json: cart.items: Twice: ...`), and for a file that is not a JSON object.
- A file without a single message is not checked either (`de.json: no message`). `check()`
  does not look at a locale without a message, so the empty file of a new language would
  otherwise pass as "Nothing found". A missing file for the fallback locale and two files for
  one locale (`de-AT.json`, `de_at.json`) are refused for the same reason.
- Only the `.json` files directly in the directory are read; other files and folders in it are
  left alone. The plural rules are the built-in ones. An app with rules of its own, with
  `numbers:` to try, or with its messages in another shape asks `check()` in a test.

#### `.arb` files

A Flutter app that keeps its shipped texts in `.arb` files can point the command at that
folder:

```sh
dart run dynamic_localization:check lib/l10n
```

- The locale of an `.arb` file is its `"@@locale"`. Without one it is the name after the first
  underscore, `app_de_AT.arb` is `de-at`, or the whole name, `de.arb`.
- An entry whose name starts with `@` is not a message: `@@locale`, `@@last_modified`, and
  the description and placeholders under `@greeting`. Every other entry has to be text;
  `app_de.arb: "cart" is not text` is a reason for exit code 2, as is
  `app_de.arb: "@@locale" is not a locale`.
- The messages are read with the syntax of this package, which is stricter than Flutter's
  default about one thing: an apostrophe in front of `{`, `}` or `#` starts quoted text.
  "Don't" is read the same by both.
- `.json` and `.arb` files in one directory are read together, and two files for one locale
  are refused whatever their endings (`app_de.arb and de.json are both the locale de`).
- A placeholder that `@key` declares and the message of `key` does not use is a finding, listed
  after those of `check()` and counted with them. It is usually a name that was changed in one
  of the two places:

  ```text
  1 finding in de, en
  en/greeting: "@greeting" declares {nmae}, which the message does not use
  ```

  Only the names under `"placeholders"` are read, not their types or formats. An argument the
  message uses and `@key` does not declare is no finding, because a declaration may leave
  arguments out. `--without=placeholders` leaves the check out and `--only=placeholders` asks
  it alone; it is asked of `.arb` files only and is not a check of `check()`.
- A file whose `"@@locale"` is one locale while its name ends with another is a finding too.
  It is usually a copy that was renamed and not edited:

  ```text
  1 finding in en
  en: app_de.arb has "@@locale": "en", and its name ends with another locale
  ```

  The file is still checked as its `"@@locale"`. A name ends with a locale when what follows
  one of its underscores reads as one (`app_de.arb`, `app_de_AT.arb`, `app_zh_Hant_TW.arb`),
  or when the whole name does (`de.arb`, `de_AT.arb`); when any such ending is the
  `"@@locale"` the two agree, so `my_app_en.arb` with `"en"` is fine. A name without one,
  like `strings_for_german.arb`, fits every `"@@locale"`. `--without=fileNames` leaves the
  check out and `--only=fileNames` asks it alone.

To try it, `example/l10n` has three such files (`en.json`, `de.json`, `de-AT.json`) with a
plural, an ordinal and a group. This repository's own CI runs the command over them as one
step, the way an app would:

```yaml
- name: Check the message files
  run: dart run dynamic_localization:check example/l10n
```

A step fails on any exit code other than 0, so a finding and a file that could not be checked
both stop the build.

`example/arb` has the same texts the way a Flutter app keeps them: `app_en.arb` with its
`"@@locale"` and the placeholders of each message, `app_de.arb`, and `app_de_AT.arb`, which
has no `"@@locale"` and is `de-at` by its name. An `.arb` file has no groups, so `cart.items`
of the `.json` files is `cartItems` there. CI runs the command over that folder as well:

```sh
dart run dynamic_localization:check example/arb
```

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
| `{role, select, admin{...} other{...}}` | Chosen by text. The names of the cases are values the code passes and stay as they are in every language; see `unknownSelectCases`. |
| `{distance, number}` | An argument that is a number for the reader: written by `formatNumber`, see [Numbers](#numbers). |
| `'{'`, `'}'`, `'#'`, `''` | Literal braces, `#` and apostrophe. An apostrophe inside a word needs no quoting; one directly before `{` does (`l''{name}`). |

`plural`, `selectordinal` and `select` need an `other` case and can be nested. Messages are given as maps, one per
locale; nested maps become dotted keys (`cart.items`).

A name may have the dot itself: `{"cart.items": "..."}` is the same key as `{"cart": {"items": "..."}}`.
One map with both has two texts for one key, and the package does not pick one. In the shipped
messages the constructor throws a `FormatException` (`de/cart.items: Twice: a name with a dot and
a group lead to the same key`); in an update that key is rejected with the same sentence and
keeps its old text, and the other messages of the update apply.

A case of a `plural` or `selectordinal` is `=n`, one of `zero`, `one`, `two`, `few`, `many`, or
`other`. A case with another name parses and is never chosen; `unreachablePluralCases` lists it.

Plural categories follow the cardinal rules of CLDR 49 for every language in its table, 225
language codes. A locale uses the rule of its language (`de-AT` counts like `de`); European
Portuguese (`pt-PT`) is the one locale with a rule of its own. Some rules that are easy to get
wrong by hand:

| Language | Categories | Worth knowing |
| --- | --- | --- |
| French, Portuguese | `one`, `many`, `other` | 0 and 1.5 are `one`; a whole number of millions is `many` ("1 000 000 de jours") |
| Spanish, Italian, Catalan, `pt-PT` | `one`, `many`, `other` | only 1 is `one`; millions are `many` |
| Hindi, Bengali, Persian, Vietnamese | `one`, `other` | 0 is `one` too |
| Polish, Russian, Ukrainian, Belarusian | `one`, `few`, `many`, `other` | 22 is `few`, 12 and 25 are `many` |
| Lithuanian | `one`, `few`, `many`, `other` | 21 is `one`, 11 to 19 are `other`, a fraction is `many` |
| Romanian | `one`, `few`, `other` | 0, 2 to 19 and 101 to 119 are `few` |
| Slovenian, Hebrew | `one`, `two`, ... | a form for exactly two |
| Arabic, Welsh | all six | |

A message only needs the cases its text differs in: a French message with `one` and `other` shows
`other` for a million. `missingPluralCases` lists the messages that leave a form out, see
[Checking the shipped messages](#checking-the-shipped-messages). A number with a fraction is
read the way Dart prints it, so 1.5 has one digit after the point; a Dart number cannot carry
the zeros of "1.50". For a language CLDR does not list, or to count differently, pass your own
rule:
`Localizer(pluralRules: {'tlh': (n) => ...})`. When a rule throws, or names a case the message
does not have, the message is written with its `other` case.

A rule can also be built from the text CLDR writes it in, so it can come from a file or from the
server, next to the messages it is for:

```dart
final rule = pluralRuleFromCldr({
  'one': 'n % 10 = 1 and n % 100 != 11',
  'few': 'n % 10 = 2..4 and n % 100 != 12..14',
});
final l10n = Localizer(locale: 'xx', messages: messages, pluralRules: {'xx': rule});
```

The categories are tried from `zero` to `many`, and a number that fits none is `other`. The text
is read when the rule is built: a condition that cannot be read throws a `FormatException` there,
and the rule itself never throws. The operands are `n`, `i`, `v`, `w`, `f`, `t`, `c` and `e` with
`=`, `!=`, `%`, lists and ranges, as in `plurals.xml` today; the older words (`is`, `in`, `mod`)
are not read. The same function builds a rule for positions (`ordinalRules:`).

Positions (`selectordinal`) have their own rules, and most languages need none: German, Dutch,
Polish or Japanese write every position the same way, so `{n, selectordinal, other{#.}}` is the
whole message. Every language that has more than one form in CLDR 49 is built in:

| Forms besides `other` | Languages |
| --- | --- |
| `one` | French, Romanian, Malay, Irish, Armenian, Lao, Filipino, Vietnamese (`fr ro mo ms ga hy lo fil tl vi bal`), Hungarian, Nepali, Spanish, Swedish |
| `few` | Afrikaans, Belarusian, Turkmen, Ukrainian |
| `many` | Italian, Kazakh, Ladin, Ligurian, Sardinian, Sicilian, Venetian |
| `one`, `many` | Albanian, Cornish, Georgian |
| `one`, `two`, `few` | Bulgarian, Catalan, English, Konkani, Marathi, Scottish Gaelic |
| `one`, `two`, `many` | Macedonian |
| `one`, `few`, `many` | Azerbaijani |
| `zero`, `one`, `few` | Anii |
| `one`, `two`, `few`, `many` | Assamese, Bengali, Gujarati, Hindi, Odia |
| `zero`, `one`, `two`, `few`, `many` | Welsh |

A language that is not in the table has the single form `other`. In Spanish `one` covers the
positions written with *-er* before a masculine noun (1.er, 3.er, 21.er, but 11.º), so
`{n, selectordinal, one{#.er} other{#.º}} puesto` gives "3.er puesto" and "2.º puesto". Pass your
own rule for a language or a locale with `Localizer(ordinalRules: {'es-mx': (n) => ...})`.

## Numbers

The package has no number formats of its own; CLDR's would be most of its size. A number is
written the way Dart prints it, `12000 Schritte`, unless the app says how:

```dart
import 'package:intl/intl.dart';

final l10n = Localizer(
  locale: 'de-CH',
  messages: {
    'en': {'far': '{d, number} miles'},
    'de': {'steps': '{n, plural, one{# Schritt} other{# Schritte}}'},
  },
  formatNumber: (value, locale) => NumberFormat.decimalPattern(locale).format(value),
);

l10n.t('steps', args: {'n': 12000}); // 12'000 Schritte
l10n.t('far', args: {'d': 1234.5});  // 1,234.5 miles
```

- `formatNumber` writes the `#` of a `plural` or `selectordinal` and every `{n, number}`. A
  plain `{n}` is never formatted: it may be an order number or a year.
- It gets the current locale when the message is that locale's own or comes from one of its
  parents, so `de-CH` reading a `de` text gets Swiss digits. For a text from the fallback locale
  it gets the fallback locale: an English sentence gets an English number.
- The locale arrives lower-cased with `-` (`de-ch`). `NumberFormat` of package `intl` takes it
  that way.
- A whole number arrives as an `int`, also when the app passed `3.0`.
- When it throws, that one number is written the way Dart prints it and the rest of the message
  is as it should be. `NumberFormat` throws for a locale it has no data for.
- `{n, number}` takes no style (`{n, number, percent}` does not parse, and is rejected in an
  update). For a price or a percentage format the value in the app and pass the text; text in a
  `{n, number}` is written as it is.
- Infinity and NaN take the `other` case of a plural and are handed to `formatNumber` as they
  are.

## In a Flutter app

`Localizer` knows nothing about widgets. Listen to `changes` to rebuild:

```dart
StreamBuilder<void>(
  stream: l10n.changes,
  builder: (context, _) => Text(l10n.t('cart.checkout')),
);
```

`changes` fires when the locale is set to a different one, when an update applied at least one
message and when `revert` took one back.

The languages of the device come from `PlatformDispatcher`:

```dart
l10n.locale = l10n.pickLocale(
  PlatformDispatcher.instance.locales.map((locale) => locale.toLanguageTag()),
);
```

## Decisions

- **Shipped messages fail fast, downloaded ones fail soft.** A message in the constructor that does
  not parse throws with its locale and key: that is a bug to fix before release. The same mistake in
  `update` rejects that one message, reports it and leaves the working text in place.
- **The fallback locale is the contract.** The code calls `t('cart.items', args: {'count': n})`, so
  every translation of `cart.items` has to use exactly `count`. An update with other arguments is
  rejected; the fallback locale itself may change, because that comes with a code change. For the
  messages in the constructor a test asks `differingArguments`.
- **A plural without a form of its language is reported, not rejected.** `update` refuses what
  would break a page: a text that does not parse, an argument the code does not pass. A Polish
  message without `few` shows a wrong ending, and the message it would be refused in favour of
  is usually the same one or English. So it is applied, and `missingPluralCases` names it.
- **Only a case the fallback locale lacks is called unknown.** A `select` that leaves a case out
  is often right: a language with one word for "his", "her" and "their" writes `other` alone. A
  case nobody passes is never right, so `unknownSelectCases` lists that and nothing else, and a
  test can keep the list empty without a list of exceptions.
- **A plural case with an unknown name is reported, not rejected.** Refusing `One{...}` in the
  parser would be the stricter choice, and it would turn messages that are accepted today into
  errors: at the start of the app for shipped ones, in `update` for downloaded ones. The page
  such a message gives is readable, the `other` text, so it is treated like a missing form:
  applied, and listed by `unreachablePluralCases`. A rule of the app is taken to answer with
  one of the six categories; one that answers with a name of its own reaches a case this
  check lists.
- **One bad message does not block the rest.** Translators fix texts one at a time; an update is
  applied per key and the report says which keys did not make it.
- **Nothing throws while a page is built.** A missing key is returned as the key, a missing argument
  is shown as `{name}`. Both are visible on screen and `onMissing` reports the key. The functions
  the app passes in are held to the same rule: a plural or ordinal rule that throws gives the
  `other` case, a `formatNumber` that throws gives the number as Dart prints it, and what
  `onMissing` throws is dropped. A wrong word on one screen is a smaller fault than a screen that
  does not build.
- **A version is a claim about the whole locale.** "German is at version 8" is false while one
  message of version 8 was refused, so the version is not recorded then. The price is that the
  same download is asked for again until the text is fixed; the gain is that the fix arrives
  without anybody resetting anything.
- **The server can take back what it sent, not what the app was built with.** `removed` drops the
  downloaded text of a key and never the shipped one: the code still calls `t` with that key, and
  a page that shows `cart.checkout` instead of a word is worse than a text the server has retired.
- **The memory is the truth, the store is a copy.** A text that passed the checks is shown even
  when it could not be saved. Losing it at the next restart costs one more download; refusing it
  now would keep a correct text off the screen.
- **Saved updates are downloads, not shipped messages.** They fail soft every time they are read,
  also after a release that changed the fallback locale under them.
- **A number is formatted only where the message says it is one.** `#` counts something and
  `{n, number}` says so; `{id}` could be an order number, and "20.261.224" would be wrong in a
  way nobody notices in review.
- **Messages are parsed once**, when they are added, not on every lookup.
- **The plural rule comes from the locale the message was found in.** A Polish user who sees an
  English fallback text gets English plural forms for it. The same holds for positions.
- **The picked locale is the reader's, not the one the texts are filed under.** A reader in
  Switzerland with German texts gets `de-ch`. Lookup finds the `de` texts from there, a later
  update for `de-CH` is seen without picking again, and numbers are written for Switzerland.
- **Asking where a text comes from reports nothing.** `originOf` does not call `onMissing`: a
  debug screen that asks about every key would fill the report of missing keys with questions
  nobody showed a reader.
- **A neighbour of the first language comes before the second language.** Somebody who lists
  Portuguese (Portugal), then German, reads Brazilian Portuguese more easily than German.
- **An unknown language counts like English but has no ordinal forms.** For plurals the English
  rule is the common case. For positions a wrong guess would print "2nd" forms into a language
  that has none, so the default is the single form `other`.

## Limits

- There are no number, date or currency formats. `#` and `{n, number}` are written by the
  `formatNumber` the app passes, or the way Dart prints a number; a date or a price is formatted
  in the app and passed as text.
- Plural rules follow CLDR 49 (225 language codes). A fraction is read as Dart prints it: 1.50 counts as 1.5, and compact forms such as "1M" do not exist.
- A rule from `pluralRuleFromCldr` reads fractions the same way: `w` is `v`, `t` is `f`, and `c` and `e` are 0.
- Ordinal rules follow CLDR 49 (44 language codes, see the table above); a position that is a fraction or below zero is `other`.
- Locale matching is by prefix (`de-AT`, then `de`); there is no script or region inference.
  `pickLocale` knows no scripts either: when the only Chinese messages are `zh-Hant`, a reader of
  `zh-CN` gets them.
- Without a store, updates and versions are kept in memory and are gone after a restart.
- A store is read once, when the `Localizer` is created, and written synchronously on every update
  that applied something. Two `Localizer`s on one file overwrite each other.
- Without `build`, saved updates stay over the shipped messages after an app update, also when
  the new release ships a newer text for the same key. Pass `Localizer(build: ...)` to start
  clean after an update, or call `revert` for a locale.
- With `build`, a download is only as good as the build that made it: an app update drops all of
  them, also for locales whose shipped texts did not change. That costs one download per locale.
- `FileUpdateStore` needs `dart:io`. On the web use `MemoryUpdateStore` or your own `UpdateStore`.
- Compiled to JavaScript a number is written as JavaScript holds it. Dart prints the double 1.0
  as `1` there, so a plain `{n}` gives `1` where the VM gives `1.0`; `#` and `{n, number}` write
  a whole double without a fraction on both. An `int` above 2^53 does not keep its last digits
  there. The tests that do not need `dart:io` run both ways in CI.
- The command reads one directory of `<locale>.json` or `.arb` files. Of an `.arb` file it
  reads the messages, `@@locale` and the names of the placeholders under `@key`, not their
  types, formats or examples. It does not read a file that holds several locales, or folders
  inside the directory.
- Whether a file name ends with a locale is judged by its shape, not by a list of languages:
  `notes_for.arb` ends with what reads as a language, so with `"@@locale": "en"` it is a
  finding, and `--without=fileNames` is the way around it.

## Roadmap

- A small Flutter example with a language switch

## Develop

```sh
dart pub get
dart format --output=none --set-exit-if-changed .
dart analyze --fatal-infos
dart test
dart test -p node
dart run example/dynamic_localization_example.dart
dart run dynamic_localization:check example/l10n
dart run dynamic_localization:check example/arb
```

`test/example_test.dart` runs the example and compares every line it prints, so a change in
what the example says fails a test.

`dart test -p node` runs the tests compiled to JavaScript and needs Node.js. The test files
that read files or start the command use `dart:io` and are marked `@TestOn('vm')`, so that
run leaves them out.

To compare the built-in rules with a CLDR release, give the tool the two files of the release
(`common/supplemental/plurals.xml` and `ordinals.xml`); it downloads nothing:

```sh
dart run tool/check_cldr.dart path/to/plurals.xml path/to/ordinals.xml
```

It reads the conditions of every language with `pluralRuleFromCldr` and compares them with the
built-in rule for the whole numbers up to 20000, some millions and fractions with one and two
digits, and it checks the samples the file lists. It prints what differs and ends with exit
code 1 when something does.

CI does this with the files of CLDR 49: the workflow `CLDR check` fetches the two files from the
`release-49` tag of [unicode-org/cldr](https://github.com/unicode-org/cldr) and runs the tool
whenever a rule or the tool changes. The files are not part of this repository. To see what a
newer release would change, start the workflow by hand with the tag of that release.

## Licence

[MIT](LICENSE)
