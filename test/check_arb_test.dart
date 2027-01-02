// Uses dart:io, so it runs on the VM and not compiled to JavaScript.
@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:dynamic_localization/src/pattern.dart';
import 'package:test/test.dart';

import '../bin/check.dart';

/// The command over `.arb` files, the files a Flutter app ships.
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

  const english = {
    '@@locale': 'en',
    '@@last_modified': '2026-12-30T10:00:00Z',
    'greeting': 'Hello {name}!',
    '@greeting': {
      'description': 'On the start page',
      'placeholders': {
        'name': {'type': 'String'},
      },
    },
    'items': '{count, plural, =0{No items} =1{One item} other{{count} items}}',
    'dont': "Don't stop",
  };

  const german = {
    'greeting': 'Hallo {name}!',
    'items':
        '{count, plural, =0{Nichts} =1{Ein Artikel} other{{count} Artikel}}',
    'dont': 'Nicht anhalten',
  };

  group('.arb files that fit together', () {
    setUp(() {
      write('app_en.arb', english);
      write('app_de.arb', german);
    });

    test('exit code 0; the "@" entries are not messages', () {
      expect(run(), 0);
      expect(lines(out), ['Nothing found in de, en']);
      expect(err.toString(), isEmpty);
    });

    test('the locale is the name after the first underscore', () {
      write('app_de_AT.arb', {'greeting': 'Servus {name}!'});
      expect(run(), 0);
      expect(lines(out), ['Nothing found in de, de-at, en']);
    });

    test('a name without an underscore is the locale', () {
      write('pl.ARB', {'greeting': 'Cześć {name}!'});
      expect(run(['--without=missingKey']), 0);
      expect(lines(out), ['Nothing found in de, en, pl']);
    });

    test('"@@locale" comes before the name', () {
      File('${directory.path}/app_de.arb').deleteSync();
      write('strings_for_german.arb', {'@@locale': 'de_AT', ...german});
      expect(run(), 0);
      expect(lines(out), ['Nothing found in de-at, en']);
    });

    test('--fallback names another locale', () {
      expect(run(['--fallback=de']), 0);
      expect(lines(out), ['Nothing found in de, en']);
    });

    test('a .json file next to them is read with them', () {
      write('fr.json', {
        'greeting': 'Bonjour {name} !',
        'items': '{count, plural, one{# article} other{# articles}}',
        'dont': "N''arrêtez pas",
      });
      expect(run(), 0);
      expect(lines(out), ['Nothing found in de, en, fr']);
    });
  });

  group('.arb files with slips', () {
    setUp(() => write('app_en.arb', english));

    test('exit code 1 and a line for each finding', () {
      write('app_de.arb', {
        '@@locale': 'de',
        'greeting': 'Hallo {nmae}!',
        'items': german['items'],
        'old': 'Alt',
        '@old': {'description': 'No longer used'},
      });
      expect(run(), 1);
      expect(lines(out), [
        '3 findings in de, en',
        'de/dont: No message, shown in en',
        'de/old: Not a key of en',
        'de/greeting: Arguments {nmae} differ from {name} in en',
      ]);
      expect(err.toString(), isEmpty);
    });

    test('a description alone is not a message: the key is missing', () {
      write('app_de.arb', {
        'greeting': 'Hallo {name}!',
        'items': german['items'],
        '@dont': {'description': 'Not translated yet'},
      });
      expect(run(), 1);
      expect(lines(out), [
        '1 finding in de, en',
        'de/dont: No message, shown in en',
      ]);
    });
  });

  group('.arb files that are not checked', () {
    setUp(() => write('app_en.arb', english));

    void notChecked(List<String> reasons) {
      expect(run(), 2);
      expect(out.toString(), isEmpty);
      expect(lines(err), ['Not checked:', ...reasons]);
    }

    test(
      'an entry that is not text, and every message that does not parse',
      () {
        write('app_de.arb', {
          'greeting': 'Hallo {name',
          'cart': {'checkout': 'Zur Kasse'},
          'items': '{count, plural, one{# Artikel}}',
          'count': 3,
        });
        notChecked([
          'app_de.arb: greeting: ${_reason('Hallo {name')}',
          'app_de.arb: "cart" is not text',
          'app_de.arb: items: ${_reason('{count, plural, one{# Artikel}}')}',
          'app_de.arb: "count" is not text',
        ]);
      },
    );

    test('a "@@locale" that is not text, or is empty', () {
      write('app_de.arb', {'@@locale': 7, ...german});
      write('app_fr.arb', {'@@locale': ' ', 'greeting': 'Bonjour {name} !'});
      notChecked([
        'app_de.arb: "@@locale" is not a locale',
        'app_fr.arb: "@@locale" is not a locale',
      ]);
    });

    test('a name that ends in its underscore has no locale', () {
      write('app_.arb', german);
      notChecked(['app_.arb: no locale in the name and no "@@locale"']);
    });

    test('a file with "@" entries alone has no message', () {
      write('app_de.arb', {
        '@@locale': 'de',
        '@greeting': {'description': 'On the start page'},
      });
      notChecked(['app_de.arb: no message']);
    });

    test('a file that is not JSON, and one that is a list', () {
      write('app_de.arb', '{"greeting": ');
      write('app_fr.arb', '[]');
      expect(run(), 2);
      expect(lines(err), [
        'Not checked:',
        startsWith('app_de.arb: not JSON ('),
        'app_fr.arb: not a JSON object',
      ]);
    });

    test('two files for one locale, whatever their endings', () {
      write('app_de.arb', german);
      write('de.json', german);
      write('other.arb', {'@@locale': 'EN', 'greeting': 'Hi {name}!'});
      notChecked([
        'app_de.arb and de.json are both the locale de',
        'app_en.arb and other.arb are both the locale en',
      ]);
    });

    test('no file for the fallback locale: the line does not guess a name', () {
      expect(run(['--fallback=de']), 2);
      expect(lines(err), [
        'Not checked:',
        'No file for the locale de in ${directory.path}: the fallback locale '
            'has no file. Pass --fallback=<locale> when it is another one.',
      ]);
    });
  });

  test('--help says how the locale of an .arb file is found', () {
    expect(checkUsage, contains('.arb'));
    expect(checkUsage, contains('@@locale'));
  });

  test('the README says what this file holds', () {
    final readme = File('README.md').readAsStringSync();
    expect(readme, contains('#### `.arb` files\n'));
    expect(readme, contains('`app_de_AT.arb` is `de-at`'));
    expect(readme, contains('`app_de.arb: "cart" is not text`'));
    expect(readme, contains('`app_de.arb: "@@locale" is not a locale`'));
    expect(
      readme,
      contains('(`app_de.arb and de.json are both the locale de`)'),
    );
    expect(readme, isNot(contains('does not read `.arb`')));
  });
}

/// What the parser says about [message], which is what the command prints.
String _reason(String message) {
  try {
    Pattern.parse(message);
  } on FormatException catch (error) {
    return error.message;
  }
  throw StateError('"$message" parses');
}
