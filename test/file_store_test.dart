// Uses dart:io, so it runs on the VM and not compiled to JavaScript.
@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:dynamic_localization/dynamic_localization.dart';
import 'package:dynamic_localization/file_store.dart';
import 'package:test/test.dart';

const shipped = {
  'en': {
    'greeting': 'Hello {name}!',
    'cart': {'checkout': 'Check out'},
  },
  'de': {'greeting': 'Hallo {name}!'},
};

void main() {
  late Directory directory;
  late File file;

  Localizer build() =>
      Localizer(locale: 'de', messages: shipped, store: FileUpdateStore(file));

  setUp(() {
    directory = Directory.systemTemp.createTempSync('dynamic_localization_');
    file = File('${directory.path}/translations.json');
  });

  tearDown(() => directory.deleteSync(recursive: true));

  group('FileUpdateStore', () {
    test('is empty while there is no file', () {
      expect(FileUpdateStore(file).load().isEmpty, isTrue);
      expect(file.existsSync(), isFalse);
    });

    test('reads back what it wrote', () {
      const updates = SavedUpdates({
        'de': SavedLocale(
          messages: {'cart.checkout': 'Zur Kasse', 'greeting': 'Grüß {name}!'},
          version: '7',
        ),
      });
      FileUpdateStore(file).save(updates);
      expect(FileUpdateStore(file).load().toJson(), updates.toJson());
    });

    test('writes the wire format as JSON', () {
      FileUpdateStore(
        file,
      ).save(const SavedUpdates({'de': SavedLocale(version: '7')}));
      expect(jsonDecode(file.readAsStringSync()), {
        'format': 1,
        'locales': {
          'de': {'version': '7', 'messages': <String, Object?>{}},
        },
      });
    });

    test('replaces the file and leaves no temporary file behind', () {
      final store = FileUpdateStore(file);
      store.save(const SavedUpdates({'de': SavedLocale(version: '7')}));
      store.save(const SavedUpdates({'de': SavedLocale(version: '8')}));
      expect(store.load().locales['de']!.version, '8');
      expect(directory.listSync().map((entry) => entry.path), [file.path]);
    });

    test('a temporary file left by a crash is ignored and overwritten', () {
      final store = FileUpdateStore(file);
      store.save(const SavedUpdates({'de': SavedLocale(version: '7')}));
      File('${file.path}.tmp').writeAsStringSync('{"format": 1, "loc');
      expect(store.load().locales['de']!.version, '7');
      store.save(const SavedUpdates({'de': SavedLocale(version: '8')}));
      expect(store.load().locales['de']!.version, '8');
      expect(File('${file.path}.tmp').existsSync(), isFalse);
    });

    test('creates the directory of the file', () {
      final nested = File('${directory.path}/a/b/translations.json');
      FileUpdateStore(
        nested,
      ).save(const SavedUpdates({'de': SavedLocale(version: '7')}));
      expect(FileUpdateStore(nested).load().locales['de']!.version, '7');
    });

    test('a damaged file is a FormatException', () {
      for (final content in [
        '',
        '{"format": 1, "locales": {"de": {"messa',
        '[]',
        '{"format": 99, "locales": {}}',
      ]) {
        file.writeAsStringSync(content);
        expect(
          () => FileUpdateStore(file).load(),
          throwsFormatException,
          reason: content,
        );
      }
    });

    test('a path that cannot be written is a FileSystemException', () {
      // The directory of the file is an existing file.
      final blocker = File('${directory.path}/blocker')..writeAsStringSync('');
      final store = FileUpdateStore(File('${blocker.path}/translations.json'));
      expect(
        () => store.save(const SavedUpdates()),
        throwsA(isA<FileSystemException>()),
      );
    });
  });

  group('Localizer with a file', () {
    test('an update survives a restart', () {
      final first = build();
      expect(first.restored.locales, isEmpty);
      final report = first.update('de', {
        'cart': {'checkout': 'Zur Kasse'},
        'greeting': 'Guten Tag {name}!',
      }, version: '2026-12-21');
      expect(report.saveError, isNull);

      final second = build();
      expect(second.restored.hasProblems, isFalse);
      expect(second.t('cart.checkout'), 'Zur Kasse');
      expect(second.t('greeting', args: {'name': 'Mia'}), 'Guten Tag Mia!');
      expect(second.versions, {'de': '2026-12-21'});

      // And a second restart, after one more update.
      second.update('de', {'cart.checkout': 'Jetzt zur Kasse'}, version: '9');
      final third = build();
      expect(third.t('cart.checkout'), 'Jetzt zur Kasse');
      expect(third.t('greeting', args: {'name': 'Mia'}), 'Guten Tag Mia!');
      expect(third.versionOf('de'), '9');
    });

    test('a damaged file is reported and treated as empty', () {
      build().update('de', {'cart.checkout': 'Zur Kasse'}, version: '7');
      final content = file.readAsStringSync();
      file.writeAsStringSync(content.substring(0, content.length ~/ 2));

      final l10n = build();
      expect(l10n.restored.error, isFormatException);
      expect(l10n.restored.hasProblems, isTrue);
      expect(l10n.restored.locales, isEmpty);
      expect(l10n.t('cart.checkout'), 'Check out');
      expect(l10n.versions, isEmpty);
    });

    test('the next update replaces a damaged file', () {
      file.writeAsStringSync('not json');
      final l10n = build();
      final report = l10n.update('de', {'cart.checkout': 'Zur Kasse'});
      expect(report.saveError, isNull);

      final restarted = build();
      expect(restarted.restored.error, isNull);
      expect(restarted.t('cart.checkout'), 'Zur Kasse');
    });

    test('a file edited by hand has its messages checked one by one', () {
      file.writeAsStringSync(
        jsonEncode({
          'format': 1,
          'locales': {
            'de': {
              'version': '7',
              'messages': {
                'cart.checkout': 'Zur Kasse',
                'greeting': 'Hallo {vorname}!',
              },
            },
          },
        }),
      );
      final l10n = build();
      expect(l10n.restored.error, isNull);
      expect(l10n.restored.locales['de']!.applied, ['cart.checkout']);
      expect(
        l10n.restored.locales['de']!.rejected['greeting'],
        'Arguments {vorname} differ from {name} in en',
      );
      expect(l10n.versionOf('de'), isNull);
    });

    test('a save that fails is reported and the update stays applied', () {
      final blocker = File('${directory.path}/blocker')..writeAsStringSync('');
      final l10n = Localizer(
        locale: 'de',
        messages: shipped,
        store: FileUpdateStore(File('${blocker.path}/translations.json')),
      );
      expect(l10n.restored.error, isNull);
      final report = l10n.update('de', {'cart.checkout': 'Zur Kasse'});
      expect(report.applied, ['cart.checkout']);
      expect(report.saveError, isA<FileSystemException>());
      expect(l10n.t('cart.checkout'), 'Zur Kasse');
    });
  });
}
