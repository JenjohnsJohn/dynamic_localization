// Uses dart:io, so it runs on the VM and not compiled to JavaScript.
@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../bin/check.dart';

/// The command's second check of `.arb` files: a `"@@locale"` next to a
/// file name that ends with another locale.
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

  /// One file [name] that says it is [locale], checked with that locale
  /// as the fallback, so that nothing else can be found.
  int one(String name, String locale) {
    write(name, {'@@locale': locale, 'greeting': 'Hello {name}!'});
    return run(['--fallback=$locale']);
  }

  String line(String locale, String name, String written) =>
      '$locale: $name has "@@locale": "$written", and its name ends with '
      'another locale';

  test('a name that ends with another locale is a finding', () {
    expect(one('app_de.arb', 'en'), 1);
    expect(lines(out), ['1 finding in en', line('en', 'app_de.arb', 'en')]);
    expect(err.toString(), isEmpty);
  });

  test('the file is checked as its "@@locale"', () {
    write('app_en.arb', {'greeting': 'Hello {name}!', 'bye': 'Bye!'});
    write('app_fr.arb', {'@@locale': 'de', 'greeting': 'Hallo {name}!'});
    expect(run(), 1);
    expect(lines(out), [
      '2 findings in de, en',
      'de/bye: No message, shown in en',
      line('de', 'app_fr.arb', 'de'),
    ]);
  });

  group('the two agree', () {
    const agreeing = {
      'app_en.arb': 'en',
      'app_de_AT.arb': 'de_AT',
      'app_de_at.arb': 'de-AT',
      'app_zh_Hant_TW.arb': 'zh_Hant_TW',
      'app_es_419.arb': 'es_419',
      'my_app_en.arb': 'en',
      'intl_app_pt_BR.arb': 'pt-br',
      'en.arb': 'en',
      'de_AT.arb': 'de_AT',
      'fil.arb': 'fil',
      'APP_EN.ARB': ' en ',
    };
    agreeing.forEach((name, locale) {
      test('$name with "$locale"', () {
        expect(one(name, locale), 0);
        expect(lines(out), hasLength(1));
        expect(lines(out).single, startsWith('Nothing found in '));
      });
    });
  });

  group('a name that ends with no locale fits every "@@locale"', () {
    for (final name in [
      'strings_for_german.arb',
      'app.arb',
      'l10n.arb',
      'messages.arb',
      'app_german.arb',
      'app_v2.arb',
      'app_de_AT_draft.arb',
      'fil.arb',
    ]) {
      test(name, () {
        expect(one(name, 'de_AT'), 0);
        expect(lines(out), ['Nothing found in de-at']);
      });
    }
  });

  group('the two disagree', () {
    const disagreeing = [
      ('app_de.arb', 'de_AT'),
      ('app_de_AT.arb', 'de'),
      ('app_de_AT.arb', 'de_CH'),
      ('app_zh_Hant_TW.arb', 'zh_Hans_CN'),
      ('app_es_419.arb', 'es_ES'),
      ('my_app_de.arb', 'en'),
      ('de.arb', 'en'),
      ('de_AT.arb', 'en'),
      ('app_fil.arb', 'en'),
    ];
    for (final (name, locale) in disagreeing) {
      test('$name with "$locale"', () {
        expect(one(name, locale), 1);
        expect(lines(out), hasLength(2));
        final normalised = locale.replaceAll('_', '-').toLowerCase();
        expect(lines(out).last, line(normalised, name, locale));
      });
    }
  });

  test('the shape decides, not a list of languages (README "Limits")', () {
    expect(one('notes_for.arb', 'en'), 1);
    expect(lines(out).last, line('en', 'notes_for.arb', 'en'));
    out.clear();
    expect(run(['--fallback=en', '--without=fileNames']), 0);
    expect(File('README.md').readAsStringSync(), contains('`notes_for.arb`'));
  });

  test('a file without "@@locale" has no such line', () {
    write('app_de.arb', {'greeting': 'Hallo {name}!'});
    expect(run(['--fallback=de']), 0);
    expect(lines(out), ['Nothing found in de']);
  });

  test('a .json file has no such line', () {
    write('app_de.json', {'@@locale': 'en', 'greeting': 'Hallo {name}!'});
    expect(run(['--fallback=app_de']), 0);
    expect(lines(out), ['Nothing found in app-de']);
  });

  group('with the other findings', () {
    setUp(() {
      write('app_en.arb', {
        '@@locale': 'en',
        'greeting': 'Hello {name}!',
        '@greeting': {
          'placeholders': {'nmae': <String, Object?>{}},
        },
        'bye': 'Bye!',
      });
      write('app_fr.arb', {
        '@@locale': 'de',
        'greeting': 'Hallo {name}!',
        '@greeting': {
          'placeholders': {'title': <String, Object?>{}},
        },
      });
      write('app_pl.arb', {
        '@@locale': 'cs',
        'greeting': 'Ahoj {name}!',
        'bye': 'Ahoj!',
      });
    });

    const missing = 'de/bye: No message, shown in en';
    const unusedDe =
        'de/greeting: "@greeting" declares {title}, which the message does '
        'not use';
    const unusedEn =
        'en/greeting: "@greeting" declares {nmae}, which the message does '
        'not use';

    test('after those of check(), locale by locale, the name first', () {
      expect(run(), 1);
      expect(lines(out), [
        '5 findings in cs, de, en',
        missing,
        line('cs', 'app_pl.arb', 'cs'),
        line('de', 'app_fr.arb', 'de'),
        unusedDe,
        unusedEn,
      ]);
    });

    test('--without=fileNames leaves it out', () {
      expect(run(['--without=fileNames']), 1);
      expect(lines(out), [
        '3 findings in cs, de, en',
        missing,
        unusedDe,
        unusedEn,
      ]);
    });

    test('--only=fileNames asks it alone', () {
      expect(run(['--only=fileNames']), 1);
      expect(lines(out), [
        '2 findings in cs, de, en',
        line('cs', 'app_pl.arb', 'cs'),
        line('de', 'app_fr.arb', 'de'),
      ]);
    });

    test('--only takes it next to other checks', () {
      expect(run(['--only=missingKey,fileNames']), 1);
      expect(lines(out), [
        '3 findings in cs, de, en',
        missing,
        line('cs', 'app_pl.arb', 'cs'),
        line('de', 'app_fr.arb', 'de'),
      ]);
    });

    test('--only=placeholders does not ask it', () {
      expect(run(['--only=placeholders']), 1);
      expect(lines(out), ['2 findings in cs, de, en', unusedDe, unusedEn]);
    });

    test('a check named in --only and --without is left out', () {
      expect(run(['--only=fileNames', '--without=fileNames']), 0);
      expect(lines(out), ['Nothing found in cs, de, en']);
    });
  });

  test('two files of one locale are refused as before', () {
    write('app_en.arb', {'@@locale': 'en', 'greeting': 'Hello {name}!'});
    write('app_de.arb', {'@@locale': 'en', 'greeting': 'Hallo {name}!'});
    expect(run(), 2);
    expect(out.toString(), isEmpty);
    expect(lines(err), [
      'Not checked:',
      'app_de.arb and app_en.arb are both the locale en',
    ]);
  });

  test('--help names the check', () {
    expect(checkUsage, contains('placeholders, fileNames.'));
    expect(checkUsage, contains('ends with another locale'));
    for (final text in const LineSplitter().convert(checkUsage)) {
      if (!text.startsWith('Checks: ')) {
        expect(text.length, lessThanOrEqualTo(72), reason: text);
      }
    }
  });

  test('the README and the CHANGELOG have the line the command prints', () {
    final printed = line('en', 'app_de.arb', 'en');
    final readme = File('README.md').readAsStringSync();
    expect(readme, contains(printed));
    expect(readme, contains('`--without=fileNames`'));
    expect(readme, contains('`--only=fileNames`'));
    final changelog = File('CHANGELOG.md').readAsStringSync();
    expect(changelog, contains(printed));
    expect(changelog, startsWith('## 0.14.0\n'));
  });
}
