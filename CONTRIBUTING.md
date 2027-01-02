# Contributing

Issues and pull requests are welcome. The package is small on purpose, so the most useful
contributions are messages that are formatted wrongly, plural and ordinal rules for more languages,
and reports from apps that replace texts at runtime.

## Checks

Every pull request has to pass what CI runs:

```sh
dart pub get
dart format --output=none --set-exit-if-changed .
dart analyze --fatal-infos
dart test
dart test -p node
dart run example/dynamic_localization_example.dart
dart run dynamic_localization:check example/l10n
dart run dynamic_localization:check example/arb
dart pub publish --dry-run
```

## Reporting a problem

Please include:

- the message as it is written, for example `{n, plural, one{# file} other{# files}}`;
- the locale it is stored under, the locale of the `Localizer` and the fallback locale;
- the arguments you passed, what `t` returned and what you expected;
- for a rejected update: the entry of `UpdateReport.rejected`.

Texts from a real app are fine when they contain nothing about its users. A shortened message that
still shows the problem is better.

## Adding a rule for a language

Plural rules ("how many") are in `lib/src/cardinal_rules.dart`, one function per group of
languages that share a rule, and the table `_groups` that names the languages. Ordinal rules
("which position") are the table `_ordinalRules` in `lib/src/plural.dart`. Both follow CLDR 49.

1. Take the rule from `common/supplemental/plurals.xml` or `ordinals.xml` of the CLDR release and
   say in the pull request which release you read. Cardinal and ordinal rules of one language
   usually differ.
2. Write it as a function that returns `zero`, `one`, `two`, `few`, `many` or `other`. A cardinal
   rule gets the number as `Operands` (`i`, `v`, `f`, named as in CLDR); languages that share a
   rule share the function (`_eastSlavic`, `_czech`).
3. Add a test with the numbers where the category changes (for Polish: 1, 2, 4, 5, 12, 22, 25),
   and one fraction: `test/cardinal_rules_test.dart` for plurals, `test/pattern_test.dart` for
   positions.
4. Run `dart run tool/check_cldr.dart path/to/plurals.xml path/to/ordinals.xml` with the files
   of the release. It compares every built-in rule with the text of the file and has to end
   with "no differences". The workflow `CLDR check` runs the same on your pull request with the
   files of CLDR 49.
5. When a new CLDR release changes a rule, change the function, say so in `CHANGELOG.md` under
   "Changed", and update the release number in the README and the doc comments.

A language whose positions all look the same (`1.`, `2.`) needs no ordinal rule: `other` is the
default.

## Changing the message syntax

The parser is `lib/src/pattern.dart`. A change there needs tests for the text it accepts, for the
text it rejects, and for `Pattern.arguments`, because `Localizer.update` compares the arguments of
an incoming message with the fallback locale. New syntax follows ICU MessageFormat where ICU has
it, so that messages can be moved between tools.

## What stays out

- Downloading, caching and scheduling. `update` takes a decoded map; where it comes from belongs
  to the app.
- Flutter. The package is pure Dart; widgets that rebuild on `changes` belong in the app or in a
  separate package.
- Dependencies. The package has none, and a feature that needs one should be a separate package.
- Throwing while a page is built. A missing key or argument stays visible on screen; a missing
  key is also reported through `onMissing`.

## Style

- Public API has doc comments that say what happens at the edges (missing key, missing argument,
  a number the rule does not cover).
- Shipped messages fail when the `Localizer` is created; downloaded messages are rejected one by
  one and never throw.
- Commit messages follow Conventional Commits (`feat:`, `fix:`, `docs:`, `test:`, `chore:`).
- Behaviour changes come with a test and a line in `CHANGELOG.md`.
