// Uses dart:io, so it runs on the VM and not compiled to JavaScript.
@TestOn('vm')
library;

import 'dart:io';

import 'package:test/test.dart';

/// CONTRIBUTING.md says "every pull request has to pass what CI runs" and
/// lists the commands. This file reads the workflow and the list, so a step
/// added to one and not to the other fails a test. Run from the package
/// root, as `dart test` does.
void main() {
  late List<String> ciCommands;
  late List<String> listed;

  setUpAll(() {
    // Every one-line `run:` of the workflow, in its order.
    final workflow = File('.github/workflows/ci.yml').readAsLinesSync();
    ciCommands = [
      for (final line in workflow)
        if (line.trimLeft().startsWith('run: '))
          line.trimLeft().substring('run: '.length).trim(),
    ];

    // The first code block below the heading "Checks".
    final contributing = File('CONTRIBUTING.md').readAsLinesSync();
    final heading = contributing.indexOf('## Checks');
    final open = contributing.indexOf('```sh', heading);
    final close = contributing.indexOf('```', open + 1);
    listed = heading < 0 || open < 0 || close < 0
        ? const []
        : contributing.sublist(open + 1, close);
  });

  test('the workflow has the steps this file expects to find', () {
    expect(ciCommands, hasLength(9));
    expect(ciCommands.first, 'dart pub get');
    expect(ciCommands, contains('dart test'));
  });

  test('the tests compiled to JavaScript come right after the tests', () {
    final vm = listed.indexOf('dart test');
    expect(listed[vm + 1], 'dart test -p node');
    expect(ciCommands[vm + 1], 'dart test -p node');
  });

  test('"Checks" lists every command of CI, in the order CI runs them', () {
    expect(listed, ciCommands);
  });

  test('the check of the example files is one of them', () {
    expect(
      listed,
      contains('dart run dynamic_localization:check example/l10n'),
    );
  });

  test('and so is the check of the example .arb files, right after it', () {
    final json = listed.indexOf(
      'dart run dynamic_localization:check example/l10n',
    );
    expect(listed[json + 1], 'dart run dynamic_localization:check example/arb');
  });

  test('the sentence above the list still says what the list is', () {
    final text = File('CONTRIBUTING.md').readAsStringSync();
    expect(
      text,
      contains('Every pull request has to pass what CI runs:\n\n```sh\n'),
    );
  });
}
