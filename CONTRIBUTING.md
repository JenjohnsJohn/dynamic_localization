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
dart run example/dynamic_localization_example.dart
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

Plural rules ("how many") and ordinal rules ("which position") are two tables in
`lib/src/plural.dart`, `_rules` and `_ordinalRules`, keyed by language code.

1. Take the rule from the CLDR "Language Plural Rules" chart and say in the pull request which
   version of the chart you read. Cardinal and ordinal rules of one language usually differ.
2. Write it as a function that returns `zero`, `one`, `two`, `few`, `many` or `other`. Languages
   that share a rule share the function (`_eastSlavic`, `_czech`).
3. Say in the doc comment of `pluralRuleFor` or `ordinalRuleFor` what the rule does with numbers it
   does not cover exactly. The built-in rules are exact for whole numbers; fractions are simplified
   and the docs say how.
4. Add a test next to the existing ones in `test/pattern_test.dart` with the numbers where the
   category changes (for Polish: 1, 2, 4, 5, 12, 22, 25).
5. Add the language to the lists in the README and a line to `CHANGELOG.md`.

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
