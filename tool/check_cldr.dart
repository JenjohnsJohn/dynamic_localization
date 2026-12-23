// Compares the built-in plural and ordinal rules with a CLDR release.
//
//   dart run tool/check_cldr.dart path/to/plurals.xml path/to/ordinals.xml
//
// The files are common/supplemental/plurals.xml and ordinals.xml of the CLDR
// release (https://github.com/unicode-org/cldr). Nothing is downloaded.
//
// For every language of a file the conditions are read with
// `pluralRuleFromCldr` and compared with the built-in rule, number by
// number. The samples CLDR writes behind each condition are checked as
// well, as far as a Dart number can show them. The exit code is 1 when
// something differs.
import 'dart:io';

import 'package:dynamic_localization/dynamic_localization.dart';

/// The rules of one CLDR file.
final class CldrRules {
  CldrRules(this.ordinal, this.languages);

  /// Whether the file holds ordinal rules (`type="ordinal"`).
  final bool ordinal;

  /// Language code to its conditions, category to text, samples included.
  final Map<String, Map<String, String>> languages;
}

final _comment = RegExp(r'<!--.*?-->', dotAll: true);
final _type = RegExp(r'<plurals\s+type="(\w+)"');
final _group = RegExp(
  r'<pluralRules\s+locales="([^"]*)"\s*>(.*?)</pluralRules>',
  dotAll: true,
);
final _rule = RegExp(
  r'<pluralRule\s+count="(\w+)"\s*>(.*?)</pluralRule>',
  dotAll: true,
);

/// Reads a `plurals.xml` or `ordinals.xml`.
///
/// Only the three elements the files are made of are looked for; this is
/// not an XML parser. Throws a [FormatException] when the text has no
/// `<plurals type="...">` or no rules.
CldrRules readCldrRules(String xml) {
  final text = xml.replaceAll(_comment, '');
  final type = _type.firstMatch(text)?[1];
  if (type != 'cardinal' && type != 'ordinal') {
    throw const FormatException(
      'No <plurals type="cardinal"> or <plurals type="ordinal"> found',
    );
  }
  final languages = <String, Map<String, String>>{};
  for (final group in _group.allMatches(text)) {
    final conditions = {
      for (final rule in _rule.allMatches(group[2]!))
        rule[1]!: _unescape(rule[2]!).trim(),
    };
    for (final code in group[1]!.trim().split(RegExp(r'\s+'))) {
      if (code.isNotEmpty) languages[code] = conditions;
    }
  }
  if (languages.isEmpty) {
    throw const FormatException('No <pluralRules locales="..."> found');
  }
  return CldrRules(type == 'ordinal', languages);
}

String _unescape(String text) => text
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&amp;', '&');

/// The numbers every language is compared for: the whole numbers up to
/// 20000, some larger ones, and fractions with one and with two digits.
List<num> numbersToCompare() => [
  for (var i = 0; i <= 20000; i++) i,
  for (final i in const [100000, 999999, 1000000, 1000001, 2000000, 10000000])
    i,
  for (var whole = 0; whole <= 200; whole++)
    for (var digit = 1; digit <= 9; digit++) double.parse('$whole.$digit'),
  for (var whole = 0; whole <= 25; whole++)
    for (var digits = 1; digits <= 99; digits++)
      if (digits % 10 != 0)
        double.parse('$whole.${digits.toString().padLeft(2, '0')}'),
];

/// The numbers among the samples of a condition that a Dart number can
/// show: the ends of every range and every single value, without compact
/// numbers (`1c6`) and without fractions that end in a zero (`1.0`, `1.50`).
List<num> samplesOf(String condition) {
  final samples = <num>[];
  final parts = condition.split('@').skip(1);
  for (final part in parts) {
    final list = part.replaceFirst(RegExp(r'^(integer|decimal)'), '');
    for (final item in list.split(',')) {
      for (final text in item.split('~')) {
        final sample = text.trim();
        if (!RegExp(r'^\d+(\.\d*[1-9])?$').hasMatch(sample)) continue;
        samples.add(num.parse(sample));
      }
    }
  }
  return samples;
}

/// What differs between the built-in rules and [rules], one line each, at
/// most [perLanguage] lines for a language.
List<String> compareWithBuiltIn(
  CldrRules rules, {
  List<num>? numbers,
  int perLanguage = 5,
}) {
  final toCompare = numbers ?? numbersToCompare();
  final differences = <String>[];
  for (final MapEntry(key: code, value: conditions)
      in rules.languages.entries) {
    final builtIn = rules.ordinal ? ordinalRuleFor(code) : pluralRuleFor(code);
    final PluralRule fromFile;
    try {
      fromFile = pluralRuleFromCldr(conditions);
    } on FormatException catch (error) {
      differences.add('$code: cannot read the rule: ${error.message}');
      continue;
    }
    var found = 0;
    void differs(String line) {
      found++;
      if (found <= perLanguage) differences.add('$code: $line');
    }

    for (final n in toCompare) {
      // A position is a whole number; the built-in ordinal rules give
      // `other` for anything else.
      if (rules.ordinal && n is! int) continue;
      final expected = fromFile(n);
      final actual = builtIn(n);
      if (expected != actual) {
        differs('$n is $actual, the file says $expected');
      }
    }
    for (final MapEntry(key: category, value: condition)
        in conditions.entries) {
      for (final n in samplesOf(condition)) {
        if (rules.ordinal && n is! int) continue;
        final actual = builtIn(n);
        if (actual != category) {
          differs('sample $n is $actual, the file lists it under $category');
        }
      }
    }
    if (found > perLanguage) {
      differences.add('$code: ... and ${found - perLanguage} more');
    }
  }
  return differences;
}

void main(List<String> arguments) {
  if (arguments.isEmpty) {
    stderr.writeln(
      'Usage: dart run tool/check_cldr.dart <plurals.xml> [<ordinals.xml>]',
    );
    exitCode = 64;
    return;
  }
  final numbers = numbersToCompare();
  var failed = false;
  for (final path in arguments) {
    final CldrRules rules;
    try {
      rules = readCldrRules(File(path).readAsStringSync());
    } on FileSystemException catch (error) {
      stderr.writeln('$path: ${error.message}');
      exitCode = 66;
      return;
    } on FormatException catch (error) {
      stderr.writeln('$path: ${error.message}');
      exitCode = 65;
      return;
    }
    final differences = compareWithBuiltIn(rules, numbers: numbers);
    final kind = rules.ordinal ? 'ordinal' : 'cardinal';
    stdout.writeln(
      '$path: $kind rules of ${rules.languages.length} language codes, '
      '${differences.isEmpty ? 'no differences' : 'differences:'}',
    );
    for (final line in differences) {
      stdout.writeln('  $line');
    }
    failed = failed || differences.isNotEmpty;
  }
  if (failed) exitCode = 1;
}
