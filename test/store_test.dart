// Uses dart:io, so it runs on the VM and not compiled to JavaScript.
@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:dynamic_localization/dynamic_localization.dart';
import 'package:test/test.dart';

const shipped = {
  'en': {
    'greeting': 'Hello {name}!',
    'cart': {
      'items': '{count, plural, one{# item} other{# items}}',
      'checkout': 'Check out',
    },
  },
  'de': {
    'greeting': 'Hallo {name}!',
    'cart': {'items': '{count, plural, one{# Artikel} other{# Artikel}}'},
  },
};

Localizer build({
  UpdateStore? store,
  String locale = 'de',
  Map<String, Map<String, Object?>> messages = shipped,
  Map<String, String> versions = const {},
}) => Localizer(
  locale: locale,
  messages: messages,
  versions: versions,
  store: store,
);

/// A store whose methods fail on demand.
class FailingStore implements UpdateStore {
  bool failLoad = false;
  bool failSave = false;
  int saves = 0;
  SavedUpdates saved = const SavedUpdates();

  @override
  SavedUpdates load() {
    if (failLoad) throw StateError('cannot read');
    return saved;
  }

  @override
  void save(SavedUpdates updates) {
    if (failSave) throw StateError('disk full');
    saves++;
    saved = updates;
  }
}

void main() {
  group('SavedUpdates', () {
    test('writes the documented wire format', () {
      const updates = SavedUpdates({
        'de': SavedLocale(
          messages: {'cart.checkout': 'Zur Kasse'},
          version: '7',
        ),
        'fr': SavedLocale(messages: {'greeting': 'Bonjour {name} !'}),
      });
      expect(updates.toJson(), {
        'format': 1,
        'locales': {
          'de': {
            'version': '7',
            'messages': {'cart.checkout': 'Zur Kasse'},
          },
          'fr': {
            'messages': {'greeting': 'Bonjour {name} !'},
          },
        },
      });
    });

    test('comes back unchanged through JSON text', () {
      const updates = SavedUpdates({
        'de': SavedLocale(
          messages: {'cart.checkout': 'Zur Kasse', 'a.b': "l''{x}"},
          version: '2026-12-21',
        ),
        'de-at': SavedLocale(version: '3'),
      });
      final copy = SavedUpdates.fromJson(
        jsonDecode(jsonEncode(updates.toJson())),
      );
      expect(copy.toJson(), updates.toJson());
      expect(copy.locales['de']!.version, '2026-12-21');
      expect(copy.locales['de-at']!.messages, isEmpty);
    });

    test('is empty without messages and versions', () {
      expect(const SavedUpdates().isEmpty, isTrue);
      expect(const SavedUpdates({'de': SavedLocale()}).isEmpty, isTrue);
      expect(
        const SavedUpdates({'de': SavedLocale(version: '7')}).isEmpty,
        isFalse,
      );
      expect(
        const SavedUpdates({
          'de': SavedLocale(messages: {'a': 'b'}),
        }).isEmpty,
        isFalse,
      );
    });

    test('a locale without messages in the JSON has none', () {
      final updates = SavedUpdates.fromJson({
        'format': 1,
        'locales': {
          'de': {'version': '7'},
        },
      });
      expect(updates.locales['de']!.messages, isEmpty);
      expect(updates.locales['de']!.version, '7');
    });

    test('refuses JSON of another shape', () {
      for (final json in <Object?>[
        null,
        'text',
        [1, 2],
        <String, Object?>{},
        {'format': 2, 'locales': <String, Object?>{}},
        {'format': 1},
        {'format': 1, 'locales': <Object?>[]},
        {
          'format': 1,
          'locales': {'de': 'Hallo'},
        },
        {
          'format': 1,
          'locales': {
            'de': {'version': 7},
          },
        },
        {
          'format': 1,
          'locales': {
            'de': {'messages': 'Hallo'},
          },
        },
        {
          'format': 1,
          'locales': {
            'de': {
              'messages': {'count': 3},
            },
          },
        },
        {
          'format': 1,
          'locales': {
            'de': {
              'messages': {
                'cart': {'checkout': 'Zur Kasse'},
              },
            },
          },
        },
      ]) {
        expect(
          () => SavedUpdates.fromJson(json),
          throwsFormatException,
          reason: '$json',
        );
      }
    });

    test('names the format it cannot read', () {
      expect(
        () => SavedUpdates.fromJson({
          'format': 2,
          'locales': <String, Object?>{},
        }),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            'Saved updates have format 2, expected 1',
          ),
        ),
      );
    });
  });

  group('MemoryUpdateStore', () {
    test('is empty until something is saved', () {
      final store = MemoryUpdateStore();
      expect(store.load().isEmpty, isTrue);
      const updates = SavedUpdates({'de': SavedLocale(version: '7')});
      store.save(updates);
      expect(store.load(), same(updates));
    });

    test('starts with what it is given', () {
      final store = MemoryUpdateStore(
        const SavedUpdates({'de': SavedLocale(version: '7')}),
      );
      expect(store.load().locales['de']!.version, '7');
    });
  });

  group('saving', () {
    test('an applied update is saved with its version', () {
      final store = MemoryUpdateStore();
      final report = build(store: store).update('de', {
        'cart': {'checkout': 'Zur Kasse'},
      }, version: '7');
      expect(report.saveError, isNull);
      expect(store.load().toJson(), {
        'format': 1,
        'locales': {
          'de': {
            'version': '7',
            'messages': {'cart.checkout': 'Zur Kasse'},
          },
        },
      });
    });

    test('every save holds all updates so far, the last text per key', () {
      final store = MemoryUpdateStore();
      final l10n = build(store: store);
      l10n.update('de', {'cart.checkout': 'Kasse'}, version: '7');
      l10n.update('de', {'cart.checkout': 'Zur Kasse', 'new': 'Neu'});
      l10n.update('fr', {'greeting': 'Bonjour {name} !'}, version: 'a');
      expect(store.load().toJson()['locales'], {
        'de': {
          'version': '7',
          'messages': {'cart.checkout': 'Zur Kasse', 'new': 'Neu'},
        },
        'fr': {
          'version': 'a',
          'messages': {'greeting': 'Bonjour {name} !'},
        },
      });
    });

    test('a rejected message is not saved, and neither is the version', () {
      final store = MemoryUpdateStore();
      final l10n = build(store: store);
      l10n.update('de', {
        'cart.checkout': 'Zur Kasse',
        'greeting': 'Hallo {name',
      }, version: '8');
      expect(store.load().toJson()['locales'], {
        'de': {
          'messages': {'cart.checkout': 'Zur Kasse'},
        },
      });
    });

    test('an update that changes nothing does not touch the store', () {
      final store = FailingStore();
      final l10n = build(store: store);
      l10n.update('de', {'greeting': 'Hallo {name'}, version: '8');
      l10n.update('de', {'count': 3}, version: '8');
      l10n.update('de', const {});
      l10n.update('de', const {}, version: ' ');
      expect(store.saves, 0);
    });

    test('an update without messages saves its version', () {
      final store = MemoryUpdateStore();
      build(store: store).update('de', const {}, version: '7');
      expect(store.load().toJson()['locales'], {
        'de': {'version': '7', 'messages': <String, String>{}},
      });
    });

    test('a version the app ships with is not saved', () {
      final store = MemoryUpdateStore();
      final l10n = build(store: store, versions: {'en': '41', 'de': '40'});
      l10n.update('de', {'cart.checkout': 'Zur Kasse'});
      expect(store.load().locales.keys, ['de']);
      expect(store.load().locales['de']!.version, isNull);
    });

    test('the saved state is a copy later updates do not change', () {
      final store = MemoryUpdateStore();
      final l10n = build(store: store);
      l10n.update('de', {'cart.checkout': 'Kasse'});
      final first = store.load();
      l10n.update('de', {'cart.checkout': 'Zur Kasse'});
      expect(first.locales['de']!.messages, {'cart.checkout': 'Kasse'});
    });

    test('without a store nothing is saved and nothing is reported', () {
      final l10n = build();
      final report = l10n.update('de', {'cart.checkout': 'Zur Kasse'});
      expect(report.saveError, isNull);
      expect(l10n.restored.locales, isEmpty);
      expect(l10n.restored.error, isNull);
      expect(l10n.restored.hasProblems, isFalse);
    });
  });

  group('a save that fails', () {
    test('leaves the update applied and reports the error', () {
      final store = FailingStore()..failSave = true;
      final l10n = build(store: store);
      final report = l10n.update('de', {
        'cart.checkout': 'Zur Kasse',
      }, version: '7');
      expect(report.applied, ['cart.checkout']);
      expect(report.version, '7');
      expect(report.hasRejections, isFalse);
      expect(report.saveError, isStateError);
      expect(l10n.t('cart.checkout'), 'Zur Kasse');
      expect(l10n.versionOf('de'), '7');
    });

    test('still announces the change', () async {
      final store = FailingStore()..failSave = true;
      final l10n = build(store: store);
      var events = 0;
      final subscription = l10n.changes.listen((_) => events++);
      l10n.update('de', {'cart.checkout': 'Zur Kasse'});
      await Future<void>.delayed(Duration.zero);
      expect(events, 1);
      await subscription.cancel();
      await l10n.dispose();
    });

    test('is made up for by the next save', () {
      final store = FailingStore()..failSave = true;
      final l10n = build(store: store);
      l10n.update('de', {'cart.checkout': 'Zur Kasse'}, version: '7');
      expect(store.saved.isEmpty, isTrue);

      store.failSave = false;
      final report = l10n.update('de', {'new': 'Neu'});
      expect(report.saveError, isNull);
      expect(store.saved.toJson()['locales'], {
        'de': {
          'version': '7',
          'messages': {'cart.checkout': 'Zur Kasse', 'new': 'Neu'},
        },
      });
    });

    test('shows in toString', () {
      final store = FailingStore()..failSave = true;
      expect(
        build(store: store).update('de', const {}, version: '7').toString(),
        'UpdateReport(applied: 0, rejected: {}, version: 7, '
        'saveError: Bad state: disk full)',
      );
    });
  });

  group('restart', () {
    test('saved updates and versions are back', () {
      final store = MemoryUpdateStore();
      build(store: store)
        ..update('de', {'cart.checkout': 'Zur Kasse'}, version: '7')
        ..update('fr', {'greeting': 'Bonjour {name} !'});

      final l10n = build(store: store);
      expect(l10n.t('cart.checkout'), 'Zur Kasse');
      expect(l10n.versionOf('de'), '7');
      expect(l10n.versions, {'de': '7'});
      l10n.locale = 'fr';
      expect(l10n.t('greeting', args: {'name': 'Mia'}), 'Bonjour Mia !');

      expect(l10n.restored.error, isNull);
      expect(l10n.restored.hasProblems, isFalse);
      expect(l10n.restored.locales.keys, unorderedEquals(['de', 'fr']));
      expect(l10n.restored.locales['de']!.applied, ['cart.checkout']);
      expect(l10n.restored.locales['de']!.version, '7');
      expect(l10n.restored.locales['fr']!.version, isNull);
    });

    test('shipped messages that were not updated stay as shipped', () {
      final store = MemoryUpdateStore();
      build(store: store).update('de', {'cart.checkout': 'Zur Kasse'});
      final l10n = build(store: store);
      expect(l10n.t('greeting', args: {'name': 'Mia'}), 'Hallo Mia!');
      expect(l10n.t('cart.items', args: {'count': 2}), '2 Artikel');
    });

    test('a restored update is kept by the next save', () {
      final store = MemoryUpdateStore();
      build(
        store: store,
      ).update('de', {'cart.checkout': 'Zur Kasse'}, version: '7');
      build(store: store).update('de', {'new': 'Neu'});
      final l10n = build(store: store);
      expect(l10n.t('cart.checkout'), 'Zur Kasse');
      expect(l10n.t('new'), 'Neu');
      expect(l10n.versionOf('de'), '7');
    });

    test('a saved version replaces the shipped one', () {
      final store = MemoryUpdateStore(
        const SavedUpdates({'de': SavedLocale(version: '45')}),
      );
      final l10n = build(store: store, versions: {'de': '41', 'en': '41'});
      expect(l10n.versions, {'de': '45', 'en': '41'});
    });

    test('a saved message that no longer parses is skipped and reported', () {
      final store = MemoryUpdateStore(
        const SavedUpdates({
          'de': SavedLocale(
            messages: {'cart.checkout': 'Zur Kasse', 'greeting': 'Hallo {name'},
            version: '7',
          ),
        }),
      );
      final l10n = build(store: store);
      final report = l10n.restored.locales['de']!;
      expect(report.applied, ['cart.checkout']);
      expect(report.rejected.keys, ['greeting']);
      expect(l10n.restored.hasProblems, isTrue);
      expect(l10n.t('cart.checkout'), 'Zur Kasse');
      expect(l10n.t('greeting', args: {'name': 'Mia'}), 'Hallo Mia!');
    });

    test('a skipped message keeps the saved version from coming back', () {
      final store = MemoryUpdateStore(
        const SavedUpdates({
          'de': SavedLocale(
            messages: {'greeting': 'Hallo {name'},
            version: '7',
          ),
        }),
      );
      final l10n = build(store: store, versions: {'de': '5'});
      expect(l10n.restored.locales['de']!.version, isNull);
      expect(l10n.versionOf('de'), '5');
    });

    test('a saved message is checked against the messages shipped now', () {
      final store = MemoryUpdateStore();
      build(store: store).update('de', {
        'greeting': 'Guten Tag {name}!',
        'cart.checkout': 'Zur Kasse',
      }, version: '7');

      // The next release renames the argument.
      final l10n = build(
        store: store,
        messages: {
          'en': {'greeting': 'Hello {firstName}!', 'cart.checkout': 'Pay'},
          'de': {'greeting': 'Hallo {firstName}!'},
        },
      );
      expect(
        l10n.restored.locales['de']!.rejected['greeting'],
        'Arguments {name} differ from {firstName} in en',
      );
      expect(l10n.t('greeting', args: {'firstName': 'Mia'}), 'Hallo Mia!');
      expect(l10n.t('cart.checkout'), 'Zur Kasse');
      expect(l10n.versionOf('de'), isNull);
    });

    test('the saved fallback locale is applied before the others', () {
      // "de" is listed first, but is checked against the saved "en".
      final store = MemoryUpdateStore(
        const SavedUpdates({
          'de': SavedLocale(messages: {'greeting': 'Hallo {vorname}!'}),
          'en': SavedLocale(messages: {'greeting': 'Hello {vorname}!'}),
        }),
      );
      final l10n = build(store: store);
      expect(l10n.restored.hasProblems, isFalse);
      expect(l10n.t('greeting', args: {'vorname': 'Mia'}), 'Hallo Mia!');
    });

    test('saved locales are read as de_AT or DE-at alike', () {
      final store = MemoryUpdateStore(
        const SavedUpdates({
          'de_AT': SavedLocale(
            messages: {'greeting': 'Servus {name}!'},
            version: '3',
          ),
        }),
      );
      final l10n = build(store: store, locale: 'de-AT');
      expect(l10n.t('greeting', args: {'name': 'Mia'}), 'Servus Mia!');
      expect(l10n.versionOf('de-AT'), '3');
      expect(l10n.restored.locales.keys, ['de-at']);
    });

    test('a store that cannot be read is reported and counts as empty', () {
      final store = FailingStore()..failLoad = true;
      final l10n = build(store: store);
      expect(l10n.restored.error, isStateError);
      expect(l10n.restored.locales, isEmpty);
      expect(l10n.restored.hasProblems, isTrue);
      expect(l10n.t('cart.checkout'), 'Check out');

      // Updates are still saved.
      l10n.update('de', {'cart.checkout': 'Zur Kasse'});
      expect(store.saves, 1);
    });

    test('restoring does not write to the store or fire changes', () async {
      final store = FailingStore()
        ..saved = const SavedUpdates({
          'de': SavedLocale(messages: {'cart.checkout': 'Zur Kasse'}),
        });
      final l10n = build(store: store);
      var events = 0;
      final subscription = l10n.changes.listen((_) => events++);
      await Future<void>.delayed(Duration.zero);
      expect(store.saves, 0);
      expect(events, 0);
      await subscription.cancel();
      await l10n.dispose();
    });

    test('the restore report cannot be changed and prints itself', () {
      final store = MemoryUpdateStore(
        const SavedUpdates({'de': SavedLocale(version: '7')}),
      );
      final l10n = build(store: store);
      expect(() => l10n.restored.locales.clear(), throwsUnsupportedError);
      expect(
        l10n.restored.toString(),
        'RestoreReport(locales: {de: UpdateReport(applied: 0, '
        'rejected: {}, version: 7)})',
      );
      final failing = build(store: FailingStore()..failLoad = true);
      expect(
        failing.restored.toString(),
        'RestoreReport(locales: {}, error: Bad state: cannot read)',
      );
    });
  });

  test('the main library does not use dart:io, so it runs on the web', () {
    final sources = [
      File('lib/dynamic_localization.dart'),
      ...Directory('lib/src').listSync().whereType<File>(),
    ];
    expect(sources.length, greaterThan(3));
    for (final source in sources) {
      expect(
        source.readAsStringSync(),
        isNot(contains("'dart:io'")),
        reason: source.path,
      );
    }
  });
}
