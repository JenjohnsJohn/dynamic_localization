## 0.14.0

- `dart run dynamic_localization:check <directory>` has a second check of its own for `.arb`
  files, `fileNames`: a file whose `"@@locale"` is one locale while its name ends with
  another. A copied `app_en.arb` that was renamed and still says `"en"` is read as English,
  and before this the only sign was `app_de.arb and app_en.arb are both the locale en`, or
  none when the original was gone:
  `en: app_de.arb has "@@locale": "en", and its name ends with another locale`.
- The `"@@locale"` stays the locale the file is checked as. The line comes after the findings
  of `check()`, before the placeholders of the same locale, is counted in the first line and
  makes the exit code 1.
- A name ends with a locale when what follows one of its underscores reads as one: a language
  of two or three letters, then a script of four letters and a region of two letters or three
  digits, each optional (`app_de.arb`, `app_de_AT.arb`, `app_zh_Hant_TW.arb`), or when the
  whole name does with a language of two letters (`de.arb`, `de_AT.arb`). When any such
  ending is the `"@@locale"`, the two agree (`my_app_en.arb` with `"en"`). A name without
  one, like `strings_for_german.arb`, fits every `"@@locale"`.
- A directory that passed can now end with exit code 1. `--without=fileNames` leaves the check
  out and `--only=fileNames` asks it alone; the line for an unknown check and `--help` list
  the name.
- `example/arb` has three `.arb` files with the texts of `example/l10n` (`app_en.arb`,
  `app_de.arb`, `app_de_AT.arb`), and CI runs the command over them.
- Fixed: compiled to JavaScript (Flutter web, `dart compile js`), `t` threw
  `Unsupported operation: Infinity.toInt()` for an infinite number in a `plural`, a
  `selectordinal` or `{n, number}`, and `missingPluralCases` did for one in `numbers`. It is
  written `Infinity` and takes the `other` case, as on the VM. Every whole number is an `int`
  there, infinity too, and the number was truncated to be written.
- CI runs the tests that do not need `dart:io` compiled to JavaScript as well
  (`dart test -p node`).

## 0.13.0

- `dart run dynamic_localization:check <directory>` reads `.arb` files too, so a Flutter app
  that ships `lib/l10n/app_en.arb` can ask the seven checks about them in a CI step. The
  locale of a file is its `"@@locale"`, or the name after the first underscore
  (`app_de_AT.arb` is `de-at`), or the whole name (`de.arb`). Entries that start with `@`
  are not messages. Before, such a directory was answered with `No .json file in <path>`.
- With exit code 2 the command names what it could not read in an `.arb` file: an entry that
  is not text (`app_de.arb: "cart" is not text`), an `"@@locale"` that is not text or is
  empty, a message that does not parse, a file without a message.
- `.json` and `.arb` files of one directory are read together; two files for one locale are
  refused as before. When the fallback locale has no file and the directory has `.arb`
  files, the line is `No file for the locale en in <path>: ...`, because the name of the
  missing file is not known.
- A directory with neither kind of file is answered with `No .json or .arb file in <path>`
  (it was `No .json file in <path>`).
- A placeholder that `@key` declares in an `.arb` file and the message of `key` does not use
  is a finding of the command, listed after those of `check()` and counted in the first line:
  `en/greeting: "@greeting" declares {nmae}, which the message does not use`. An argument
  that is not declared is not one. `--without=placeholders` and `--only=placeholders` take
  the name next to those of `Check`, and the line for an unknown check lists it.
- Nothing changes in the library: `Localizer`, `check()` and `update` are as in 0.12.0, and
  a directory of `.json` files alone is read as before.

## 0.12.0

- `Localizer.emptyMessages(locale)` lists the keys of exactly that locale whose message is
  empty, or spaces and line breaks alone, while the same key in the fallback locale has a text:
  `Empty, en has a text` / `Only spaces, en has a text`. A translation tool often writes `""`
  for what nobody has translated yet. Such a key is not missing, so `t` writes the empty
  message and none of the six older checks listed it unless the fallback text has arguments.
- A message that is empty in the fallback locale too is not listed, and neither is a message
  with an argument or a block (`{n, plural, other{}}`). Empty for the fallback locale.
- `check()` asks it as its seventh check, `Check.emptyMessage`, after the other six of a locale.
  A test with `expect(l10n.check().findings, isEmpty)` can fail after this update where a
  shipped file has such a message; `check(without: {Check.emptyMessage})` leaves it out. An
  exhaustive `switch` over `Check` needs the new case.
- `dart run dynamic_localization:check <directory>` asks `check()` of a directory with one
  `<locale>.json` per locale and prints the report. The exit code is 0 when nothing was found,
  1 when something was, and 2 when the files were not checked. `--fallback=<locale>`,
  `--without=<checks>` and `--only=<checks>` are the fallback locale and the `without:` and
  `only:` of `check()`. For a CI step in an app that has no test over its files yet.
- With exit code 2 the command says why on stderr: every message that does not parse, with its
  file and key (the constructor of `Localizer` stops at the first), a value that is neither a
  text nor a group, a file that is not a JSON object or has no message, no file for the
  fallback locale, two files for one locale. The package still has no dependencies; the
  command is `bin/check.dart` and uses `dart:io`, the library does not.
- A key that two entries of one map lead to, `{"cart.total": "...", "cart": {"total": "..."}}`,
  is no longer decided by the order of the map. The constructor throws a `FormatException`
  (`de/cart.total: Twice: a name with a dot and a group lead to the same key`), `update`
  rejects that key with the same sentence, keeps its old text and does not record the version,
  and the command lists it with exit code 2. Before, the entry that came later in the map won
  and nothing said so. Shipped files with such a pair now stop the app at the constructor: take
  one of the two entries out.
- Apart from that, nothing changes in what `update` accepts or in what `t` writes: an update
  can still bring an empty message.

## 0.11.0

- `Localizer.check()` asks the six checks of every locale that has a message and returns one
  `CheckReport`: `expect(l10n.check().findings, isEmpty)` is the whole test over the shipped
  files, without a list of locales. A `Finding` has its `locale`, `key`, `check` (the new enum
  `Check`) and `sentence`, and prints as `de/greeting: Arguments {nmae} differ from {name} in en`;
  the report prints the count, the locales and a line for each finding.
- Every check counts what its method counts and uses its sentences. A missing key says
  `No message, shown in en` and an extra one `Not a key of en`.
- `without:` names the checks to leave out, for example `Check.missingKey` in an app that ships
  a language before it is fully translated: `check(without: {Check.missingKey})`. `only:` names
  the checks to ask; a check named in both is left out. `numbers:` goes to `missingPluralCases`.
- `CheckReport.of(check)` and `CheckReport.forLocale(locale)` narrow the findings;
  `CheckReport.locales` has the locales that were looked at.
- Nothing changes in the six methods, in what `update` accepts or in what `t` writes.

## 0.10.0

- `Localizer.missingPluralCases(locale)` lists the keys of exactly that locale whose `plural` or
  `selectordinal` has no case for a form the language has, each with a sentence that names the
  forms and a number for each: `plural of {count} has no case for few (2), many (0)`. Such a
  message parses and every number gets a text, the `other` case, so neither the constructor nor
  `update` refuses it; a Polish message with the two cases of its English original writes
  "5 pliki". This is the check for it, for the same test as `missingKeys`, `extraKeys` and
  `differingArguments`.
- A number goes through a block the way `t` takes it: an exact case (`=1`) covers its number,
  and the rule names the form of what is left after an `offset:`. The rules are the ones `t`
  uses for the locale, the ones given to the constructor included.
- The whole numbers from 0 to 200 are tried. `numbers:` takes others, for example a million for
  the `many` of French and Spanish, or `1.5` for the form Czech has for fractions.
- `Localizer.unknownSelectCases(locale)` lists the keys of exactly that locale whose `select`
  has a case the same key in the fallback locale does not have:
  `select of {gender} has the case weiblich that en does not have (en has female, male)`. The
  code passes the values the fallback locale has cases for, so a case that was translated along
  with its text, misspelt or written with a capital is never chosen and its readers get `other`.
  Cases are compared by argument over every `select` of the message. A case the translation
  leaves out is not listed, and neither is a `select` on an argument the fallback locale has
  none on. Empty for the fallback locale.
- `Localizer.unreachablePluralCases(locale)` lists the keys of exactly that locale whose
  `plural` or `selectordinal` has a case that no number is given:
  `plural of {count} has the case One that no number reaches`. A case is `=n` written as the
  number is, one of the six categories, or `other`; `One`, `on`, `1`, `=01` and `=1.0` parse
  and are never chosen. Whether the language has the category is not asked, and a rule of the
  app is taken to answer with one of the six. `Pattern.unreachableCases` (in `src/`) has the
  sentences of one message.
- `Pattern.selectCases` (in `src/`) has the case names of a message's `select` blocks by argument.
- Nothing changes in what `update` accepts or in what `t` writes.

## 0.9.0

- `update(locale, messages, removed: [...])` takes the keys the server no longer has for the
  locale, so an answer to "what changed since?" can also say what went away. A key an earlier
  update had added has no message in the locale afterwards and is looked up in the parents and
  the fallback locale again; a key the app was built with shows its shipped text again. A key no
  update touched is left alone, and so is a key the same update brings a message for.
- `UpdateReport.removed` lists the keys that were taken back, each once, in the order given.
  `toString()` names them when there are any.
- Removing does not hold the version back, and an update that only removes records its version.
  The store is saved and `changes` fires once for the whole update.
- No change for an update without `removed`.
- `Localizer.extraKeys(locale)` lists the keys of exactly that locale that the fallback locale
  does not have: what a rename or a typing mistake left behind. It is the other half of
  `missingKeys`, for a test over the shipped messages; the README has a section on the two.
- `Localizer.differingArguments(locale)` lists the keys of exactly that locale whose message
  uses other arguments than the same key in the fallback locale, each with the sentence `update`
  rejects such a message with (`Arguments {nmae} differ from {name} in en`). Updates were always
  checked for this; the messages given to the constructor are not, and this is the check for
  them, for the same test as `missingKeys` and `extraKeys`. It also lists the translations that
  have not followed an update of the fallback locale that changed the arguments of a key.

## 0.8.0

- `Localizer(formatNumber: ...)` says how numbers in messages are written, for example with the
  `NumberFormat` of package `intl` (the README has the line). It writes the `#` of a `plural`
  or `selectordinal` and the new `{n, number}`. Without it nothing changes: a number is written
  the way Dart prints it. `NumberFormatter` is the type of the function.
- `{n, number}` is new message syntax: an argument that is a number for the reader. It takes no
  style. A message with it did not parse before, so an update that brought one was rejected; a
  plain `{n}` is still never formatted.
- The formatter gets the current locale for a message of that locale or one of its parents
  (`de-ch` for a `de` text) and the fallback locale for a fallback text. A whole number arrives
  as an `int`. When the formatter throws, that one number is written the way Dart prints it.
- `Localizer.pickLocale` takes the languages a reader prefers, most wanted first, and answers
  with the locale to use: the first one that has messages itself or in a parent (the answer is
  then the reader's own locale, `de-ch` for German texts), otherwise another locale of the same
  language (`pt-br` for `pt-PT`), otherwise the fallback locale. `Localizer.locales` lists the
  locales that have messages.
- `Localizer.originOf` says where the text of a key comes from: a `MessageOrigin` with the
  `locale` the message is in, `fallback` (neither the reader's locale nor a parent has the key)
  and `updated` (an update brought the text, as opposed to the messages the app was built
  with). It is null for a key without a message. It calls neither `onMissing` nor a rule.
- Fixed: `t` threw for a `plural` or `selectordinal` whose number was infinity, NaN or a double
  too large for an `int` (1e21). Infinity and NaN now take the `other` case; a large double
  gets the case of its last digits (1e21 is a whole number of millions) and `#` writes it as
  Dart prints it. `pluralRuleFor` and `ordinalRuleFor` no longer throw for these numbers
  either.
- Fixed: `t` threw when a rule passed to `Localizer(pluralRules: ...)` or
  `Localizer(ordinalRules: ...)` threw, and when `onMissing` did. A rule that throws now gives
  the `other` case of that one `plural` or `selectordinal`, with the number still written in
  it, and the rest of the message is as it should be; the key is returned when `onMissing`
  throws. The built-in rules and the ones from `pluralRuleFromCldr` never threw.

## 0.7.0

- `Localizer(build: ...)` takes the build of the app, for example its build number. Saved
  updates are then applied only when the same build saved them; after an app update the app
  starts with the messages and versions it ships, so a newer shipped text is not covered by an
  older download. `restored.discarded` lists the locales that were left out and
  `restored.discardedBuild` the build that saved them. Updates saved without a build are left
  out too. Without `build` nothing changes.
- `SavedUpdates` has a `build`, written as `"build"` next to `"format"` in the JSON. A file
  without it reads as before; an own `UpdateStore` that goes through `toJson` and
  `SavedUpdates.fromJson` needs no change.
- `Localizer.revert` takes updates back, so the messages the app was built with are in use
  again. `revert('de')` drops every update of the locale and the version they recorded, for a
  release that ships newer texts than the saved downloads. `revert('de', keys: [...])` takes back
  single messages and keeps the version. The new state is saved to the store, `changes` fires
  once, and the `RevertReport` lists the keys, the dropped version and a save error.
- `pluralRuleFromCldr` builds a rule from conditions in the text CLDR writes them in, such as
  `{'one': 'n % 10 = 1 and n % 100 != 11'}`. A rule for a language that is not built in, or for
  positions, can now come from a file or from the server and be passed to
  `Localizer(pluralRules: ...)` or `Localizer(ordinalRules: ...)`. A condition that cannot be
  read throws a `FormatException` when the rule is built; the rule itself never throws.
- The operands are `n`, `i`, `v`, `w`, `f`, `t`, `c` and `e`, with `=`, `!=`, `%`, lists and
  ranges. A fraction is read the way Dart prints it, so `w` is `v`, `t` is `f`, and `c` and `e`
  are 0. The older words of the syntax (`is`, `in`, `within`, `not`, `mod`) are not read.
- `tool/check_cldr.dart` compares the built-in plural and ordinal rules with the `plurals.xml`
  and `ordinals.xml` of a CLDR release, number by number. With the rules of CLDR 49 it found
  the differences below.
- Fixed: `ordinalRuleFor` takes a locale as well as a language, as `pluralRuleFor` does.
  `ordinalRuleFor('kok-Latn')` and `ordinalRuleFor('en_GB')` gave `other` for every position. A
  `Localizer` was not affected, it asked with the language.
- Fixed: `pluralRuleFor('und')`, the code for a language that is not known, has the single form
  `other`, as in CLDR; it got the English rule. Any other code that is not in the table still
  gets the English rule.
- Fixed: `pluralRuleFor('root')` has the single form `other` as well. `root` is the name the
  `plurals.xml` of a CLDR release gives the entry for a language that is not known; it got the
  English rule. Found by running the tool on the two files of CLDR 49, which now happens in CI
  (`.github/workflows/cldr.yml`) whenever a rule or the tool changes.

## 0.6.0 - 2026-12-22

- Ordinal rules for every language that has more than one form in CLDR 49, 44 language codes in
  all. New are Spanish, Catalan, Romanian, Bulgarian, Macedonian, Belarusian, Albanian, Georgian,
  Kazakh, Azerbaijani, Turkmen, Afrikaans, Hindi, Gujarati, Marathi, Konkani, Bengali, Assamese,
  Odia, Nepali, Welsh, Scottish Gaelic, Irish, Cornish, Malay, Filipino, Armenian, Lao, Baluchi,
  Anii, Ladin, Ligurian, Sardinian, Sicilian and Venetian. The README has the table of forms.
- A message in one of these languages that has only an `other` case reads as before. A case such
  as `one{...}` in a Spanish or Catalan message, which was never chosen until now, is chosen
  where the rule says so.
- Plural rules for every language in the cardinal table of CLDR 49, 225 language codes; 22 were
  built in before. New are, among others, Spanish, Italian, Portuguese, Catalan, Danish,
  Romanian, Bulgarian, Croatian, Serbian, Slovenian, Lithuanian, Latvian, Estonian, Hebrew, Hindi,
  Bengali, Persian, Irish and Welsh. Until now these languages got the English rule.
- `pluralRuleFor` takes a locale as well as a language. European Portuguese (`pt-PT`), where 0 is
  not `one`, has its own rule, and a `Localizer` with the locale `pt-PT` uses it.
- Changed, because CLDR 49 says so: in French a whole number of millions is `many`, and in
  Vietnamese everything from 0 to 1 is `one`. A message without that case shows `other`, as
  before.
- A fraction is read the way Dart prints it (1.5 has one digit after the point). The built-in
  languages of 0.5.0 give the same category for fractions as before; the sign of a number is now
  ignored in every language, so -1 is `one` in English and French.
- A rule passed to `Localizer(pluralRules: ...)` or `Localizer(ordinalRules: ...)` still comes
  first.

## 0.5.0 - 2026-12-21

- A store, so applied updates and their versions survive a restart: `Localizer(store: ...)`.
  `UpdateStore` is the interface (`load` and `save`), `MemoryUpdateStore` keeps the state in
  memory, and `FileUpdateStore` in `package:dynamic_localization/file_store.dart` keeps it in one
  JSON file that is written to a temporary file and renamed. The main library still has no
  `dart:io` and runs on the web.
- On start the saved updates are applied over the shipped messages with the checks of `update`.
  A saved message that no longer passes is skipped, and a store that cannot be read counts as
  empty. Neither throws; `Localizer.restored` (a `RestoreReport`) says what happened.
- Every update that applied a message or recorded a version is saved, as the whole state. When
  saving fails the update still applies and `UpdateReport.saveError` holds the error.
- `SavedUpdates` and `SavedLocale` are the saved state, with `toJson` and `fromJson` for the wire
  format (`format: 1`). A version the app ships with is not saved; a saved version replaces it.

## 0.4.1

- Docs: the README says the package is on pub.dev and installs it with
  `dart pub add dynamic_localization`. No code changes.

## 0.4.0

- A version per locale, so an app can ask a server only for what changed:
  `update(locale, messages, version: ...)` records it, `versionOf(locale)` and `versions` read it,
  and `Localizer(versions: ...)` takes the versions the app ships with.
- The version is recorded only when no message of the update was rejected; `UpdateReport.version`
  says whether it was. An update without messages records it too.
- A version is text the package stores and hands back. It is never compared or parsed.

## 0.3.0

- `selectordinal` for positions: `{place, selectordinal, one{#st} two{#nd} few{#rd} other{#th}}`.
  It takes exact `=n` cases, `#` and `offset:` like `plural`, and picks its category with the
  ordinal rule of the language.
- Ordinal rules for English, French, Hungarian, Italian, Swedish, Ukrainian and Vietnamese; every
  other language has the single form `other`. `ordinalRuleFor` returns the built-in rule, and
  `Localizer(ordinalRules: ...)` takes your own per language or locale.
- The message for an unknown type now names all three: plural, selectordinal and select.

## 0.2.0

- `offset:` in plurals: `{n, plural, offset:1 =1{{who}} one{{who} and one other} other{{who} and # others}}`.
  The offset is taken off the number before the plural category is chosen and before `#` is
  written; exact `=n` cases compare the number itself, as in ICU MessageFormat.

## 0.1.0

- `Localizer`: messages per locale from nested maps, lookup through the region, the language and a
  fallback locale, `onMissing` for keys that are nowhere.
- Message syntax: `{name}` arguments, ICU-style `plural` (with `=n` cases and `#`) and `select`,
  apostrophe quoting.
- Plural rules for 22 languages, and your own rule per language or locale.
- `update`: replace messages at runtime; a message that does not parse or changes its arguments is
  rejected and reported, the others apply.
- `changes` stream, `missingKeys`.
