import 'dart:convert';
import 'dart:io';

import 'package:dynamic_localization/src/localizer.dart';
import 'package:dynamic_localization/src/pattern.dart';

/// `dart run dynamic_localization:check <directory>`: the checks of
/// `Localizer.check()` over a directory of `<locale>.json` files or of
/// `.arb` files. `--help` says the rest.
void main(List<String> arguments) {
  exitCode = runCheck(arguments, out: stdout, err: stderr);
}

/// What `dart run dynamic_localization:check --help` prints.
final String checkUsage = [
  'Checks the message files of a directory, one <locale>.json per locale.',
  'An .arb file is read too: its locale is its "@@locale", or the name',
  'after the first underscore (app_de.arb), and its "@" entries are no',
  'messages. A placeholder that "@key" declares and the message of the',
  'key does not use is a finding, and so is a "@@locale" next to a file',
  'name that ends with another locale (app_de.arb with "en").',
  '',
  'Usage: dart run dynamic_localization:check [options] <directory>',
  '',
  '  --fallback=<locale>   The locale every key exists in (default: en).',
  '  --without=<checks>    Checks to leave out, separated by commas.',
  '  --only=<checks>       The checks to ask; a check named in both is',
  '                        left out.',
  '  -h, --help            Prints this text.',
  '',
  'Checks: ${_checkNames.join(', ')}.',
  '"$placeholdersCheck" and "$fileNamesCheck" are asked of .arb files alone.',
  '',
  'Exit code 0: nothing found. 1: something found, one line for each.',
  '2: not checked, because of the options, the directory or a file the',
  'app could not start with.',
].join('\n');

/// The name of the one check the command asks itself, of `.arb` files: a
/// placeholder declared under `@key` that the message of `key` does not
/// use. For `--without` and `--only`, next to the names of [Check].
const String placeholdersCheck = 'placeholders';

/// The name of the command's second check of `.arb` files: a file whose
/// `"@@locale"` is one locale while its name ends with another, as
/// `app_de.arb` with `"@@locale": "en"` does. For `--without` and `--only`.
const String fileNamesCheck = 'fileNames';

final List<String> _checkNames = [
  for (final check in Check.values) check.name,
  placeholdersCheck,
  fileNamesCheck,
];

/// The command: reads every `<locale>.json` and every `.arb` file of a
/// directory and asks [Localizer.check] about them. Returns the exit code.
///
/// An `.arb` file is the locale its `@@locale` names, or the one in its
/// name after the first underscore (`app_de_AT.arb`), or its whole name
/// (`de.arb`). Its entries that start with `@` are not messages. A
/// placeholder that `@key` declares and the message of `key` does not use
/// is a finding of its own, [placeholdersCheck], listed after the others.
/// So is a file whose `@@locale` and name say two locales,
/// [fileNamesCheck]: the `@@locale` is the one that is checked, and the
/// line says that the name reads differently.
///
/// The report goes to [out], as [CheckReport] prints it. With exit code 2
/// nothing was checked and [err] has a line for each reason: an option that
/// is not known, a directory or a fallback file that is not there, a file
/// that is not a JSON object or has no message, and every message the
/// constructor of [Localizer] would throw for. All of them are listed, not
/// only the first. Never throws.
int runCheck(
  List<String> arguments, {
  required StringSink out,
  required StringSink err,
}) {
  var fallback = 'en';
  Set<Check>? only;
  var without = <Check>{};
  final onlyOwn = <String>{};
  final withoutOwn = <String>{};
  final paths = <String>[];
  final mistakes = <String>[];

  // The checks [names] has; the command's own checks among them go to
  // [own] by name.
  Set<Check> checks(String names, Set<String> own) {
    final found = <Check>{};
    for (final name in names.split(',').map((name) => name.trim())) {
      if (name.isEmpty) continue;
      final check = Check.values.where((check) => check.name == name);
      if (name == placeholdersCheck || name == fileNamesCheck) {
        own.add(name);
      } else if (check.isEmpty) {
        mistakes.add('Unknown check "$name" (${_checkNames.join(', ')})');
      } else {
        found.add(check.single);
      }
    }
    return found;
  }

  for (var i = 0; i < arguments.length; i++) {
    final argument = arguments[i];
    if (argument == '-h' || argument == '--help') {
      out.writeln(checkUsage);
      return 0;
    }
    if (!argument.startsWith('-') || argument == '-') {
      paths.add(argument);
      continue;
    }
    final cut = argument.indexOf('=');
    final name = cut < 0 ? argument : argument.substring(0, cut);
    if (!const {'--fallback', '--without', '--only'}.contains(name)) {
      mistakes.add('Unknown option "$name"');
      continue;
    }
    String? value;
    if (cut >= 0) {
      value = argument.substring(cut + 1);
    } else if (i + 1 < arguments.length && !arguments[i + 1].startsWith('-')) {
      value = arguments[++i];
    }
    if (value == null || value.trim().isEmpty) {
      mistakes.add('"$name" needs a value');
    } else if (name == '--fallback') {
      fallback = value;
    } else if (name == '--without') {
      without = {...without, ...checks(value, withoutOwn)};
    } else {
      only = {...?only, ...checks(value, onlyOwn)};
    }
  }
  if (paths.length != 1) {
    mistakes.add(
      paths.isEmpty
          ? 'No directory given'
          : 'One directory at a time: ${paths.join(', ')}',
    );
  }
  if (mistakes.isNotEmpty) {
    mistakes.forEach(err.writeln);
    err.writeln('--help prints the options.');
    return 2;
  }

  final path = paths.single;
  final problems = <String>[];
  final messages = <String, Map<String, Object?>>{};
  final fileOf = <String, String>{};
  final unusedOf = <String, List<String>>{};
  final misnamedOf = <String, String>{};
  try {
    final directory = Directory(path);
    if (!directory.existsSync()) {
      err.writeln('No directory $path');
      return 2;
    }
    final files = [
      for (final entry in directory.listSync())
        if (entry is File && (_isJson(entry.path) || _isArb(entry.path))) entry,
    ]..sort((a, b) => a.path.compareTo(b.path));
    if (files.isEmpty) {
      err.writeln('No .json or .arb file in $path');
      return 2;
    }
    for (final file in files) {
      final name = file.path.split(RegExp(r'[/\\]')).last;
      final String locale;
      Map<String, Object?>? tree;
      if (_isArb(name)) {
        final arb = _readArb(file, name, problems);
        // A file that could not be read has no locale to compare. It is
        // in the problems, which is what keeps the rest from passing.
        if (arb == null) continue;
        locale = arb.locale;
        tree = arb.messages;
        final written = arb.written;
        if (written != null && _endsWithAnotherLocale(name, locale)) {
          misnamedOf.putIfAbsent(
            locale,
            () =>
                '$locale: $name has "@@locale": "$written", and its name '
                'ends with another locale',
          );
        }
        unusedOf.putIfAbsent(
          locale,
          () => _unusedPlaceholders(arb.entries, locale, tree!),
        );
      } else {
        locale = _normalise(name.substring(0, name.length - 5));
      }
      final earlier = fileOf[locale];
      if (earlier != null) {
        problems.add('$earlier and $name are both the locale $locale');
        continue;
      }
      fileOf[locale] = name;
      tree ??= _read(file, name, problems);
      if (tree != null && tree.isNotEmpty) messages[locale] = tree;
    }
  } on FileSystemException catch (error) {
    err.writeln('$path cannot be read: ${error.message}');
    return 2;
  }

  final reference = _normalise(fallback);
  if (!fileOf.containsKey(reference)) {
    // With .arb files the name of the missing file is not known: it could
    // be app_en.arb or any file with "@@locale": "en".
    final arb = fileOf.values.any(_isArb);
    problems.add(
      '${arb ? 'No file for the locale $reference' : 'No $reference.json'} '
      'in $path: the fallback locale has no file. '
      'Pass --fallback=<locale> when it is another one.',
    );
  }
  if (problems.isNotEmpty) {
    err.writeln('Not checked:');
    problems.forEach(err.writeln);
    return 2;
  }

  final report = Localizer(
    locale: reference,
    fallbackLocale: reference,
    messages: messages,
  ).check(only: only, without: without);
  bool asked(String check) =>
      !withoutOwn.contains(check) && (only == null || onlyOwn.contains(check));
  final names = asked(fileNamesCheck);
  final placeholders = asked(placeholdersCheck);
  // The command's own findings, locale by locale: the line about the
  // file's name, then its placeholders.
  final own = [
    for (final locale in {
      ...misnamedOf.keys,
      ...unusedOf.keys,
    }.toList()..sort()) ...[
      if (names && misnamedOf.containsKey(locale)) misnamedOf[locale]!,
      if (placeholders) ...?unusedOf[locale],
    ],
  ];
  if (own.isEmpty) {
    out.writeln(report);
    return report.isClean ? 0 : 1;
  }
  // The findings of check() first, as it orders them, then the command's
  // own; the first line counts both.
  final count = report.findings.length + own.length;
  out.writeln(
    '${count == 1 ? '1 finding' : '$count findings'} in '
    '${report.locales.join(', ')}',
  );
  report.findings.forEach(out.writeln);
  own.forEach(out.writeln);
  return 1;
}

final RegExp _language = RegExp(r'^[A-Za-z]{2,3}$');
final RegExp _script = RegExp(r'^[A-Za-z]{4}$');
final RegExp _region = RegExp(r'^([A-Za-z]{2}|[0-9]{3})$');

/// Whether [parts] read as a locale: a language of two or three letters,
/// then a script of four letters, a region of two letters or three
/// digits, both or neither (`de`, `de_AT`, `zh_Hant_TW`, `es_419`).
bool _isLocale(List<String> parts) {
  if (parts.isEmpty || parts.length > 3) return false;
  if (!_language.hasMatch(parts.first)) return false;
  final rest = parts.sublist(1);
  if (rest.isNotEmpty && _script.hasMatch(rest.first)) rest.removeAt(0);
  if (rest.isNotEmpty && _region.hasMatch(rest.first)) rest.removeAt(0);
  return rest.isEmpty;
}

/// Whether the name of the `.arb` file [name] ends with a locale and no
/// ending of it is [locale], the file's normalised `@@locale`.
///
/// The endings are what follows each underscore, and the whole name:
/// `my_app_de_AT.arb` has `app_de_AT`, `de_AT`, `AT` and itself. When one
/// of them is [locale] the two agree. Otherwise they disagree when one of
/// them has the shape of a locale ([_isLocale]); of the whole name that
/// asks for a language of two letters, so `app.arb` says nothing. A name
/// like `strings_for_german.arb` has no such ending and fits any locale.
bool _endsWithAnotherLocale(String name, String locale) {
  final parts = name.substring(0, name.length - 4).split('_');
  var shaped = false;
  for (var from = 0; from < parts.length; from++) {
    final ending = parts.sublist(from);
    if (_normalise(ending.join('_')) == locale) return false;
    if (from == 0 && ending.first.length != 2) continue;
    shaped = shaped || _isLocale(ending);
  }
  return shaped;
}

/// A line for each message of [messages] whose `@key` entry in [entries]
/// declares a placeholder the message does not use:
/// `en/greeting: "@greeting" declares {nmae}, which the message does not
/// use`.
///
/// Only a `"placeholders"` object is read. An argument the message uses
/// and `@key` does not declare is no line: a declaration may be partial.
List<String> _unusedPlaceholders(
  Map<String, Object?> entries,
  String locale,
  Map<String, Object?> messages,
) {
  final lines = <String>[];
  messages.forEach((key, message) {
    final about = entries['@$key'];
    if (about is! Map<String, Object?> || message is! String) return;
    final declared = about['placeholders'];
    if (declared is! Map<String, Object?>) return;
    final used = Pattern.parse(message).arguments;
    final left = [
      for (final name in declared.keys)
        if (!used.contains(name)) name,
    ]..sort();
    if (left.isEmpty) return;
    lines.add(
      '$locale/$key: "@$key" declares {${left.join(', ')}}, which the '
      'message does not use',
    );
  });
  return lines;
}

bool _isJson(String path) => path.toLowerCase().endsWith('.json');

bool _isArb(String path) => path.toLowerCase().endsWith('.arb');

/// The JSON object in [file], or null with a line in [problems].
Map<String, Object?>? _decode(File file, String name, List<String> problems) {
  final Object? decoded;
  try {
    decoded = jsonDecode(file.readAsStringSync());
  } on FormatException catch (error) {
    problems.add('$name: not JSON (${error.message})');
    return null;
  } on FileSystemException catch (error) {
    problems.add('$name: cannot be read (${error.message})');
    return null;
  }
  if (decoded is! Map<String, Object?>) {
    problems.add('$name: not a JSON object');
    return null;
  }
  return decoded;
}

/// The locale, the messages and all entries of an `.arb` [file], or null
/// with a line in [problems] when it is not a JSON object or no locale can
/// be read from it. The messages are empty when one of them is in
/// [problems]. `written` is the `@@locale` as the file has it, or null
/// when the locale is from the name.
///
/// An entry whose name starts with `@` describes the file (`@@locale`) or
/// a message (`@greeting`) and is left out. Every other entry is a message
/// and has to be text: an `.arb` file has no groups.
({
  String locale,
  String? written,
  Map<String, Object?> messages,
  Map<String, Object?> entries,
})?
_readArb(File file, String name, List<String> problems) {
  final decoded = _decode(file, name, problems);
  if (decoded == null) return null;
  final stem = name.substring(0, name.length - 4);
  final named = decoded['@@locale'];
  final String? written;
  if (named is String && named.trim().isNotEmpty) {
    written = named.trim();
  } else if (named != null) {
    problems.add('$name: "@@locale" is not a locale');
    return null;
  } else {
    written = null;
  }
  final locale = _normalise(written ?? stem.substring(stem.indexOf('_') + 1));
  if (locale.isEmpty) {
    problems.add('$name: no locale in the name and no "@@locale"');
    return null;
  }
  final messages = <String, Object?>{};
  final before = problems.length;
  decoded.forEach((key, value) {
    if (key.startsWith('@')) return;
    if (value is! String) {
      problems.add('$name: "$key" is not text');
      return;
    }
    messages[key] = value;
    try {
      Pattern.parse(value);
    } on FormatException catch (error) {
      problems.add('$name: $key: ${error.message}');
    }
  });
  if (problems.length > before) {
    return (
      locale: locale,
      written: written,
      messages: const {},
      entries: decoded,
    );
  }
  if (messages.isEmpty) problems.add('$name: no message');
  return (
    locale: locale,
    written: written,
    messages: messages,
    entries: decoded,
  );
}

/// The messages of [file], or null with a line in [problems] for everything
/// in it the app could not start with.
Map<String, Object?>? _read(File file, String name, List<String> problems) {
  final decoded = _decode(file, name, problems);
  if (decoded == null) return null;
  final before = problems.length;
  final count = _walk(decoded, '', name, problems, <String>{});
  if (problems.length > before) return null;
  if (count == 0) {
    problems.add('$name: no message');
    return null;
  }
  return decoded;
}

/// Looks at every message of [tree] the way the constructor of [Localizer]
/// does and returns how many there are. [seen] has the keys so far: a key
/// that a name with a dot and a group both lead to is a problem.
int _walk(
  Map<String, Object?> tree,
  String prefix,
  String name,
  List<String> problems,
  Set<String> seen,
) {
  var count = 0;
  tree.forEach((part, value) {
    final key = '$prefix$part';
    if (value is String) {
      count++;
      if (!seen.add(key)) {
        problems.add(
          '$name: $key: Twice: a name with a dot and a group lead to the '
          'same key',
        );
      }
      try {
        Pattern.parse(value);
      } on FormatException catch (error) {
        problems.add('$name: $key: ${error.message}');
      }
    } else if (value is Map<String, Object?>) {
      count += _walk(value, '$key.', name, problems, seen);
    } else {
      problems.add('$name: "$key" is neither text nor a group of messages');
    }
  });
  return count;
}

/// A locale as [Localizer] writes it: `de_AT` is `de-at`.
String _normalise(String locale) =>
    locale.trim().replaceAll('_', '-').toLowerCase();
