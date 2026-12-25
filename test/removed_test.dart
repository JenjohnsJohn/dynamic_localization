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

/// Counts what [Localizer.changes] fired while [body] ran.
Future<int> changesDuring(Localizer l10n, void Function() body) async {
  var count = 0;
  final subscription = l10n.changes.listen((_) => count++);
  body();
  await Future<void>.delayed(Duration.zero);
  await subscription.cancel();
  return count;
}

void main() {
  group('a removed key', () {
    test('that an update added has no message in the locale afterwards', () {
      final l10n = build();
      l10n.update('de', {'promo.banner': 'Nur heute'});
      expect(l10n.t('promo.banner'), 'Nur heute');

      final report = l10n.update('de', {}, removed: ['promo.banner']);

      expect(report.removed, ['promo.banner']);
      expect(report.applied, isEmpty);
      expect(report.rejected, isEmpty);
      expect(l10n.has('promo.banner'), isFalse);
      expect(l10n.t('promo.banner'), 'promo.banner');
    });

    test('is looked up in the fallback locale again', () {
      final l10n = build();
      l10n.update('de', {'cart.checkout': 'Zur Kasse'});

      l10n.update('de', {}, removed: ['cart.checkout']);

      expect(l10n.t('cart.checkout'), 'Check out');
      expect(
        l10n.originOf('cart.checkout'),
        const MessageOrigin(locale: 'en', fallback: true, updated: false),
      );
      expect(l10n.missingKeys('de'), {'cart.checkout'});
    });

    test('is looked up in the parent again', () {
      final l10n = build()..locale = 'de-AT';
      l10n.update('de-AT', {'greeting': 'Servus {name}!'});

      final report = l10n.update('de-AT', {}, removed: ['greeting']);

      expect(report.removed, ['greeting']);
      expect(l10n.t('greeting', args: {'name': 'Mia'}), 'Hallo Mia!');
      expect(l10n.locales, ['de', 'en']);
    });

    test('that the app ships shows its shipped text again', () {
      final l10n = build();
      l10n.update('de', {'greeting': 'Guten Tag {name}!'});

      final report = l10n.update('de', {}, removed: ['greeting']);

      expect(report.removed, ['greeting']);
      expect(l10n.t('greeting', args: {'name': 'Mia'}), 'Hallo Mia!');
      expect(l10n.originOf('greeting')!.updated, isFalse);
    });

    test('that no update touched stays, and is not in the report', () {
      final l10n = build();

      final report = l10n.update('de', {}, removed: ['greeting', 'no.such']);

      expect(report.removed, isEmpty);
      expect(l10n.t('greeting', args: {'name': 'Mia'}), 'Hallo Mia!');
    });

    test('of the fallback locale keeps what the code asks for', () {
      final l10n = build();
      l10n.update('en', {'cart.checkout': 'Pay now', 'promo': 'Today only'});

      final report = l10n.update(
        'en',
        {},
        removed: ['cart.checkout', 'promo', 'greeting'],
      );

      expect(report.removed, ['cart.checkout', 'promo']);
      expect(l10n.t('cart.checkout'), 'Check out');
      expect(l10n.t('promo'), 'promo');
      expect(l10n.t('greeting', args: {'name': 'Mia'}), 'Hallo Mia!');
    });

    test('is only taken from the locale of the update', () {
      final l10n = build();
      l10n.update('de', {'promo': 'Nur heute'});
      l10n.update('en', {'promo': 'Today only'});

      final report = l10n.update('de-AT', {}, removed: ['promo']);
      expect(report.removed, isEmpty);
      expect(l10n.t('promo'), 'Nur heute');

      l10n.update('de', {}, removed: ['promo']);
      expect(l10n.t('promo'), 'Today only');
    });

    test('is found whatever way the locale is written', () {
      final l10n = build();
      l10n.update('de-AT', {'promo': 'Nur heute'});

      final report = l10n.update('de_at', {}, removed: ['promo']);

      expect(report.removed, ['promo']);
    });

    test('is reported once, in the order given', () {
      final l10n = build();
      l10n.update('de', {'a': 'A', 'b': 'B', 'c': 'C'});

      final report = l10n.update('de', {}, removed: ['c', 'a', 'c', 'x']);

      expect(report.removed, ['c', 'a']);
      expect(l10n.t('b'), 'B');
    });

    test('can come back with a later update', () {
      final l10n = build();
      l10n.update('de', {'promo': 'Nur heute'});
      l10n.update('de', {}, removed: ['promo']);

      final report = l10n.update('de', {'promo': 'Nur morgen'});

      expect(report.applied, ['promo']);
      expect(l10n.t('promo'), 'Nur morgen');
    });

    test('removed twice is in the second report no more', () {
      final l10n = build();
      l10n.update('de', {'promo': 'Nur heute'});
      l10n.update('de', {}, removed: ['promo']);

      expect(l10n.update('de', {}, removed: ['promo']).removed, isEmpty);
    });
  });

  group('removed and messages in one update', () {
    test('other keys are applied and removed together', () {
      final l10n = build();
      l10n.update('de', {'promo': 'Nur heute'});

      final report = l10n.update(
        'de',
        {'cart.checkout': 'Zur Kasse'},
        removed: ['promo'],
      );

      expect(report.applied, ['cart.checkout']);
      expect(report.removed, ['promo']);
      expect(l10n.t('cart.checkout'), 'Zur Kasse');
      expect(l10n.t('promo'), 'promo');
    });

    test('a key with a new message is replaced, not removed', () {
      final l10n = build();
      l10n.update('de', {'promo': 'Nur heute'});

      final report = l10n.update(
        'de',
        {'promo': 'Nur morgen'},
        removed: ['promo'],
      );

      expect(report.applied, ['promo']);
      expect(report.removed, isEmpty);
      expect(l10n.t('promo'), 'Nur morgen');
    });

    test('a nested key with a new message is not removed either', () {
      final l10n = build();
      l10n.update('de', {'cart.checkout': 'Zur Kasse'});

      final report = l10n.update(
        'de',
        {
          'cart': {'checkout': 'Jetzt zur Kasse'},
        },
        removed: ['cart.checkout'],
      );

      expect(report.removed, isEmpty);
      expect(l10n.t('cart.checkout'), 'Jetzt zur Kasse');
    });

    test('a key whose new message is rejected keeps its old text', () {
      final l10n = build();
      l10n.update('de', {'greeting': 'Guten Tag {name}!'});

      final report = l10n.update(
        'de',
        {'greeting': 'Guten Tag {name'},
        removed: ['greeting'],
      );

      expect(report.rejected.keys, ['greeting']);
      expect(report.removed, isEmpty);
      expect(l10n.t('greeting', args: {'name': 'Mia'}), 'Guten Tag Mia!');
    });

    test('messages that cannot be read at all remove nothing', () {
      final l10n = build();
      l10n.update('de', {'promo': 'Nur heute'});

      final report = l10n.update('de', {'cart': 7}, removed: ['promo']);

      expect(report.rejected.keys, ['*']);
      expect(report.removed, isEmpty);
      expect(l10n.t('promo'), 'Nur heute');
    });
  });

  group('the version', () {
    test('is recorded by an update that only removes', () {
      final l10n = build();
      l10n.update('de', {'promo': 'Nur heute'}, version: '7');

      final report = l10n.update('de', {}, version: '8', removed: ['promo']);

      expect(report.version, '8');
      expect(l10n.versionOf('de'), '8');
    });

    test('stays when the update comes without one', () {
      final l10n = build();
      l10n.update('de', {'promo': 'Nur heute'}, version: '7');

      final report = l10n.update('de', {}, removed: ['promo']);

      expect(report.version, isNull);
      expect(l10n.versionOf('de'), '7');
    });

    test('is held back by a rejection, and the key is removed anyway', () {
      final l10n = build(versions: {'de': '6'});
      l10n.update('de', {'promo': 'Nur heute'}, version: '7');

      final report = l10n.update(
        'de',
        {'greeting': 'Hallo {name'},
        version: '8',
        removed: ['promo'],
      );

      expect(report.version, isNull);
      expect(report.removed, ['promo']);
      expect(l10n.versionOf('de'), '7');
      expect(l10n.has('promo'), isFalse);
    });
  });

  group('changes', () {
    test('fires once for an update that removes and applies', () async {
      final l10n = build();
      l10n.update('de', {'promo': 'Nur heute', 'extra': 'Mehr'});

      final count = await changesDuring(l10n, () {
        l10n.update(
          'de',
          {'cart.checkout': 'Zur Kasse'},
          removed: ['promo', 'extra'],
        );
      });

      expect(count, 1);
    });

    test('fires for an update that only removes', () async {
      final l10n = build();
      l10n.update('de', {'promo': 'Nur heute'});

      final count = await changesDuring(l10n, () {
        l10n.update('de', {}, removed: ['promo']);
      });

      expect(count, 1);
    });

    test('does not fire when nothing was there to remove', () async {
      final l10n = build();

      final count = await changesDuring(l10n, () {
        l10n.update('de', {}, removed: ['promo', 'greeting']);
      });

      expect(count, 0);
    });
  });

  group('with a store', () {
    test('a removed key is not there after a restart', () {
      final store = CountingStore();
      final first = build(store: store);
      first.update('de', {'promo': 'Nur heute', 'cart.checkout': 'Zur Kasse'});

      first.update('de', {}, removed: ['promo']);

      expect(store.saves, 2);
      expect(store.saved.locales['de']!.messages, {
        'cart.checkout': 'Zur Kasse',
      });
      final second = build(store: store);
      expect(second.has('promo'), isFalse);
      expect(second.t('cart.checkout'), 'Zur Kasse');
    });

    test('the last update of a locale leaves the store when removed', () {
      final store = CountingStore();
      final l10n = build(store: store);
      l10n.update('de', {'promo': 'Nur heute'});

      l10n.update('de', {}, removed: ['promo']);

      expect(store.saved.locales, isEmpty);
    });

    test('a version stays in the store when its last key is removed', () {
      final store = CountingStore();
      final l10n = build(store: store);
      l10n.update('de', {'promo': 'Nur heute'}, version: '7');

      l10n.update('de', {}, removed: ['promo']);

      expect(store.saved.locales['de']!.messages, isEmpty);
      expect(store.saved.locales['de']!.version, '7');
      expect(build(store: store).versionOf('de'), '7');
    });

    test('nothing is saved when nothing was there to remove', () {
      final store = CountingStore();
      final l10n = build(store: store);

      final report = l10n.update('de', {}, removed: ['promo']);

      expect(store.saves, 0);
      expect(report.saveError, isNull);
    });

    test('a failed save is reported and the key is gone anyway', () {
      final store = CountingStore();
      final l10n = build(store: store);
      l10n.update('de', {'promo': 'Nur heute'});
      store.failSave = true;

      final report = l10n.update('de', {}, removed: ['promo']);

      expect(report.saveError, isStateError);
      expect(report.removed, ['promo']);
      expect(l10n.has('promo'), isFalse);
    });
  });

  group('UpdateReport', () {
    test('removed is empty for an update without it', () {
      final report = build().update('de', {'promo': 'Nur heute'});

      expect(report.removed, isEmpty);
      expect(const UpdateReport(applied: [], rejected: {}).removed, isEmpty);
    });

    test('toString names what was removed, and only then', () {
      final l10n = build();
      final plain = l10n.update('de', {'promo': 'Nur heute'});
      final removing = l10n.update('de', {}, removed: ['promo']);

      expect('$plain', 'UpdateReport(applied: 1, rejected: {})');
      expect(
        '$removing',
        'UpdateReport(applied: 0, rejected: {}, removed: [promo])',
      );
    });
  });

  group('revert still does what it did', () {
    test('keys given twice are reported once', () {
      final l10n = build();
      l10n.update('de', {'a': 'A', 'b': 'B'});

      final report = l10n.revert('de', keys: ['b', 'b', 'x', 'a']);

      expect(report.reverted, ['b', 'a']);
    });

    test('a key removed by an update is not reverted again', () {
      final l10n = build();
      l10n.update('de', {'a': 'A', 'b': 'B'});
      l10n.update('de', {}, removed: ['a']);

      expect(l10n.revert('de').reverted, ['b']);
    });
  });
}
