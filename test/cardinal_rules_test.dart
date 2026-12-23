import 'package:dynamic_localization/dynamic_localization.dart';
import 'package:dynamic_localization/src/cardinal_rules.dart';
import 'package:test/test.dart';

void main() {
  Map<num, String> of(String language, List<num> numbers) => {
    for (final n in numbers) n: pluralRuleFor(language)(n),
  };

  group('how a number is read', () {
    test('a whole number has no fraction digits, also as a double', () {
      for (final n in <num>[7, 7.0]) {
        final o = Operands.of(n);
        expect((o.i, o.v, o.f), (7, 0, 0));
        expect(o.whole, isTrue);
      }
    });

    test('the fraction digits are the ones Dart prints', () {
      expect(_parts(1.5), (1, 1, 5));
      expect(_parts(1.25), (1, 2, 25));
      expect(_parts(0.01), (0, 2, 1));
      expect(_parts(12.011), (12, 3, 11));
    });

    test('the sign is ignored', () {
      expect(_parts(-1), (1, 0, 0));
      expect(_parts(-2.5), (2, 1, 5));
      expect(pluralRuleFor('en')(-1), 'one');
      expect(pluralRuleFor('fr')(-1.5), 'one');
    });

    test('a very small number is not read from its exponent', () {
      expect(1e-7.toString(), contains('e'));
      expect(_parts(1e-7), (0, 7, 1));
    });

    test('a number that is not a number is other everywhere it can be', () {
      expect(pluralRuleFor('en')(double.nan), 'other');
      expect(pluralRuleFor('en')(double.infinity), 'other');
      expect(pluralRuleFor('ar')(double.nan), 'other');
    });
  });

  group('codes', () {
    test('every language code of the CLDR 49 table has a rule', () {
      // 225 codes of the table with `und` and `root`, the old codes `in`,
      // `iw` and `ji`, and `pt-pt`; `kok-latn` is found through `kok`.
      expect(cardinalRules, hasLength(228));
      expect(cardinalRules.keys, containsAll(['en', 'lt', 'sl', 'he', 'cy']));
    });

    test('a locale gets the rule of its language', () {
      expect(pluralRuleFor('de-AT')(1), 'one');
      expect(pluralRuleFor('ar_EG')(2), 'two');
      expect(pluralRuleFor('PL')(5), 'many');
    });

    test('und, the language that is not known, has the single form', () {
      expect(pluralRuleFor('und')(1), 'other');
      expect(pluralRuleFor('root')(1), 'other');
      expect(pluralRuleFor('xx')(1), 'one');
    });

    test('European Portuguese has its own rule', () {
      expect(of('pt', [0, 1, 1.5, 2]), {
        0: 'one',
        1: 'one',
        1.5: 'one',
        2: 'other',
      });
      for (final code in ['pt-PT', 'pt_PT', 'pt-pt']) {
        expect(of(code, [0, 1, 1.5, 2]), {
          0: 'other',
          1: 'one',
          1.5: 'other',
          2: 'other',
        }, reason: code);
      }
      expect(pluralRuleFor('pt-BR')(0), 'one');
    });

    test('a Localizer finds the rule of the locale', () {
      const message = '{n, plural, one{# dia} other{# dias}}';
      final portugal = Localizer(
        locale: 'pt-PT',
        messages: {
          'pt-PT': {'days': message},
        },
      );
      final brazil = Localizer(
        locale: 'pt-BR',
        messages: {
          'pt-BR': {'days': message},
        },
      );
      expect(portugal.t('days', args: {'n': 0}), '0 dias');
      expect(brazil.t('days', args: {'n': 0}), '0 dia');
    });
  });

  group('languages with one and other', () {
    test('Spanish, Italian and Catalan: only 1', () {
      for (final language in ['es', 'it', 'ca']) {
        expect(of(language, [0, 1, 2, 1.5]), {
          0: 'other',
          1: 'one',
          2: 'other',
          1.5: 'other',
        }, reason: language);
      }
    });

    test('Hindi, Bengali and Persian: 0, 1 and everything between', () {
      for (final language in ['hi', 'bn', 'fa']) {
        expect(of(language, [0, 0.5, 1, 1.5, 2]), {
          0: 'one',
          0.5: 'one',
          1: 'one',
          1.5: 'other',
          2: 'other',
        }, reason: language);
      }
    });

    test('Danish: 1, and fractions below 2', () {
      expect(of('da', [0, 0.5, 1, 1.5, 2, 2.5]), {
        0: 'other',
        0.5: 'one',
        1: 'one',
        1.5: 'one',
        2: 'other',
        2.5: 'other',
      });
    });

    test('Icelandic and Macedonian: the last digit, but not 11', () {
      for (final language in ['is', 'mk']) {
        expect(of(language, [1, 11, 21, 101, 111, 2, 0.1, 0.11, 0.21]), {
          1: 'one',
          11: 'other',
          21: 'one',
          101: 'one',
          111: 'other',
          2: 'other',
          0.1: 'one',
          0.11: 'other',
          0.21: 'one',
        }, reason: language);
      }
    });

    test('Filipino: everything that does not end in 4, 6 or 9', () {
      expect(of('fil', [0, 1, 3, 4, 6, 9, 10, 14, 0.4, 0.5]), {
        0: 'one',
        1: 'one',
        3: 'one',
        4: 'other',
        6: 'other',
        9: 'other',
        10: 'one',
        14: 'other',
        0.4: 'other',
        0.5: 'one',
      });
    });
  });

  group('a million', () {
    test('is many in French, Spanish, Italian, Portuguese and Catalan', () {
      for (final language in ['fr', 'es', 'it', 'pt', 'pt-PT', 'ca']) {
        expect(of(language, [1000000, 3000000, 1000001, 1500000, 100000]), {
          1000000: 'many',
          3000000: 'many',
          1000001: 'other',
          1500000: 'other',
          100000: 'other',
        }, reason: language);
      }
    });

    test('a message without a many case uses other', () {
      final french = Localizer(
        locale: 'fr',
        messages: {
          'fr': {
            'days': '{n, plural, one{# jour} other{# jours}}',
            'long': '{n, plural, one{# jour} many{# de jours} other{# jours}}',
          },
        },
      );
      expect(french.t('days', args: {'n': 1000000}), '1000000 jours');
      expect(french.t('long', args: {'n': 1000000}), '1000000 de jours');
      expect(french.t('long', args: {'n': 2}), '2 jours');
    });
  });

  group('languages with more forms', () {
    test('Lithuanian', () {
      expect(of('lt', [0, 1, 2, 9, 10, 11, 19, 21, 22, 111, 1.5]), {
        0: 'other',
        1: 'one',
        2: 'few',
        9: 'few',
        10: 'other',
        11: 'other',
        19: 'other',
        21: 'one',
        22: 'few',
        111: 'other',
        1.5: 'many',
      });
    });

    test('Latvian', () {
      expect(of('lv', [0, 1, 2, 10, 11, 19, 21, 0.1, 0.11, 0.21, 0.2]), {
        0: 'zero',
        1: 'one',
        2: 'other',
        10: 'zero',
        11: 'zero',
        19: 'zero',
        21: 'one',
        0.1: 'one',
        0.11: 'zero',
        0.21: 'one',
        0.2: 'other',
      });
    });

    test('Romanian', () {
      expect(of('ro', [0, 1, 2, 19, 20, 100, 101, 119, 120, 1.5]), {
        0: 'few',
        1: 'one',
        2: 'few',
        19: 'few',
        20: 'other',
        100: 'other',
        101: 'few',
        119: 'few',
        120: 'other',
        1.5: 'few',
      });
    });

    test('Croatian and Serbian', () {
      for (final language in ['hr', 'sr', 'bs']) {
        expect(of(language, [1, 2, 4, 5, 11, 12, 21, 22, 0.1, 0.2, 0.5]), {
          1: 'one',
          2: 'few',
          4: 'few',
          5: 'other',
          11: 'other',
          12: 'other',
          21: 'one',
          22: 'few',
          0.1: 'one',
          0.2: 'few',
          0.5: 'other',
        }, reason: language);
      }
    });

    test('Slovenian', () {
      expect(of('sl', [1, 2, 3, 4, 5, 101, 102, 103, 105, 1.5]), {
        1: 'one',
        2: 'two',
        3: 'few',
        4: 'few',
        5: 'other',
        101: 'one',
        102: 'two',
        103: 'few',
        105: 'other',
        1.5: 'few',
      });
    });

    test('Hebrew', () {
      expect(of('he', [0, 1, 2, 3, 10, 0.5, 1.5]), {
        0: 'other',
        1: 'one',
        2: 'two',
        3: 'other',
        10: 'other',
        0.5: 'one',
        1.5: 'other',
      });
    });

    test('Belarusian counts like Russian', () {
      expect(
        of('be', [1, 2, 5, 11, 21, 1.5]),
        of('ru', [1, 2, 5, 11, 21, 1.5]),
      );
    });

    test('Irish, Maltese and Welsh', () {
      expect(of('ga', [1, 2, 3, 6, 7, 10, 11]), {
        1: 'one',
        2: 'two',
        3: 'few',
        6: 'few',
        7: 'many',
        10: 'many',
        11: 'other',
      });
      expect(of('mt', [0, 1, 2, 3, 10, 11, 19, 20, 103, 111]), {
        0: 'few',
        1: 'one',
        2: 'two',
        3: 'few',
        10: 'few',
        11: 'many',
        19: 'many',
        20: 'other',
        103: 'few',
        111: 'many',
      });
      expect(of('cy', [0, 1, 2, 3, 4, 6, 7]), {
        0: 'zero',
        1: 'one',
        2: 'two',
        3: 'few',
        4: 'other',
        6: 'many',
        7: 'other',
      });
    });
  });

  group('languages with fewer forms than English', () {
    test('Thai and Indonesian have one form', () {
      expect(of('th', [0, 1, 2]), {0: 'other', 1: 'other', 2: 'other'});
      expect(of('id', [0, 1, 2]), {0: 'other', 1: 'other', 2: 'other'});
    });

    test('Vietnamese has one for 0 and 1 in CLDR 49', () {
      expect(of('vi', [0, 1, 2]), {0: 'one', 1: 'one', 2: 'other'});
    });
  });
}

(int, int, int) _parts(num n) {
  final o = Operands.of(n);
  return (o.i, o.v, o.f);
}
