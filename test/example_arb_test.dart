// Uses dart:io, so it runs on the VM and not compiled to JavaScript.
@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:dynamic_localization/dynamic_localization.dart';
import 'package:test/test.dart';

import '../bin/check.dart';

/// The `.arb` files in `example/arb`: what the command says about them,
/// that they hold the texts of `example/l10n`, and that CI and the README
/// still point at them. Run from the package root, as `dart test` does.
void main() {
  const folder = 'example/arb';
  const command = 'dart run dynamic_localization:check $folder';

  // The keys of `example/l10n` and what they are called in an `.arb` file,
  // which has no groups.
  const arbKeyOf = {
    'greeting': 'greeting',
    'cart.items': 'cartItems',
    'cart.checkout': 'cartCheckout',
    'queue': 'queue',
  };

  Map<String, Object?> arb(String name) =>
      jsonDecode(File('$folder/$name').readAsStringSync())
          as Map<String, Object?>;

  Map<String, String> messagesOf(String name) => {
    for (final entry in arb(name).entries)
      if (!entry.key.startsWith('@')) entry.key: entry.value! as String,
  };

  // A message file of `example/l10n` with its groups written as dots.
  Map<String, String> flat(Map<String, Object?> tree, [String prefix = '']) => {
    for (final entry in tree.entries)
      if (entry.value is String)
        '$prefix${entry.key}': entry.value! as String
      else
        ...flat(entry.value! as Map<String, Object?>, '$prefix${entry.key}.'),
  };

  Directory copyOfFolder() {
    final copy = Directory.systemTemp.createTempSync('dynamic_localization_');
    addTearDown(() => copy.deleteSync(recursive: true));
    for (final file in Directory(folder).listSync().whereType<File>()) {
      file.copySync('${copy.path}/${file.uri.pathSegments.last}');
    }
    return copy;
  }

  List<String> linesOf(StringBuffer out) =>
      const LineSplitter().convert(out.toString());

  test('the folder has three .arb files and nothing else', () {
    final names = [
      for (final entry in Directory(folder).listSync())
        entry.uri.pathSegments.lastWhere((segment) => segment.isNotEmpty),
    ]..sort();
    expect(names, ['app_de.arb', 'app_de_AT.arb', 'app_en.arb']);
  });

  test('the command finds nothing in them: exit code 0', () {
    final out = StringBuffer();
    final err = StringBuffer();
    expect(runCheck([folder], out: out, err: err), 0);
    expect(out.toString(), 'Nothing found in de, de-at, en\n');
    expect(err.toString(), isEmpty);
  });

  test('two of them say their locale, the third has it in its name', () {
    expect(arb('app_en.arb')['@@locale'], 'en');
    expect(arb('app_de.arb')['@@locale'], 'de');
    expect(arb('app_de_AT.arb').containsKey('@@locale'), isFalse);
  });

  group('the texts are those of example/l10n', () {
    const jsonOf = {
      'app_en.arb': 'en.json',
      'app_de.arb': 'de.json',
      'app_de_AT.arb': 'de-AT.json',
    };
    for (final MapEntry(key: arbName, value: jsonName) in jsonOf.entries) {
      test('$arbName and $jsonName', () {
        final shipped = flat(
          jsonDecode(File('example/l10n/$jsonName').readAsStringSync())
              as Map<String, Object?>,
        );
        expect(messagesOf(arbName), {
          for (final entry in shipped.entries)
            arbKeyOf[entry.key]!: entry.value,
        });
      });
    }
  });

  test('a Localizer built from them writes the texts', () {
    final l10n = Localizer(
      locale: 'de-AT',
      messages: {
        'en': messagesOf('app_en.arb'),
        'de': messagesOf('app_de.arb'),
        'de-AT': messagesOf('app_de_AT.arb'),
      },
    );
    expect(l10n.check().findings, isEmpty);
    expect(l10n.t('greeting', args: {'name': 'Mia'}), 'Servus Mia!');
    expect(l10n.t('cartItems', args: {'count': 3}), '3 Artikel');
    expect(l10n.t('cartCheckout'), 'Zur Kasse');
    expect(l10n.t('queue', args: {'place': 2}), '2. in der Warteschlange');
    l10n.locale = 'en';
    expect(l10n.t('cartItems', args: {'count': 0}), 'Your cart is empty');
    expect(l10n.t('queue', args: {'place': 3}), '3rd in line');
  });

  group('app_en.arb describes its messages', () {
    const placeholdersOf = {
      'greeting': ['name'],
      'cartItems': ['count'],
      'cartCheckout': <String>[],
      'queue': ['place'],
    };

    test('every message has an "@" entry with a description', () {
      final en = arb('app_en.arb');
      for (final key in messagesOf('app_en.arb').keys) {
        final about = en['@$key'];
        expect(about, isA<Map<String, Object?>>(), reason: '@$key');
        expect(
          (about! as Map<String, Object?>)['description'],
          isA<String>(),
          reason: '@$key',
        );
      }
    });

    test('and declares the placeholders the message uses, no others', () {
      final en = arb('app_en.arb');
      expect(messagesOf('app_en.arb').keys, placeholdersOf.keys);
      for (final MapEntry(:key, value: names) in placeholdersOf.entries) {
        final about = en['@$key']! as Map<String, Object?>;
        final declared = about['placeholders'] as Map<String, Object?>?;
        expect(declared?.keys.toList() ?? <String>[], names, reason: '@$key');
      }
    });

    test('the other two files have messages only', () {
      for (final name in ['app_de.arb', 'app_de_AT.arb']) {
        final keys = arb(name).keys.where((key) => key != '@@locale');
        expect(keys.where((key) => key.startsWith('@')), isEmpty, reason: name);
      }
    });
  });

  group('a slip in a copy of the folder is found: exit code 1', () {
    test('an argument renamed in the English message', () {
      final copy = copyOfFolder();
      final en = File('${copy.path}/app_en.arb');
      en.writeAsStringSync(
        en.readAsStringSync().replaceFirst('Hello {name}!', 'Hello {nmae}!'),
      );
      final out = StringBuffer();
      expect(runCheck([copy.path], out: out, err: StringBuffer()), 1);
      final lines = linesOf(out);
      expect(lines.first, '3 findings in de, de-at, en');
      expect(
        lines,
        containsAll([
          'de/greeting: Arguments {name} differ from {nmae} in en',
          'de-at/greeting: Arguments {name} differ from {nmae} in en',
          'en/greeting: "@greeting" declares {name}, which the message '
              'does not use',
        ]),
      );
    });

    test('a message the German file lost', () {
      final copy = copyOfFolder();
      final de = File('${copy.path}/app_de.arb');
      de.writeAsStringSync(
        de.readAsStringSync().replaceFirst(
          '  "cartCheckout": "Zur Kasse",\n',
          '',
        ),
      );
      final out = StringBuffer();
      expect(runCheck([copy.path], out: out, err: StringBuffer()), 1);
      expect(linesOf(out), [
        '2 findings in de, de-at, en',
        'de/cartCheckout: No message, shown in en',
        'de-at/cartCheckout: No message, shown in en',
      ]);
    });

    test('the Austrian file with a "@@locale" of another locale', () {
      final copy = copyOfFolder();
      File('${copy.path}/app_de_AT.arb').writeAsStringSync(
        '{\n  "@@locale": "fr",\n  "greeting": "Servus {name}!"\n}\n',
      );
      final out = StringBuffer();
      expect(runCheck([copy.path], out: out, err: StringBuffer()), 1);
      expect(
        linesOf(out),
        contains(
          'fr: app_de_AT.arb has "@@locale": "fr", and its name ends with '
          'another locale',
        ),
      );
    });
  });

  test('a message that is a group is refused: exit code 2', () {
    final copy = copyOfFolder();
    final de = File('${copy.path}/app_de.arb');
    de.writeAsStringSync(
      de.readAsStringSync().replaceFirst(
        '"cartCheckout": "Zur Kasse"',
        '"cart": {"checkout": "Zur Kasse"}',
      ),
    );
    final err = StringBuffer();
    expect(runCheck([copy.path], out: StringBuffer(), err: err), 2);
    expect(linesOf(err), contains('app_de.arb: "cart" is not text'));
  });

  test('CI runs the command over the folder', () {
    final workflow = File('.github/workflows/ci.yml').readAsStringSync();
    expect(workflow, contains('run: $command\n'));
  });

  test('the README names the folder, its files and the command for it', () {
    final readme = File('README.md').readAsStringSync();
    expect(readme, contains('`$folder`'));
    expect(readme, contains('\n$command\n'));
    for (final name in ['app_en.arb', 'app_de.arb', 'app_de_AT.arb']) {
      expect(readme, contains('`$name`'), reason: name);
    }
    for (final key in arbKeyOf.values) {
      expect(messagesOf('app_en.arb'), contains(key));
    }
    expect(readme, contains('`cart.items`'));
    expect(readme, contains('`cartItems`'));
  });
}
