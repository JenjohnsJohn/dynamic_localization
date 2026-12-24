/// The cardinal plural rules of CLDR 49, one function per group of languages
/// that share a rule.
///
/// The functions are written with the names CLDR uses for the parts of a
/// number, so that a rule can be compared with its line in the CLDR chart:
/// `n` is the number without its sign, `i` its whole part, `v` how many
/// digits follow the decimal point and `f` those digits as a number.
library;

/// The whole number [n], which is not below zero, as an `int` for a rule.
///
/// A double from 2^53 up can be larger than an `int` holds, and
/// `truncate()` would then give the largest `int` and not the number. The
/// rules ask whether a number is small (0, 1, 2 ...) and for its last
/// digits, at most six of them, so such a number is given as a number above
/// a thousand millions with the same last nine digits. 1e21 stays a whole
/// number of millions that way.
int wholePart(num n) {
  if (n is int || n < 9007199254740992) return n.truncate();
  return 1000000000 + (n % 1000000000).truncate();
}

/// A number the way the CLDR rules look at it.
final class Operands {
  const Operands._(this.i, this.v, this.f);

  /// Takes the digits from the way Dart prints [number]: `1.5` has one digit
  /// after the point, `1.25` has two, and `1.0` is the whole number 1.
  factory Operands.of(num number) {
    final n = number.abs();
    if (n.isNaN || n.isInfinite) return const Operands._(0, 1, 0);
    if (n == n.truncateToDouble()) return Operands._(wholePart(n), 0, 0);
    var text = n.toString();
    if (text.contains('e')) {
      // 1e-7 and smaller: write the digits out, then drop the zeros at the end.
      text = n.toStringAsFixed(20).replaceFirst(RegExp(r'0+$'), '');
    }
    var digits = text.substring(text.indexOf('.') + 1);
    // Enough to tell the last two digits and whether there are exactly two.
    if (digits.length > 15) digits = digits.substring(0, 15);
    return Operands._(n.truncate(), digits.length, int.parse(digits));
  }

  /// The whole part.
  final int i;

  /// The number of digits after the decimal point; 0 for a whole number.
  final int v;

  /// The digits after the decimal point as a number: 5 for 1.5, 25 for 1.25.
  ///
  /// Dart prints no zeros at the end of a fraction, so this is also what
  /// CLDR calls `t`.
  final int f;

  /// Whether the number has no fraction.
  bool get whole => v == 0;

  /// Whether the number is exactly [value] (`n = value` in CLDR).
  bool isExactly(int value) => whole && i == value;
}

typedef _Rule = String Function(Operands o);

bool _in(int value, int from, int to) => value >= from && value <= to;

/// `i % 10 = 1 and i % 100 != 11`, for the whole part or the fraction digits.
bool _endsInOne(int x) => x % 10 == 1 && x % 100 != 11;

/// `x % 10 = 2..4 and x % 100 != 12..14`.
bool _endsInTwoToFour(int x) => _in(x % 10, 2, 4) && !_in(x % 100, 12, 14);

/// A whole number of millions: "1 million de jours", "2 millones de días".
/// (CLDR also puts compact numbers such as "1M" here; a Dart number has no
/// such form.)
bool _millions(Operands o) => o.whole && o.i != 0 && o.i % 1000000 == 0;

String _other(Operands o) => 'other';

/// `one: n = 1`, and `one: i = 1 and v = 0`, which is the same number.
String _one(Operands o) => o.isExactly(1) ? 'one' : 'other';

/// `one: i = 0 or n = 1`
String _zeroPointOrOne(Operands o) =>
    o.i == 0 || o.isExactly(1) ? 'one' : 'other';

/// `one: i = 0,1`
String _belowTwo(Operands o) => o.i < 2 ? 'one' : 'other';

/// `one: n = 0..1`
String _zeroOrOne(Operands o) => o.whole && o.i < 2 ? 'one' : 'other';

String _sinhala(Operands o) =>
    (o.whole && o.i < 2) || (o.i == 0 && o.f == 1) ? 'one' : 'other';

String _tamazight(Operands o) =>
    o.whole && (o.i < 2 || _in(o.i, 11, 99)) ? 'one' : 'other';

String _danish(Operands o) =>
    o.isExactly(1) || (!o.whole && o.i < 2) ? 'one' : 'other';

/// Icelandic and Macedonian: the last digit decides, of the whole number or
/// of the fraction.
String _lastDigitOne(Operands o) =>
    _endsInOne(o.whole ? o.i : o.f) ? 'one' : 'other';

String _filipino(Operands o) {
  if (o.whole && _in(o.i, 1, 3)) return 'one';
  final last = (o.whole ? o.i : o.f) % 10;
  return last != 4 && last != 6 && last != 9 ? 'one' : 'other';
}

String _latvian(Operands o) {
  if (o.whole) {
    if (o.i % 10 == 0 || _in(o.i % 100, 11, 19)) return 'zero';
    return _endsInOne(o.i) ? 'one' : 'other';
  }
  if (o.v == 2) {
    if (_in(o.f % 100, 11, 19)) return 'zero';
    return _endsInOne(o.f) ? 'one' : 'other';
  }
  return o.f % 10 == 1 ? 'one' : 'other';
}

String _langi(Operands o) {
  if (o.isExactly(0)) return 'zero';
  return o.i < 2 ? 'one' : 'other';
}

String _zeroOne(Operands o) {
  if (o.isExactly(0)) return 'zero';
  return o.isExactly(1) ? 'one' : 'other';
}

String _hebrew(Operands o) {
  if (o.whole ? o.i == 1 : o.i == 0) return 'one';
  return o.isExactly(2) ? 'two' : 'other';
}

String _oneTwo(Operands o) {
  if (o.isExactly(1)) return 'one';
  return o.isExactly(2) ? 'two' : 'other';
}

String _tachelhit(Operands o) {
  if (o.i == 0 || o.isExactly(1)) return 'one';
  return o.whole && _in(o.i, 2, 10) ? 'few' : 'other';
}

String _romanian(Operands o) {
  if (o.isExactly(1)) return 'one';
  if (!o.whole || o.i == 0 || _in(o.i % 100, 1, 19)) return 'few';
  return 'other';
}

String _serboCroatian(Operands o) {
  final x = o.whole ? o.i : o.f;
  if (_endsInOne(x)) return 'one';
  return _endsInTwoToFour(x) ? 'few' : 'other';
}

String _french(Operands o) {
  if (o.i < 2) return 'one';
  return _millions(o) ? 'many' : 'other';
}

String _italian(Operands o) {
  if (o.isExactly(1)) return 'one';
  return _millions(o) ? 'many' : 'other';
}

String _gaelic(Operands o) {
  if (!o.whole) return 'other';
  if (o.i == 1 || o.i == 11) return 'one';
  if (o.i == 2 || o.i == 12) return 'two';
  return _in(o.i, 3, 10) || _in(o.i, 13, 19) ? 'few' : 'other';
}

String _slovenian(Operands o) {
  if (!o.whole) return 'few';
  return switch (o.i % 100) {
    1 => 'one',
    2 => 'two',
    3 || 4 => 'few',
    _ => 'other',
  };
}

String _sorbian(Operands o) => switch ((o.whole ? o.i : o.f) % 100) {
  1 => 'one',
  2 => 'two',
  3 || 4 => 'few',
  _ => 'other',
};

String _czech(Operands o) {
  if (!o.whole) return 'many';
  if (o.i == 1) return 'one';
  return _in(o.i, 2, 4) ? 'few' : 'other';
}

String _polish(Operands o) {
  if (!o.whole) return 'other';
  if (o.i == 1) return 'one';
  return _endsInTwoToFour(o.i) ? 'few' : 'many';
}

/// Russian, Ukrainian and Belarusian.
String _eastSlavic(Operands o) {
  if (!o.whole) return 'other';
  if (_endsInOne(o.i)) return 'one';
  return _endsInTwoToFour(o.i) ? 'few' : 'many';
}

String _lithuanian(Operands o) {
  if (!o.whole) return 'many';
  if (_in(o.i % 100, 11, 19)) return 'other';
  return switch (o.i % 10) {
    0 => 'other',
    1 => 'one',
    _ => 'few',
  };
}

String _samogitian(Operands o) {
  if (!o.whole) return 'many';
  if (o.i == 2) return 'two';
  if (_endsInOne(o.i)) return 'one';
  return o.i % 10 >= 2 && !_in(o.i % 100, 11, 19) ? 'few' : 'other';
}

String _breton(Operands o) {
  if (!o.whole) return 'other';
  final ones = o.i % 10;
  final tens = o.i % 100;
  if (ones == 1 && tens != 11 && tens != 71 && tens != 91) return 'one';
  if (ones == 2 && tens != 12 && tens != 72 && tens != 92) return 'two';
  if ((ones == 3 || ones == 4 || ones == 9) &&
      !_in(tens, 10, 19) &&
      !_in(tens, 70, 79) &&
      !_in(tens, 90, 99)) {
    return 'few';
  }
  return o.i != 0 && o.i % 1000000 == 0 ? 'many' : 'other';
}

String _maltese(Operands o) {
  if (!o.whole) return 'other';
  if (o.i == 1) return 'one';
  if (o.i == 2) return 'two';
  if (o.i == 0 || _in(o.i % 100, 3, 10)) return 'few';
  return _in(o.i % 100, 11, 19) ? 'many' : 'other';
}

String _irish(Operands o) {
  if (!o.whole) return 'other';
  return switch (o.i) {
    1 => 'one',
    2 => 'two',
    >= 3 && <= 6 => 'few',
    >= 7 && <= 10 => 'many',
    _ => 'other',
  };
}

String _manx(Operands o) {
  if (!o.whole) return 'many';
  if (o.i % 10 == 1) return 'one';
  if (o.i % 10 == 2) return 'two';
  return o.i % 20 == 0 ? 'few' : 'other';
}

String _cornish(Operands o) {
  if (!o.whole) return 'other';
  final n = o.i;
  if (n == 0) return 'zero';
  if (n == 1) return 'one';
  final tens = n % 100;
  if (tens % 20 == 2 && tens < 90) return 'two';
  if (n % 1000 == 0) {
    final thousands = n % 100000;
    if (_in(thousands, 1000, 20000) ||
        thousands == 40000 ||
        thousands == 60000 ||
        thousands == 80000) {
      return 'two';
    }
  }
  if (n % 1000000 == 100000) return 'two';
  if (tens % 20 == 3 && tens < 90) return 'few';
  if (tens % 20 == 1 && tens < 90) return 'many';
  return 'other';
}

String _arabic(Operands o) {
  if (!o.whole) return 'other';
  if (o.i < 3) return const ['zero', 'one', 'two'][o.i];
  if (_in(o.i % 100, 3, 10)) return 'few';
  return o.i % 100 >= 11 ? 'many' : 'other';
}

String _welsh(Operands o) {
  if (!o.whole) return 'other';
  return switch (o.i) {
    0 => 'zero',
    1 => 'one',
    2 => 'two',
    3 => 'few',
    6 => 'many',
    _ => 'other',
  };
}

/// The rule of every language code in the cardinal table of CLDR 49, and of
/// `pt-pt`, the one locale there whose rule differs from its language.
final cardinalRules = <String, String Function(Operands)>{
  for (final MapEntry(key: codes, value: rule) in _groups.entries)
    for (final code in codes.split(' ')) code: rule,
};

const _groups = <String, _Rule>{
  // `und` is the entry of CLDR for a language that is not known. The XML
  // files of a release call the same entry `root`.
  'bm bo dz hnj id ig ii in ja jbo jv jw kde kea km ko lkt lo ms my nqo osa '
          'root sah ses sg su th to tpi und wo yo yue zh':
      _other,
  'am as bn doi fa gu hi kn kok pcm tg vi zu': _zeroPointOrOne,
  'ff hy kab': _belowTwo,
  'ast de en et fi fy ia ie io ji lij nl sc sv sw ur yi': _one,
  'si': _sinhala,
  'ak bho csw guw ln mg nso pa ti wa': _zeroOrOne,
  'tzm': _tamazight,
  'af an asa az bal bem bez bg brx ce cgg chr ckb dv ee el eo eu fo fur gsw '
          'ha haw hu jgo jmc ka kaj kcg kk kkj kl ks ksb ku ky lb lg mas mgo '
          'ml mn mr nah nb nd ne nn nnh no nr ny nyn om or os pap ps rm rof '
          'rwk saq sd sdh seh sn so sq ss ssy st syr ta te teo tig tk tn tr '
          'ts ug uz ve vo vun wae xh xog':
      _one,
  'da': _danish,
  'is mk': _lastDigitOne,
  'ceb fil tl': _filipino,
  'lv prg': _latvian,
  'lag': _langi,
  'blo cv ksh': _zeroOne,
  'he iw': _hebrew,
  'iu naq sat se sma smi smj smn sms': _oneTwo,
  'shi': _tachelhit,
  'mo ro': _romanian,
  'bs hr sh sr': _serboCroatian,
  'fr pt': _french,
  'ca gl it lld pt-pt scn vec es': _italian,
  'gd': _gaelic,
  'sl': _slovenian,
  'dsb hsb': _sorbian,
  'cs sk': _czech,
  'pl': _polish,
  'lt': _lithuanian,
  'be ru uk': _eastSlavic,
  'sgs': _samogitian,
  'br': _breton,
  'mt': _maltese,
  'ga': _irish,
  'gv': _manx,
  'kw': _cornish,
  'ar ars': _arabic,
  'cy': _welsh,
};
