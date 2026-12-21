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
