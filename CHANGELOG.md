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
