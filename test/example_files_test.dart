// Uses dart:io, so it runs on the VM and not compiled to JavaScript.
@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:dynamic_localization/dynamic_localization.dart';
import 'package:test/test.dart';

import '../bin/check.dart';

/// The message files in `example/l10n`: what the command says about them,
/// and that CI and the README still point at them. Run from the package
/// root, as `dart test` does.
void main() {
  const folder = 'example/l10n';
  const command = 'dart run dynamic_localization:check $folder';

  Map<String, Map<String, Object?>> read() => {
    for (final file in Directory(folder).listSync().whereType<File>())
      file.uri.pathSegments.last.replaceFirst('.json', ''):
          jsonDecode(file.readAsStringSync()) as Map<String, Object?>,
  };

  test('the folder has one .json file per locale and nothing else', () {
    final names = [
      for (final entry in Directory(folder).listSync())
        entry.uri.pathSegments.lastWhere((segment) => segment.isNotEmpty),
    ]..sort();
    expect(names, ['de-AT.json', 'de.json', 'en.json']);
  });

  test('the command finds nothing in them: exit code 0', () {
    final out = StringBuffer();
    final err = StringBuffer();
    expect(runCheck([folder], out: out, err: err), 0);
    expect(out.toString(), 'Nothing found in de, de-at, en\n');
    expect(err.toString(), isEmpty);
  });

  test('a Localizer built from them writes the texts', () {
    final l10n = Localizer(locale: 'de-AT', messages: read());
    expect(l10n.check().findings, isEmpty);
    expect(l10n.t('greeting', args: {'name': 'Mia'}), 'Servus Mia!');
    expect(l10n.t('cart.items', args: {'count': 3}), '3 Artikel');
    expect(l10n.t('cart.checkout'), 'Zur Kasse');
    expect(l10n.t('queue', args: {'place': 2}), '2. in der Warteschlange');
    l10n.locale = 'en';
    expect(l10n.t('cart.items', args: {'count': 1}), '1 item');
    expect(l10n.t('queue', args: {'place': 2}), '2nd in line');
  });

  test('a slip in one of them is found: exit code 1', () {
    final copy = Directory.systemTemp.createTempSync('dynamic_localization_');
    addTearDown(() => copy.deleteSync(recursive: true));
    for (final file in Directory(folder).listSync().whereType<File>()) {
      file.copySync('${copy.path}/${file.uri.pathSegments.last}');
    }
    final de = File('${copy.path}/de.json');
    de.writeAsStringSync(
      de.readAsStringSync().replaceFirst('{name}', '{nmae}'),
    );
    final out = StringBuffer();
    expect(runCheck([copy.path], out: out, err: StringBuffer()), 1);
    expect(
      const LineSplitter().convert(out.toString()),
      contains('de/greeting: Arguments {nmae} differ from {name} in en'),
    );
  });

  test('CI runs the command over the folder', () {
    final workflow = File('.github/workflows/ci.yml').readAsStringSync();
    expect(workflow, contains('run: $command\n'));
  });

  test('the README names the folder and the command for it', () {
    final readme = File('README.md').readAsStringSync();
    expect(readme, contains('`$folder`'));
    expect(readme, contains('\n$command\n'));
  });
}
