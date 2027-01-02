// Uses dart:io, so it runs on the VM and not compiled to JavaScript.
@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../bin/check.dart';

/// The command's own check over `.arb` files: a placeholder that `@key`
/// declares and the message of `key` does not use.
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

  void write(String name, Map<String, Object?> content) {
    File('${directory.path}/$name').writeAsStringSync(jsonEncode(content));
  }

  int run([List<String> options = const []]) =>
      runCheck([...options, directory.path], out: out, err: err);

  List<String> lines(StringBuffer sink) =>
      const LineSplitter().convert(sink.toString());

  Map<String, Object?> declares(List<String> names) => {
    'description': 'On the start page',
    'placeholders': {
      for (final name in names) name: {'type': 'String'},
    },
  };

  const items =
      '{count, plural, =0{No items} =1{One item} other{{count} items}}';

  test('a declared placeholder the message does not use is a finding', () {
    write('app_en.arb', {
      'greeting': 'Hello {name}!',
      '@greeting': declares(['nmae']),
    });
    expect(run(), 1);
    expect(lines(out), [
      '1 finding in en',
      'en/greeting: "@greeting" declares {nmae}, which the message does '
          'not use',
    ]);
    expect(err.toString(), isEmpty);
  });

  test('several of one message are one line, in alphabetical order', () {
    write('app_en.arb', {
      'greeting': 'Hello {name}!',
      '@greeting': declares(['title', 'name', 'first']),
    });
    expect(run(), 1);
    expect(lines(out), [
      '1 finding in en',
      'en/greeting: "@greeting" declares {first, title}, which the message '
          'does not use',
    ]);
  });

  test('nothing found when the message uses all that is declared', () {
    write('app_en.arb', {
      'greeting': 'Hello {name}!',
      '@greeting': declares(['name']),
      'items': items,
      '@items': declares(['count']),
      'inbox':
          '{gender, select, female{She has {count} mails} '
          'other{They have {count} mails}}',
      '@inbox': declares(['gender', 'count']),
    });
    expect(run(), 0);
    expect(lines(out), ['Nothing found in en']);
  });

  test('an argument that is not declared is no finding', () {
    write('app_en.arb', {
      'greeting': 'Hello {title} {name}!',
      '@greeting': declares(['name']),
      'bye': 'Bye {name}!',
      '@bye': {'description': 'No placeholders at all'},
      'hi': 'Hi {name}!',
    });
    expect(run(), 0);
  });

  test('"placeholders" that is not an object, and a "@key" that is text, '
      'are not read', () {
    write('app_en.arb', {
      'greeting': 'Hello {name}!',
      '@greeting': {'placeholders': 'name'},
      'bye': 'Bye!',
      '@bye': 'Said at the door',
      'hi': 'Hi!',
      '@hi': {'placeholders': <String, Object?>{}},
    });
    expect(run(), 0);
  });

  test('a "@key" without its message is not looked at', () {
    write('app_en.arb', {
      'greeting': 'Hello {name}!',
      '@welcome': declares(['name', 'title']),
    });
    expect(run(), 0);
  });

  test('the findings of check() come first, then these by locale; the '
      'first line counts both', () {
    // The file of en is read after the one of de.
    write('a_strings.arb', {
      '@@locale': 'en',
      'greeting': 'Hello {name}!',
      '@greeting': declares(['name', 'title']),
      'items': items,
    });
    write('app_de.arb', {
      'greeting': 'Hallo {nmae}!',
      'items': '{count, plural, =1{Ein Artikel} other{{count} Artikel}}',
      '@items': declares(['count', 'anzahl']),
    });
    expect(run(), 1);
    expect(lines(out), [
      '3 findings in de, en',
      'de/greeting: Arguments {nmae} differ from {name} in en',
      'de/items: "@items" declares {anzahl}, which the message does not use',
      'en/greeting: "@greeting" declares {title}, which the message does '
          'not use',
    ]);
  });

  group('--without and --only', () {
    setUp(() {
      write('app_en.arb', {
        'greeting': 'Hello {name}!',
        '@greeting': declares(['title']),
        'bye': 'Bye!',
      });
      write('app_de.arb', {'greeting': 'Hallo {name}!'});
    });

    test('asked with the others by default', () {
      expect(run(), 1);
      expect(lines(out), [
        '2 findings in de, en',
        'de/bye: No message, shown in en',
        'en/greeting: "@greeting" declares {title}, which the message does '
            'not use',
      ]);
    });

    test('--without=placeholders leaves it out', () {
      expect(run(['--without=placeholders']), 1);
      expect(lines(out), [
        '1 finding in de, en',
        'de/bye: No message, shown in en',
      ]);
      out.clear();
      expect(run(['--without=missingKey,$placeholdersCheck']), 0);
      expect(lines(out), ['Nothing found in de, en']);
    });

    test('--only asks it when it is named', () {
      expect(run(['--only=placeholders']), 1);
      expect(lines(out), [
        '1 finding in de, en',
        'en/greeting: "@greeting" declares {title}, which the message does '
            'not use',
      ]);
      out.clear();
      expect(run(['--only=missingKey']), 1);
      expect(lines(out), [
        '1 finding in de, en',
        'de/bye: No message, shown in en',
      ]);
      out.clear();
      expect(run(['--only', 'missingKey,placeholders']), 1);
      expect(lines(out), hasLength(3));
    });

    test('named in both, it is left out', () {
      expect(run(['--only=placeholders', '--without=placeholders']), 0);
      expect(lines(out), ['Nothing found in de, en']);
    });
  });

  test('a directory of .json files takes the name and has nothing to ask', () {
    write('en.json', {
      'greeting': 'Hello {name}!',
      '@greeting': 'An ordinary key here',
    });
    expect(run(['--only=placeholders']), 0);
    expect(lines(out), ['Nothing found in en']);
    expect(err.toString(), isEmpty);
  });

  test('a file that is not checked has no such line', () {
    write('app_en.arb', {
      'greeting': 'Hello {name',
      'bye': 'Bye {name}!',
      '@bye': declares(['title']),
    });
    expect(run(), 2);
    expect(out.toString(), isEmpty);
    expect(lines(err), hasLength(2));
  });

  test('--help names the check', () {
    expect(checkUsage, contains('emptyMessage, placeholders, '));
    expect(checkUsage, contains('does not use'));
  });

  test('the README and the CHANGELOG have the line the command prints', () {
    const line =
        'en/greeting: "@greeting" declares {nmae}, which the message does '
        'not use';
    final readme = File('README.md').readAsStringSync();
    expect(readme, contains(line));
    expect(readme, contains('`--without=placeholders`'));
    expect(readme, isNot(contains('is not compared with the message')));
    expect(readme, isNot(contains('not the placeholders under `@key`')));
    expect(File('CHANGELOG.md').readAsStringSync(), contains(line));
  });
}
