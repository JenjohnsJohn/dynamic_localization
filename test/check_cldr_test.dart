import 'package:test/test.dart';

import '../tool/check_cldr.dart';

const cardinal = '''
<?xml version="1.0" encoding="UTF-8" ?>
<supplementalData>
    <version number="\$Revision\$"/>
    <plurals type="cardinal">
        <!-- 1: other -->
        <pluralRules locales="ja ko">
            <pluralRule count="other"> @integer 0~15, 100, … @decimal 0.0~1.5, 10.0, …</pluralRule>
        </pluralRules>
        <!-- 2: one,other -->
        <pluralRules locales="de en">
            <pluralRule count="one">i = 1 and v = 0 @integer 1</pluralRule>
            <pluralRule count="other"> @integer 0, 2~16, 100, … @decimal 0.0~1.5, 10.0, …</pluralRule>
        </pluralRules>
        <pluralRules locales="pt_PT">
            <pluralRule count="one">i = 1 and v = 0 @integer 1</pluralRule>
            <pluralRule count="many">e = 0 and i != 0 and i % 1000000 = 0 and v = 0 or e != 0..5 @integer 1000000, 1c6, 2c6, … @decimal 1.0000001c6, …</pluralRule>
            <pluralRule count="other"> @integer 0, 2~16, 100, 1c3, … @decimal 0.0~1.5, 10.0, 1.0001c3, …</pluralRule>
        </pluralRules>
    </plurals>
</supplementalData>
''';

String ordinal(String englishOne) =>
    '''
<supplementalData>
    <plurals type="ordinal">
        <pluralRules locales="de">
            <pluralRule count="other"> @integer 0~15, 100, …</pluralRule>
        </pluralRules>
        <pluralRules locales="en">
            <pluralRule count="one">$englishOne @integer 1, 21, 31, …</pluralRule>
            <pluralRule count="two">n % 10 = 2 and n % 100 != 12 @integer 2, 22, 32, …</pluralRule>
            <pluralRule count="few">n % 10 = 3 and n % 100 != 13 @integer 3, 23, 33, …</pluralRule>
            <pluralRule count="other"> @integer 0, 4~18, 100, …</pluralRule>
        </pluralRules>
    </plurals>
</supplementalData>
''';

void main() {
  group('readCldrRules', () {
    test('reads the type, the language codes and the conditions', () {
      final rules = readCldrRules(cardinal);
      expect(rules.ordinal, isFalse);
      expect(rules.languages.keys, ['ja', 'ko', 'de', 'en', 'pt_PT']);
      expect(rules.languages['en'], {
        'one': 'i = 1 and v = 0 @integer 1',
        'other': '@integer 0, 2~16, 100, … @decimal 0.0~1.5, 10.0, …',
      });
      expect(rules.languages['ja']!.keys, ['other']);
    });

    test('knows an ordinal file', () {
      expect(readCldrRules(ordinal('n = 1')).ordinal, isTrue);
    });

    test('a comment is not read as a rule', () {
      final rules = readCldrRules('''
<plurals type="cardinal">
  <!-- <pluralRules locales="xx"><pluralRule count="one">n = 1</pluralRule></pluralRules> -->
  <pluralRules locales="en"><pluralRule count="one">n = 1</pluralRule></pluralRules>
</plurals>''');
      expect(rules.languages.keys, ['en']);
    });

    test('rejects a text that is not one of the two files', () {
      expect(() => readCldrRules('<html></html>'), throwsFormatException);
      expect(
        () => readCldrRules('<plurals type="cardinal"></plurals>'),
        throwsFormatException,
      );
    });
  });

  group('samplesOf', () {
    test('takes the ends of ranges and the single values', () {
      expect(samplesOf('n = 1 @integer 0, 2~16, 100, … @decimal 0.1~1.5, …'), [
        0,
        2,
        16,
        100,
        0.1,
        1.5,
      ]);
    });

    test('leaves out what a Dart number cannot show', () {
      expect(samplesOf('@integer 1c6, 3 @decimal 1.0, 1.50, 2.5, 1.0c6'), [
        3,
        2.5,
      ]);
    });

    test('a condition without samples has none', () {
      expect(samplesOf('n = 1'), isEmpty);
    });
  });

  group('compareWithBuiltIn', () {
    test('finds no difference where the rules are the built-in ones', () {
      expect(compareWithBuiltIn(readCldrRules(cardinal)), isEmpty);
      expect(
        compareWithBuiltIn(
          readCldrRules(ordinal('n % 10 = 1 and n % 100 != 11')),
        ),
        isEmpty,
      );
    });

    test('root, the entry for a language that is not known, is built in', () {
      final rules = readCldrRules(
        cardinal.replaceFirst('"ja ko"', '"ja root"'),
      );
      expect(rules.languages.keys, contains('root'));
      expect(compareWithBuiltIn(rules), isEmpty);
    });

    test('names the numbers that differ, and stops after a few', () {
      final differences = compareWithBuiltIn(
        readCldrRules(ordinal('n = 1')),
        perLanguage: 2,
      );
      expect(differences, [
        'en: 21 is one, the file says other',
        'en: 31 is one, the file says other',
        startsWith('en: ... and '),
      ]);
    });

    test('checks the samples of the file as well', () {
      final rules = readCldrRules('''
<plurals type="cardinal">
  <pluralRules locales="en">
    <pluralRule count="one">n = 1 @integer 1, 2</pluralRule>
  </pluralRules>
</plurals>''');
      expect(compareWithBuiltIn(rules, numbers: const []), [
        'en: sample 2 is other, the file lists it under one',
      ]);
    });

    test('a rule that cannot be read is a difference, not a crash', () {
      final rules = readCldrRules('''
<plurals type="cardinal">
  <pluralRules locales="en">
    <pluralRule count="one">n is 1</pluralRule>
  </pluralRules>
</plurals>''');
      expect(compareWithBuiltIn(rules, numbers: const []), [
        startsWith('en: cannot read the rule'),
      ]);
    });

    test('positions are compared for whole numbers only', () {
      final rules = readCldrRules('''
<plurals type="ordinal">
  <pluralRules locales="fr">
    <pluralRule count="one">n = 1 @integer 1</pluralRule>
  </pluralRules>
</plurals>''');
      expect(compareWithBuiltIn(rules, numbers: const [1, 1.5, 2]), isEmpty);
    });
  });

  test('the numbers to compare hold whole numbers, millions and fractions '
      'with one and two digits', () {
    final numbers = numbersToCompare();
    expect(numbers, containsAll([0, 20000, 1000000, 0.1, 200.9, 0.01, 25.99]));
    expect(numbers.where((n) => n.toString().endsWith('.0')), isEmpty);
  });
}
