// Uses dart:io, so it runs on the VM and not compiled to JavaScript.
@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

/// What `example/dynamic_localization_example.dart` prints, line for line.
/// CI runs the example and only sees that it ends; this file reads what it
/// says. Run from the package root, as `dart test` does.
void main() {
  const example = 'example/dynamic_localization_example.dart';

  // `main()` up to the first update: the shipped messages.
  const shippedMessages = [
    'Servus Mia!',
    'Dein Warenkorb ist leer',
    '3 Artikel',
    'Check out',
    '2. in der Warteschlange',
    '2nd in line',
    'not translated yet: {cart.checkout}',
    'left over in de: {cart.pay}',
    'other arguments in de: {}',
    'plural forms without a case in de: {}',
    'select cases nobody passes in de: {}',
    'plural cases no number reaches in de: {}',
    'greeting: MessageOrigin(de-at)',
    'cart.items: MessageOrigin(de)',
    'cart.checkout: MessageOrigin(en, fallback)',
    'locales: [de, de-at, en]',
    'picked: de-ch',
    'picked: en',
  ];

  // The rest of `main()`: updates, what the server took away, taking back.
  const updates = [
    'applied: [cart.checkout]',
    'rejected cart.items: Arguments {anzahl} differ from {count} in en',
    'rejected greeting: "{" is not closed',
    'Zur Kasse',
    '1 Artikel',
    'cart.checkout: MessageOrigin(de, updated)',
    'versions to send with the next request: {de: 2026-12-21}',
    'missing: promo (de-at)',
    'removed: [promo], promo: promo',
    'taken back: [cart.checkout], now: Check out',
    'dropped version: 2026-12-22, {}',
  ];

  const restart = [
    'saved: true',
    'after a restart: Zur Kasse, {de: 7}',
    'restored: {de: UpdateReport(applied: 1, rejected: {}, version: 7)}',
    'new build: Check out, {}',
    'left out: [de]',
    'damaged file reported: true',
    'shipped text again: Check out',
  ];

  const ownRule = [
    '1 fail',
    '3 faila',
    '5 failu',
    '11 failu',
    '21 fail',
    'not a rule: Expected "=" or "!=", found "is" in the condition',
  ];

  const numbers = ["12'000 Schritte", '1,250 miles to go, order 20261224'];

  const checks = [
    'missing in de: {cart.checkout}',
    'left over in de: {cart.pay}',
    'other arguments in de:',
    '  greeting: Arguments {nmae} differ from {name} in en',
    'select cases nobody passes in de:',
    '  reply: select of {gender} has the case weiblich that en does not '
        'have (en has female, male)',
    'plural cases no number reaches in de:',
    '  inbox: plural of {count} has the case One that no number reaches',
    'plural forms without a case in de:',
    '  inbox: plural of {count} has no case for one (1)',
    'plural forms without a case in pl:',
    '  files: plural of {count} has no case for few (2), many (0)',
    '11 findings in de, en, pl',
    'de/cart.checkout: No message, shown in en',
    'de/cart.pay: Not a key of en',
    'de/greeting: Arguments {nmae} differ from {name} in en',
    'de/inbox: plural of {count} has no case for one (1)',
    'de/inbox: plural of {count} has the case One that no number reaches',
    'de/reply: select of {gender} has the case weiblich that en does not '
        'have (en has female, male)',
    'pl/greeting: No message, shown in en',
    'pl/cart.checkout: No message, shown in en',
    'pl/reply: No message, shown in en',
    'pl/inbox: No message, shown in en',
    'pl/files: plural of {count} has no case for few (2), many (0)',
    '1 Nachrichten',
    '5 pliki',
    'messages without a text in de:',
    '  terms: Empty, en has a text',
  ];

  // The listener of `changes` in `main()`.
  const changed = '-- messages changed, rebuild';

  late ProcessResult result;
  late List<String> lines;

  setUpAll(() {
    result = Process.runSync(Platform.resolvedExecutable, [example]);
    lines = const LineSplitter().convert(result.stdout as String);
  });

  /// The lines from [from] on, as many as [expected] has.
  List<String> block(int from, List<String> expected) => [
    for (var i = from; i < from + expected.length && i < lines.length; i++)
      lines[i],
  ];

  test('the example ends with exit code 0 and writes nothing to stderr', () {
    expect(result.stderr, isEmpty);
    expect(result.exitCode, 0);
  });

  test('the shipped messages: texts, checks, origins, picked locales', () {
    expect(block(0, shippedMessages), shippedMessages);
  });

  test('updates: applied and rejected, versions, removed, taken back', () {
    expect(block(shippedMessages.length, updates), updates);
  });

  test('restart(): a saved update, a new build, a damaged file', () {
    final from = shippedMessages.length + updates.length;
    expect(block(from, restart), restart);
  });

  test('ownRule(): a rule from CLDR text, and a text that is no rule', () {
    final from = shippedMessages.length + updates.length + restart.length;
    expect(block(from, ownRule), ownRule);
  });

  test('numbers(): the number in the locale of the text', () {
    final from =
        shippedMessages.length +
        updates.length +
        restart.length +
        ownRule.length;
    expect(block(from, numbers), numbers);
  });

  test('checks(): one slip for each check, and the report of check()', () {
    final from =
        shippedMessages.length +
        updates.length +
        restart.length +
        ownRule.length +
        numbers.length;
    expect(block(from, checks), checks);
  });

  test('the listener is told five times, after everything else', () {
    // Four updates and two calls of revert follow the `listen`. The last
    // revert finds no message to take back, so it is not announced.
    final before = [
      ...shippedMessages,
      ...updates,
      ...restart,
      ...ownRule,
      ...numbers,
      ...checks,
    ];
    expect(lines.where((line) => line == changed), hasLength(5));
    // `changes` tells its listeners after the code that made the change has
    // finished. The example never waits, so its five lines come last.
    expect(lines.sublist(0, before.length), isNot(contains(changed)));
    expect(lines.sublist(before.length), List.filled(5, changed));
  });

  test('nothing else is printed', () {
    expect(
      lines,
      hasLength(
        shippedMessages.length +
            updates.length +
            restart.length +
            ownRule.length +
            numbers.length +
            checks.length +
            5,
      ),
    );
  });

  group('the README', () {
    late String readme;

    setUpAll(() => readme = File('README.md').readAsStringSync());

    test('its first example shows three texts the example prints', () {
      for (final text in ['Servus Mia!', '3 Artikel', 'Check out']) {
        expect(readme, contains('// $text '), reason: text);
        expect(shippedMessages, contains(text));
      }
    });

    test('its update shows the report the example prints', () {
      expect(readme, contains('report.applied;   // [cart.checkout]\n'));
      expect(updates, contains('applied: [cart.checkout]'));
      expect(
        readme,
        contains(
          'report.rejected;  // {cart.items: Arguments {anzahl} differ '
          'from {count} in en,\n'
          '                  //  greeting: "{" is not closed}\n',
        ),
      );
      expect(
        updates,
        containsAll([
          'rejected cart.items: Arguments {anzahl} differ from {count} in en',
          'rejected greeting: "{" is not closed',
        ]),
      );
      expect(readme, contains('// 1 Artikel - still the shipped text\n'));
      expect(updates, contains('1 Artikel'));
    });

    test('"Where a text comes from" shows the four origins it prints', () {
      // The section's Localizer is the example's: en, de and de-AT, read in
      // de-AT, and the same update of `cart.checkout`.
      const shown = {
        "l10n.originOf('greeting');      // MessageOrigin(de-at)\n":
            'greeting: MessageOrigin(de-at)',
        "l10n.originOf('cart.items');    // MessageOrigin(de) - from the parent\n":
            'cart.items: MessageOrigin(de)',
        "l10n.originOf('cart.checkout'); // MessageOrigin(en, fallback) - not "
                'translated\n':
            'cart.checkout: MessageOrigin(en, fallback)',
      };
      shown.forEach((inReadme, printed) {
        expect(readme, contains(inReadme), reason: printed);
        expect(shippedMessages, contains(printed));
      });
      expect(
        readme,
        contains(
          "l10n.update('de', {'cart': {'checkout': 'Zur Kasse'}});\n"
          "l10n.originOf('cart.checkout'); // MessageOrigin(de, updated) - "
          'downloaded\n',
        ),
      );
      expect(
        updates,
        containsAll(['Zur Kasse', 'cart.checkout: MessageOrigin(de, updated)']),
      );
    });

    test('"Which locale to start with" picks what the example picks', () {
      final source = File(example).readAsStringSync();

      // The same call in both, and the answer the example prints for it.
      const swiss = "l10n.pickLocale(['de-CH', 'fr'])";
      expect(readme, contains('l10n.locale = $swiss; // de-ch\n'));
      expect(source, contains("print('picked: \${$swiss}');"));
      expect(shippedMessages, contains('picked: de-ch'));

      // Nothing fits: the fallback locale. The lists differ (the README asks
      // for ja, the example for ja and pt); the answer is the same.
      expect(readme, contains('// en, the fallback locale\n'));
      expect(shippedMessages, contains('picked: en'));
    });

    test('"After an app update" leaves out what the example leaves out', () {
      expect(
        readme,
        contains(
          'l10n.restored.discarded;      // [de] - saved by another build, '
          'left out\n',
        ),
      );
      expect(restart, contains('left out: [de]'));
    });

    test('Develop says that a test reads the output', () {
      expect(readme, contains('`test/example_test.dart`'));
    });
  });
}
