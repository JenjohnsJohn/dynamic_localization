import 'dart:convert';

import 'package:dynamic_localization/dynamic_localization.dart';
import 'package:test/test.dart';

const shipped = {
  'en': {'greeting': 'Hello {name}!', 'checkout': 'Check out'},
  'de': {'greeting': 'Hallo {name}!', 'checkout': 'Kasse'},
};

Localizer start(
  UpdateStore store, {
  String? build,
  Map<String, String> versions = const {},
}) => Localizer(
  locale: 'de',
  messages: shipped,
  versions: versions,
  store: store,
  build: build,
);

/// A store that counts its saves.
class CountingStore extends MemoryUpdateStore {
  int saves = 0;

  @override
  void save(SavedUpdates updates) {
    saves++;
    super.save(updates);
  }
}

void main() {
  group('SavedUpdates.build', () {
    test('is written next to the format and read back', () {
      const updates = SavedUpdates({
        'de': SavedLocale(messages: {'checkout': 'Zur Kasse'}, version: '7'),
      }, '412');
      final json = jsonDecode(jsonEncode(updates.toJson()));
      expect(json, {
        'format': 1,
        'build': '412',
        'locales': {
          'de': {
            'version': '7',
            'messages': {'checkout': 'Zur Kasse'},
          },
        },
      });
      final read = SavedUpdates.fromJson(json);
      expect(read.build, '412');
      expect(read.locales['de']!.messages, {'checkout': 'Zur Kasse'});
    });

    test('is left out of the JSON without a build', () {
      expect(const SavedUpdates().toJson().containsKey('build'), isFalse);
      expect(const SavedUpdates().build, isNull);
    });

    test('a file written before there was a build reads as null', () {
      final read = SavedUpdates.fromJson({
        'format': 1,
        'locales': <String, Object?>{},
      });
      expect(read.build, isNull);
    });

    test('a build that is not text is a FormatException', () {
      expect(
        () => SavedUpdates.fromJson({
          'format': 1,
          'build': 412,
          'locales': <String, Object?>{},
        }),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('"build"'),
          ),
        ),
      );
    });
  });

  group('the build is saved', () {
    test('with every update', () {
      final store = MemoryUpdateStore();
      start(store, build: '412').update('de', {'checkout': 'Zur Kasse'});
      expect(store.load().build, '412');
    });

    test('with a revert', () {
      final store = MemoryUpdateStore();
      final l10n = start(store, build: '412')
        ..update('de', {'checkout': 'Zur Kasse', 'greeting': 'Hi {name}!'});
      store.save(const SavedUpdates());
      l10n.revert('de', keys: ['checkout']);
      expect(store.load().build, '412');
      expect(store.load().locales['de']!.messages.keys, ['greeting']);
    });

    test('not at all without a build', () {
      final store = MemoryUpdateStore();
      start(store).update('de', {'checkout': 'Zur Kasse'});
      expect(store.load().build, isNull);
    });
  });

  group('starting with the same build', () {
    test('applies the saved updates and versions', () {
      final store = MemoryUpdateStore();
      start(
        store,
        build: '412',
      ).update('de', {'checkout': 'Zur Kasse'}, version: '8');

      final l10n = start(store, build: '412', versions: {'de': '5'});
      expect(l10n.t('checkout'), 'Zur Kasse');
      expect(l10n.versionOf('de'), '8');
      expect(l10n.restored.locales['de']!.applied, ['checkout']);
      expect(l10n.restored.discarded, isEmpty);
      expect(l10n.restored.discardedBuild, isNull);
    });
  });

  group('starting with another build', () {
    late CountingStore store;

    setUp(() {
      store = CountingStore();
      start(store, build: '412')
        ..update('de', {'checkout': 'Zur Kasse'}, version: '8')
        ..update('en', const {}, version: '3');
      store.saves = 0;
    });

    test('leaves the saved messages out', () {
      final l10n = start(store, build: '413');
      expect(l10n.t('checkout'), 'Kasse');
    });

    test('goes back to the shipped version, or to none', () {
      final l10n = start(store, build: '413', versions: {'de': '6'});
      expect(l10n.versionOf('de'), '6');
      expect(l10n.versionOf('en'), isNull);
      expect(l10n.versions, {'de': '6'});
    });

    test('reports the locales and the build that saved them', () {
      final restored = start(store, build: '413').restored;
      expect(restored.discarded, unorderedEquals(['de', 'en']));
      expect(restored.discardedBuild, '412');
      expect(restored.locales, isEmpty);
      expect(restored.error, isNull);
      expect(restored.hasProblems, isFalse);
      expect(restored.toString(), contains('of build 412'));
    });

    test('does not write the store on start', () {
      start(store, build: '413');
      expect(store.saves, 0);
      expect(store.load().build, '412');
    });

    test('is the same on every start until something is saved', () {
      start(store, build: '413');
      final again = start(store, build: '413');
      expect(again.t('checkout'), 'Kasse');
      expect(again.restored.discarded, hasLength(2));
    });

    test('the next update replaces what was left out', () {
      start(
        store,
        build: '413',
      ).update('de', {'greeting': 'Servus {name}!'}, version: '9');
      final saved = store.load();
      expect(saved.build, '413');
      expect(saved.locales.keys, ['de']);
      expect(saved.locales['de']!.messages, {'greeting': 'Servus {name}!'});
      expect(saved.locales['de']!.version, '9');

      final l10n = start(store, build: '413');
      expect(l10n.t('checkout'), 'Kasse');
      expect(l10n.t('greeting', args: {'name': 'Ada'}), 'Servus Ada!');
      expect(l10n.restored.discarded, isEmpty);
    });

    test('a revert has nothing to take back', () {
      final l10n = start(store, build: '413');
      expect(l10n.revert('de').reverted, isEmpty);
      expect(store.saves, 0);
    });

    test('an older build starts clean as well', () {
      final l10n = start(store, build: '411');
      expect(l10n.t('checkout'), 'Kasse');
      expect(l10n.restored.discardedBuild, '412');
    });

    test('the build is compared as text', () {
      expect(start(store, build: '412 ').restored.discarded, hasLength(2));
      expect(start(store, build: '0412').restored.discarded, hasLength(2));
    });

    test('does not fire changes', () async {
      final l10n = start(store, build: '413');
      var fired = 0;
      l10n.changes.listen((_) => fired++);
      await Future<void>.delayed(Duration.zero);
      expect(fired, 0);
    });
  });

  group('updates saved without a build', () {
    late MemoryUpdateStore store;

    setUp(() {
      store = MemoryUpdateStore();
      start(store).update('de', {'checkout': 'Zur Kasse'}, version: '8');
    });

    test('are left out by an app that gives one', () {
      final l10n = start(store, build: '413');
      expect(l10n.t('checkout'), 'Kasse');
      expect(l10n.versionOf('de'), isNull);
      expect(l10n.restored.discarded, ['de']);
      expect(l10n.restored.discardedBuild, isNull);
      expect(l10n.restored.toString(), contains("discarded: [de]"));
      expect(l10n.restored.toString(), isNot(contains('null')));
    });

    test('are applied by an app that gives none', () {
      final l10n = start(store);
      expect(l10n.t('checkout'), 'Zur Kasse');
      expect(l10n.restored.discarded, isEmpty);
    });
  });

  group('a Localizer without a build', () {
    test('applies what any build saved', () {
      final store = MemoryUpdateStore();
      start(store, build: '412').update('de', {'checkout': 'Zur Kasse'});
      final l10n = start(store);
      expect(l10n.t('checkout'), 'Zur Kasse');
      expect(l10n.restored.discarded, isEmpty);
    });
  });

  group('nothing saved', () {
    test('an empty store reports nothing discarded', () {
      final restored = start(MemoryUpdateStore(), build: '413').restored;
      expect(restored.discarded, isEmpty);
      expect(restored.toString(), isNot(contains('discarded')));
    });

    test('a saved locale without messages or version is not listed', () {
      final store = MemoryUpdateStore(
        const SavedUpdates({
          'de': SavedLocale(),
          'en': SavedLocale(version: '3'),
        }, '412'),
      );
      expect(start(store, build: '413').restored.discarded, ['en']);
    });

    test('a store that cannot be read is an error, not a discard', () {
      final restored = start(_Broken(), build: '413').restored;
      expect(restored.error, isA<StateError>());
      expect(restored.discarded, isEmpty);
    });
  });

  group('the build argument', () {
    test('an empty build is an ArgumentError', () {
      expect(() => start(MemoryUpdateStore(), build: ' '), throwsArgumentError);
    });

    test('a build without a store changes nothing', () {
      final l10n = Localizer(locale: 'de', messages: shipped, build: '413');
      expect(l10n.t('checkout'), 'Kasse');
      expect(l10n.restored.discarded, isEmpty);
    });

    test('locales in the report are lower-cased and cannot be changed', () {
      final store = MemoryUpdateStore(
        const SavedUpdates({
          'de_AT': SavedLocale(messages: {'checkout': 'Kassa'}),
        }, '412'),
      );
      final discarded = start(store, build: '413').restored.discarded;
      expect(discarded, ['de-at']);
      expect(() => discarded.add('x'), throwsUnsupportedError);
    });
  });
}

class _Broken implements UpdateStore {
  @override
  SavedUpdates load() => throw StateError('cannot read');

  @override
  void save(SavedUpdates updates) {}
}
