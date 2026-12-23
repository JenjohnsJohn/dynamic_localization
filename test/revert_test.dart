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
  Map<String, String> versions = const {},
}) => Localizer(
  locale: 'de',
  messages: shipped,
  versions: versions,
  store: store,
);

/// A store that counts its saves and fails on demand.
class CountingStore implements UpdateStore {
  bool failSave = false;
  int saves = 0;
  SavedUpdates saved = const SavedUpdates();

  @override
  SavedUpdates load() => saved;

  @override
  void save(SavedUpdates updates) {
    if (failSave) throw StateError('disk full');
    saves++;
    saved = updates;
  }
}

void main() {
  group('the whole locale', () {
    test('a replaced message shows the shipped text again', () {
      final l10n = build();
      l10n.update('de', {'greeting': 'Guten Tag {name}!'});
      expect(l10n.t('greeting', args: {'name': 'Mia'}), 'Guten Tag Mia!');

      final report = l10n.revert('de');

      expect(report.reverted, ['greeting']);
      expect(report.version, isNull);
      expect(report.saveError, isNull);
      expect(l10n.t('greeting', args: {'name': 'Mia'}), 'Hallo Mia!');
    });

    test('a message an update added falls back as before the update', () {
      final l10n = build();
      l10n.update('de', {'cart.checkout': 'Zur Kasse'});
      expect(l10n.t('cart.checkout'), 'Zur Kasse');
      expect(l10n.missingKeys('de'), isEmpty);

      l10n.revert('de');

      expect(l10n.t('cart.checkout'), 'Check out');
      expect(l10n.missingKeys('de'), {'cart.checkout'});
    });

    test('a key that is in no shipped locale is gone', () {
      final missing = <String>[];
      final l10n = Localizer(
        locale: 'de',
        messages: shipped,
        onMissing: (key, _) => missing.add(key),
      );
      l10n.update('de', {'banner': 'Nur heute'});
      expect(l10n.has('banner'), isTrue);

      l10n.revert('de');

      expect(l10n.has('banner'), isFalse);
      expect(l10n.t('banner'), 'banner');
      expect(missing, ['banner']);
    });

    test('several updates of one key go back to the shipped text', () {
      final l10n = build();
      l10n.update('de', {'greeting': 'Guten Tag {name}!'});
      l10n.update('de', {'greeting': 'Moin {name}!'});

      expect(l10n.revert('de').reverted, ['greeting']);
      expect(l10n.t('greeting', args: {'name': 'Mia'}), 'Hallo Mia!');
    });

    test('the recorded version is dropped and reported', () {
      final l10n = build();
      l10n.update('de', {'cart.checkout': 'Zur Kasse'}, version: '8');

      final report = l10n.revert('de');

      expect(report.version, '8');
      expect(l10n.versionOf('de'), isNull);
      expect(l10n.versions, isEmpty);
    });

    test('the locale is at the version it was shipped with again', () {
      final l10n = build(versions: {'de': '5', 'en': '5'});
      l10n.update('de', {'cart.checkout': 'Zur Kasse'}, version: '8');
      expect(l10n.versionOf('de'), '8');

      l10n.revert('de');

      expect(l10n.versions, {'de': '5', 'en': '5'});
    });

    test('a version recorded without messages is dropped too', () {
      final l10n = build();
      l10n.update('de', const {}, version: '8');

      final report = l10n.revert('de');

      expect(report.reverted, isEmpty);
      expect(report.version, '8');
      expect(l10n.versionOf('de'), isNull);
    });

    test('other locales keep their updates and versions', () {
      final l10n = build();
      l10n.update('de', {'greeting': 'Guten Tag {name}!'}, version: '8');
      l10n.update('en', {'greeting': 'Hi {name}!'}, version: '3');

      l10n.revert('de');

      l10n.locale = 'en';
      expect(l10n.t('greeting', args: {'name': 'Mia'}), 'Hi Mia!');
      expect(l10n.versions, {'en': '3'});
    });

    test('the locale is taken as update takes it', () {
      final l10n = build();
      l10n.update('de-AT', {'greeting': 'Servus {name}!'});
      l10n.locale = 'de-AT';

      expect(l10n.revert('de_at').reverted, ['greeting']);
      expect(l10n.t('greeting', args: {'name': 'Mia'}), 'Hallo Mia!');
    });

    test('a rejected message was never in use and is not reported', () {
      final l10n = build();
      l10n.update('de', {'greeting': 'Hallo {name', 'cart.checkout': 'Kasse'});

      expect(l10n.revert('de').reverted, ['cart.checkout']);
    });

    test('a locale without updates gives an empty report', () {
      final l10n = build();

      final report = l10n.revert('de');

      expect(report.reverted, isEmpty);
      expect(report.version, isNull);
      expect(l10n.revert('fr').reverted, isEmpty);
      expect(l10n.t('greeting', args: {'name': 'Mia'}), 'Hallo Mia!');
    });

    test('a second revert finds nothing', () {
      final l10n = build();
      l10n.update('de', {'cart.checkout': 'Zur Kasse'}, version: '8');
      l10n.revert('de');

      final again = l10n.revert('de');

      expect(again.reverted, isEmpty);
      expect(again.version, isNull);
    });

    test('an update after a revert applies as usual', () {
      final l10n = build();
      l10n.update('de', {'cart.checkout': 'Zur Kasse'}, version: '8');
      l10n.revert('de');

      final report = l10n.update('de', {
        'cart.checkout': 'Kasse',
      }, version: '9');

      expect(report.applied, ['cart.checkout']);
      expect(l10n.t('cart.checkout'), 'Kasse');
      expect(l10n.versionOf('de'), '9');
    });
  });

  group('single keys', () {
    test('only the named keys go back', () {
      final l10n = build();
      l10n.update('de', {
        'greeting': 'Guten Tag {name}!',
        'cart.checkout': 'Zur Kasse',
      });

      final report = l10n.revert('de', keys: ['greeting']);

      expect(report.reverted, ['greeting']);
      expect(l10n.t('greeting', args: {'name': 'Mia'}), 'Hallo Mia!');
      expect(l10n.t('cart.checkout'), 'Zur Kasse');
    });

    test('the version stays', () {
      final l10n = build(versions: {'de': '5'});
      l10n.update('de', {'greeting': 'Guten Tag {name}!'}, version: '8');

      final report = l10n.revert('de', keys: ['greeting']);

      expect(report.version, isNull);
      expect(l10n.versionOf('de'), '8');
    });

    test('a key no update touched is left out', () {
      final l10n = build();
      l10n.update('de', {'cart.checkout': 'Zur Kasse'});

      final report = l10n.revert(
        'de',
        keys: ['cart.items', 'nowhere', 'cart.checkout', 'cart.checkout'],
      );

      expect(report.reverted, ['cart.checkout']);
      expect(l10n.t('cart.items', args: {'count': 2}), '2 Artikel');
    });

    test('no keys take nothing back', () {
      final l10n = build();
      l10n.update('de', {'cart.checkout': 'Zur Kasse'}, version: '8');

      expect(l10n.revert('de', keys: const []).reverted, isEmpty);
      expect(l10n.t('cart.checkout'), 'Zur Kasse');
      expect(l10n.versionOf('de'), '8');
    });
  });

  group('changes', () {
    test('fires once for a revert that took something back', () async {
      final l10n = build();
      l10n.update('de', {
        'greeting': 'Guten Tag {name}!',
        'cart.checkout': 'Zur Kasse',
      });
      var fired = 0;
      l10n.changes.listen((_) => fired++);

      l10n.revert('de');
      await Future<void>.delayed(Duration.zero);

      expect(fired, 1);
    });

    test('does not fire when nothing went back', () async {
      final l10n = build();
      l10n.update('de', const {}, version: '8');
      var fired = 0;
      l10n.changes.listen((_) => fired++);

      l10n.revert('de');
      l10n.revert('de', keys: ['greeting']);
      await Future<void>.delayed(Duration.zero);

      expect(fired, 0);
    });
  });

  group('with a store', () {
    test('the next start does not apply what was taken back', () {
      final store = MemoryUpdateStore();
      final first = build(store: store);
      first.update('de', {'cart.checkout': 'Zur Kasse'}, version: '8');
      first.revert('de');

      final second = build(store: store);

      expect(second.t('cart.checkout'), 'Check out');
      expect(second.versions, isEmpty);
      expect(second.restored.locales, isEmpty);
    });

    test('single keys: the rest and the version are still saved', () {
      final store = MemoryUpdateStore();
      final first = build(store: store);
      first.update('de', {
        'greeting': 'Guten Tag {name}!',
        'cart.checkout': 'Zur Kasse',
      }, version: '8');
      first.revert('de', keys: ['greeting']);

      final second = build(store: store);

      expect(second.t('greeting', args: {'name': 'Mia'}), 'Hallo Mia!');
      expect(second.t('cart.checkout'), 'Zur Kasse');
      expect(second.versionOf('de'), '8');
    });

    test('the last key taken back keeps the version saved', () {
      final store = MemoryUpdateStore();
      final first = build(store: store);
      first.update('de', {'cart.checkout': 'Zur Kasse'}, version: '8');
      first.revert('de', keys: ['cart.checkout']);

      final saved = store.load().locales['de']!;
      expect(saved.messages, isEmpty);
      expect(saved.version, '8');
      expect(build(store: store).versionOf('de'), '8');
    });

    test('updates restored from the store can be taken back', () {
      final store = MemoryUpdateStore();
      build(
        store: store,
      ).update('de', {'greeting': 'Guten Tag {name}!'}, version: '8');
      final second = build(store: store, versions: {'de': '5'});
      expect(second.versionOf('de'), '8');

      final report = second.revert('de');

      expect(report.reverted, ['greeting']);
      expect(report.version, '8');
      expect(second.t('greeting', args: {'name': 'Mia'}), 'Hallo Mia!');
      expect(second.versionOf('de'), '5');
      expect(store.load().locales, isEmpty);
    });

    test('nothing is saved when nothing went back', () {
      final store = CountingStore();
      final l10n = build(store: store);
      l10n.update('de', {'cart.checkout': 'Zur Kasse'});
      expect(store.saves, 1);

      l10n.revert('fr');
      l10n.revert('de', keys: ['greeting']);

      expect(store.saves, 1);
    });

    test('a save that fails is reported and the revert holds', () {
      final store = CountingStore();
      final l10n = build(store: store);
      l10n.update('de', {'cart.checkout': 'Zur Kasse'});
      store.failSave = true;

      final report = l10n.revert('de');

      expect(report.saveError, isStateError);
      expect(report.reverted, ['cart.checkout']);
      expect(l10n.t('cart.checkout'), 'Check out');

      // The next save writes the whole state, without the reverted text.
      store.failSave = false;
      l10n.update('en', {'cart.checkout': 'Pay'});
      expect(store.saved.locales.keys, ['en']);
    });
  });

  test('RevertReport prints what it holds', () {
    expect(
      const RevertReport(reverted: ['a'], version: '8').toString(),
      'RevertReport(reverted: [a], version: 8)',
    );
    expect(
      const RevertReport(reverted: []).toString(),
      'RevertReport(reverted: [])',
    );
  });
}
