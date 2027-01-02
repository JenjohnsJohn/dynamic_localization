// Uses dart:io, so it runs on the VM and not compiled to JavaScript.
@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:dynamic_localization/dynamic_localization.dart';
import 'package:test/test.dart';

import '../bin/check.dart';
import 'shipped_checks_test.dart' show shipped;

void main() {
  late Directory directory;
  late StringBuffer out;
  late StringBuffer err;

  setUp(() {
    directory = Directory.systemTemp.createTempSync('dynamic_localization_');
    out = StringBuffer();
    err = StringBuffer();
  });

  tearDown(() => directory.deleteSync(recursive: true));

  void write(String name, Object? content) {
    File(
      '${directory.path}/$name',
    ).writeAsStringSync(content is String ? content : jsonEncode(content));
  }

  int run([List<String> options = const []]) =>
      runCheck([...options, directory.path], out: out, err: err);

  List<String> lines(StringBuffer sink) =>
      const LineSplitter().convert(sink.toString());

  group('files that fit together', () {
    setUp(() {
      write('en.json', {
        'greeting': 'Hello {name}!',
        'cart': {'checkout': 'Check out'},
      });
      write('de.json', {
        'greeting': 'Hallo {name}!',
        'cart': {'checkout': 'Zur Kasse'},
      });
    });

    test('exit code 0 and one line that names the locales', () {
      expect(run(), 0);
      expect(lines(out), ['Nothing found in de, en']);
      expect(err.toString(), isEmpty);
    });

    test('a file that is not .json and a folder are not read', () {
      write('notes.txt', 'not JSON');
      write('de.json.bak', '{');
      Directory('${directory.path}/old').createSync();
      File('${directory.path}/old/fr.json').writeAsStringSync('{');
      expect(run(), 0);
      expect(lines(out), ['Nothing found in de, en']);
    });

    test('the name of a file is its locale, however it is written', () {
      write('de_AT.JSON', {'greeting': 'Servus {name}!'});
      expect(run(), 0);
      expect(lines(out), ['Nothing found in de, de-at, en']);
    });

    test('a path with a slash at its end is the same directory', () {
      expect(runCheck(['${directory.path}/'], out: out, err: err), 0);
      expect(lines(out), ['Nothing found in de, en']);
    });
  });

  group('files with slips', () {
    setUp(() => shipped.forEach((locale, tree) => write('$locale.json', tree)));

    test('exit code 1 and the report of check(), line for line', () {
      final report = Localizer(locale: 'en', messages: shipped).check();
      expect(report.findings, isNotEmpty);
      expect(run(), 1);
      expect(out.toString(), '$report\n');
      expect(
        lines(out).first,
        '${report.findings.length} findings in '
        'de, en, pl',
      );
      expect(lines(out), contains('de/cart.pay: Not a key of en'));
      expect(err.toString(), isEmpty);
    });

    test('--without leaves checks out, with = or as the next argument', () {
      final report = Localizer(
        locale: 'en',
        messages: shipped,
      ).check(without: {Check.missingKey, Check.extraKey});
      expect(run(['--without=missingKey,extraKey']), 1);
      expect(out.toString(), '$report\n');
      out.clear();
      expect(run(['--without', 'missingKey, extraKey']), 1);
      expect(out.toString(), '$report\n');
      out.clear();
      expect(run(['--without=missingKey', '--without=extraKey']), 1);
      expect(out.toString(), '$report\n');
    });

    test('a comma too many in a list of checks is no check', () {
      expect(run(['--only=extraKey,', '--without=,']), 1);
      expect(lines(out), hasLength(2));
      expect(err.toString(), isEmpty);
    });

    test('--only asks the checks it names', () {
      expect(run(['--only=extraKey']), 1);
      expect(lines(out), [
        '1 finding in de, en, pl',
        'de/cart.pay: Not a key of en',
      ]);
    });

    test('a check named by --only and --without is left out', () {
      expect(run(['--only=extraKey,missingKey', '--without=extraKey']), 1);
      expect(
        out.toString(),
        '${Localizer(locale: 'en', messages: shipped).check(only: {Check.missingKey})}\n',
      );
    });

    test('every check left out finds nothing: exit code 0', () {
      expect(
        run(['--without=${Check.values.map((c) => c.name).join(',')}']),
        0,
      );
      expect(lines(out), ['Nothing found in de, en, pl']);
    });

    test('--fallback names another reference', () {
      final report = Localizer(
        locale: 'de',
        fallbackLocale: 'de',
        messages: shipped,
      ).check();
      expect(run(['--fallback=de']), 1);
      expect(out.toString(), '$report\n');
      expect(lines(out), contains('en/cart.pay: No message, shown in de'));
    });

    test('--fallback is read like a locale: DE is de', () {
      expect(run(['--fallback', 'DE']), 1);
      expect(lines(out), contains('en/cart.pay: No message, shown in de'));
    });

    test('options may follow the directory', () {
      expect(
        runCheck([directory.path, '--only=extraKey'], out: out, err: err),
        1,
      );
      expect(lines(out), hasLength(2));
    });
  });

  group('not checked, exit code 2', () {
    setUp(() => write('en.json', {'greeting': 'Hello {name}!'}));

    test('a message that does not parse, with its file and key', () {
      write('de.json', {
        'greeting': 'Hallo {name!',
        'cart': {'items': '{count, plural, one{# Teil}}'},
        'fine': 'Gut',
      });
      expect(run(), 2);
      expect(lines(err), [
        'Not checked:',
        'de.json: greeting: "{" is not closed',
        'de.json: cart.items: "plural" needs an "other" case',
      ]);
      expect(out.toString(), isEmpty);
    });

    test('every file with such a message is listed, not only the first', () {
      write('de.json', {'a': '{'});
      write('fr.json', {'b': "'{"});
      write('en.json', {'a': 'A', 'b': 'B', 'c': '}'});
      expect(run(), 2);
      expect(lines(err), [
        'Not checked:',
        'de.json: a: "{" is not closed',
        'en.json: c: Unexpected "}"',
        'fr.json: b: Quote is not closed',
      ]);
    });

    test('what the command lists is what the constructor throws for', () {
      const tree = {
        'cart': {'items': '{count, plural, one{# Teil}}'},
      };
      write('de.json', tree);
      expect(run(), 2);
      expect(
        () => Localizer(locale: 'en', messages: {'de': tree}),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            'de/cart.items: "plural" needs an "other" case',
          ),
        ),
      );
      expect(
        lines(err).last,
        'de.json: cart.items: "plural" needs an '
        '"other" case',
      );
    });

    test('a value that is neither text nor a group', () {
      write('de.json', {
        'greeting': 'Hallo {name}!',
        'count': 3,
        'cart': {
          'tags': ['a'],
          'none': null,
        },
      });
      expect(run(), 2);
      expect(lines(err), [
        'Not checked:',
        'de.json: "count" is neither text nor a group of messages',
        'de.json: "cart.tags" is neither text nor a group of messages',
        'de.json: "cart.none" is neither text nor a group of messages',
      ]);
    });

    test(
      'a file whose only value is no text is not also without a message',
      () {
        write('de.json', {'count': 3});
        expect(run(), 2);
        expect(lines(err), [
          'Not checked:',
          'de.json: "count" is neither text nor a group of messages',
        ]);
      },
    );

    test('a file that is not JSON', () {
      write('de.json', '{"greeting": "Hallo {name}!",}');
      expect(run(), 2);
      expect(lines(err), hasLength(2));
      expect(lines(err).last, startsWith('de.json: not JSON ('));
    });

    test('an empty file is not JSON', () {
      write('de.json', '');
      expect(run(), 2);
      expect(lines(err).last, startsWith('de.json: not JSON ('));
    });

    test('a file that is JSON and not an object', () {
      write('de.json', ['Hallo']);
      write('fr.json', '"Bonjour"');
      expect(run(), 2);
      expect(lines(err), [
        'Not checked:',
        'de.json: not a JSON object',
        'fr.json: not a JSON object',
      ]);
    });

    test('a file without a message, also one with empty groups alone', () {
      write('de.json', <String, Object?>{});
      write('fr.json', {'cart': <String, Object?>{}});
      expect(run(), 2);
      expect(lines(err), [
        'Not checked:',
        'de.json: no message',
        'fr.json: no message',
      ]);
    });

    test('without it, check() would not have looked at the locale', () {
      final report = Localizer(
        locale: 'en',
        messages: {
          'en': {'greeting': 'Hello {name}!'},
          'de': <String, Object?>{},
        },
      ).check();
      expect(report.locales, ['en']);
      expect(report.isClean, isTrue);
    });

    test('no file for the fallback locale', () {
      write('de.json', {'greeting': 'Hallo {name}!'});
      expect(run(['--fallback=fr']), 2);
      expect(lines(err), [
        'Not checked:',
        'No fr.json in ${directory.path}: the fallback locale has no file. '
            'Pass --fallback=<locale> when it is another one.',
      ]);
    });

    test('two files for one locale', () {
      write('de-AT.json', {'greeting': 'Servus {name}!'});
      write('de_at.json', {'greeting': 'Servus {name}!'});
      expect(run(), 2);
      expect(lines(err), [
        'Not checked:',
        'de-AT.json and de_at.json are both the locale de-at',
      ]);
    });

    test('a directory without a .json or .arb file', () {
      File('${directory.path}/en.json').deleteSync();
      write('en.yaml', 'greeting: Hello {name}!');
      expect(run(), 2);
      expect(lines(err), ['No .json or .arb file in ${directory.path}']);
    });

    test('a directory that is not there, and a file given as one', () {
      final gone = '${directory.path}/gone';
      expect(runCheck([gone], out: out, err: err), 2);
      expect(lines(err), ['No directory $gone']);
      err.clear();
      final file = '${directory.path}/en.json';
      expect(runCheck([file], out: out, err: err), 2);
      expect(lines(err), ['No directory $file']);
      expect(out.toString(), isEmpty);
    });
  });

  group('options that are not understood, exit code 2', () {
    setUp(() => write('en.json', {'greeting': 'Hello {name}!'}));

    void refused(List<String> arguments, List<String> said) {
      expect(runCheck(arguments, out: out, err: err), 2);
      expect(lines(err), [...said, '--help prints the options.']);
      expect(out.toString(), isEmpty);
    }

    test('no directory', () => refused([], ['No directory given']));

    test('two directories', () {
      refused(['a', 'b'], ['One directory at a time: a, b']);
    });

    test('an unknown option', () {
      refused(['--strict', directory.path], ['Unknown option "--strict"']);
    });

    test('an unknown check, with the names there are', () {
      refused(
        ['--without=missingKeys', directory.path],
        [
          'Unknown check "missingKeys" (missingKey, extraKey, '
              'differingArguments, missingPluralCase, unreachablePluralCase, '
              'unknownSelectCase, emptyMessage, placeholders, fileNames)',
        ],
      );
    });

    test('an option without its value', () {
      refused(['--fallback=', directory.path], ['"--fallback" needs a value']);
      err.clear();
      refused([directory.path, '--only'], ['"--only" needs a value']);
      err.clear();
      refused(
        ['--fallback', '--only=extraKey', directory.path],
        ['"--fallback" needs a value'],
      );
    });

    test('every mistake is said, not only the first', () {
      refused(
        ['--strict', '--only=nothing'],
        [
          'Unknown option "--strict"',
          'Unknown check "nothing" (missingKey, extraKey, '
              'differingArguments, missingPluralCase, unreachablePluralCase, '
              'unknownSelectCase, emptyMessage, placeholders, fileNames)',
          'No directory given',
        ],
      );
    });
  });

  group('--help', () {
    test('prints the usage and ends with 0, whatever else is given', () {
      expect(runCheck(['--strict', '-h'], out: out, err: err), 0);
      expect(out.toString(), '$checkUsage\n');
      expect(err.toString(), isEmpty);
      out.clear();
      expect(runCheck(['--help'], out: out, err: err), 0);
      expect(out.toString(), '$checkUsage\n');
    });

    test('names every check and every option', () {
      for (final check in Check.values) {
        expect(checkUsage, contains(check.name));
      }
      for (final option in ['--fallback', '--without', '--only', '--help']) {
        expect(checkUsage, contains(option));
      }
    });
  });

  group('bin/check.dart', () {
    ProcessResult dart(List<String> arguments) => Process.runSync(
      Platform.resolvedExecutable,
      ['run', 'bin/check.dart', ...arguments],
    );

    test('the exit code and the two streams of a run with findings', () {
      shipped.forEach((locale, tree) => write('$locale.json', tree));
      final result = dart(['--only=extraKey', directory.path]);
      expect(result.exitCode, 1);
      expect(const LineSplitter().convert(result.stdout as String), [
        '1 finding in de, en, pl',
        'de/cart.pay: Not a key of en',
      ]);
      expect(result.stderr, isEmpty);
    });

    test('a run that could not check writes to stderr alone', () {
      final result = dart(['${directory.path}/gone']);
      expect(result.exitCode, 2);
      expect(result.stdout, isEmpty);
      expect(result.stderr as String, contains('No directory '));
    });
  });
}
