/// Returns the plural category of [n]: `zero`, `one`, `two`, `few`, `many`
/// or `other`.
typedef PluralRule = String Function(num n);

/// The built-in rule for a language code such as `de` or `pl`.
///
/// The rules follow the CLDR cardinal rules for whole numbers. A number with
/// a fraction is `other`, except in French, where everything below 2 is
/// `one`, and in Czech and Slovak, where it is `many`. A language that is not
/// built in gets the English rule; pass your own rule to `Localizer` for it.
PluralRule pluralRuleFor(String language) =>
    _rules[language.toLowerCase()] ?? _oneOther;

/// The built-in rule for positions (1st, 2nd, 3rd) in a language, used by
/// `selectordinal`.
///
/// The rules follow the CLDR 49 ordinal rules, for every language that has
/// more than one form there: Afrikaans, Albanian, Assamese, Azerbaijani,
/// Belarusian, Bengali, Bulgarian, Catalan, English, French, Georgian,
/// Gujarati, Hindi, Hungarian, Italian, Kazakh, Macedonian, Marathi, Nepali,
/// Odia, Romanian, Spanish, Swedish, Ukrainian, Vietnamese, Welsh and the
/// smaller languages listed in the README. Every other language, and every
/// number that is not a whole number of at least zero, is `other`: most
/// languages write all positions the same way (`1.`, `2.`), so a message
/// with only an `other` case is right for them.
PluralRule ordinalRuleFor(String language) =>
    _ordinalRules[language.toLowerCase()] ?? _other;

bool _whole(num n) => n == n.truncate();

String _oneOther(num n) => n == 1 ? 'one' : 'other';

String _other(num n) => 'other';

String _french(num n) => n >= 0 && n < 2 ? 'one' : 'other';

String _eastSlavic(num n) {
  if (!_whole(n)) return 'other';
  final i = n.abs().toInt();
  if (i % 10 == 1 && i % 100 != 11) return 'one';
  if (i % 10 >= 2 && i % 10 <= 4 && (i % 100 < 12 || i % 100 > 14)) {
    return 'few';
  }
  return 'many';
}

String _polish(num n) {
  if (!_whole(n)) return 'other';
  final i = n.abs().toInt();
  if (i == 1) return 'one';
  if (i % 10 >= 2 && i % 10 <= 4 && (i % 100 < 12 || i % 100 > 14)) {
    return 'few';
  }
  return 'many';
}

String _czech(num n) {
  if (!_whole(n)) return 'many';
  final i = n.abs().toInt();
  if (i == 1) return 'one';
  if (i >= 2 && i <= 4) return 'few';
  return 'other';
}

String _arabic(num n) {
  if (!_whole(n)) return 'other';
  final i = n.abs().toInt();
  if (i == 0) return 'zero';
  if (i == 1) return 'one';
  if (i == 2) return 'two';
  if (i % 100 >= 3 && i % 100 <= 10) return 'few';
  if (i % 100 >= 11) return 'many';
  return 'other';
}

/// Wraps an ordinal rule so that it only sees whole numbers from zero up.
PluralRule _position(String Function(int i) rule) =>
    (n) => _whole(n) && n >= 0 ? rule(n.toInt()) : 'other';

String _firstOnly(int i) => i == 1 ? 'one' : 'other';

String _englishOrdinal(int i) {
  if (i % 10 == 1 && i % 100 != 11) return 'one';
  if (i % 10 == 2 && i % 100 != 12) return 'two';
  if (i % 10 == 3 && i % 100 != 13) return 'few';
  return 'other';
}

String _italianOrdinal(int i) =>
    i == 8 || i == 11 || i == 80 || i == 800 ? 'many' : 'other';

String _ligurianOrdinal(int i) =>
    i == 8 || i == 11 || (i >= 80 && i <= 89) || (i >= 800 && i <= 899)
    ? 'many'
    : 'other';

String _marathiOrdinal(int i) => switch (i) {
  1 => 'one',
  2 || 3 => 'two',
  4 => 'few',
  _ => 'other',
};

String _hindiOrdinal(int i) => i == 6 ? 'many' : _marathiOrdinal(i);

String _bengaliOrdinal(int i) => switch (i) {
  1 || 5 || 7 || 8 || 9 || 10 => 'one',
  2 || 3 => 'two',
  4 => 'few',
  6 => 'many',
  _ => 'other',
};

final _ordinalRules = <String, PluralRule>{
  'en': _position(_englishOrdinal),
  // One form apart from `other`.
  for (final language in const [
    'bal',
    'fil',
    'fr',
    'ga',
    'hy',
    'lo',
    'mo',
    'ms',
    'ro',
    'tl',
    'vi',
  ])
    language: _position(_firstOnly),
  'hu': _position((i) => i == 1 || i == 5 ? 'one' : 'other'),
  'ne': _position((i) => i >= 1 && i <= 4 ? 'one' : 'other'),
  'sv': _position((i) {
    final ones = i % 10;
    final tens = i % 100;
    return (ones == 1 || ones == 2) && tens != 11 && tens != 12
        ? 'one'
        : 'other';
  }),
  'es': _position((i) {
    final ones = i % 10;
    return (ones == 1 || ones == 3) && i % 100 != 11 ? 'one' : 'other';
  }),
  'af': _position((i) => i % 100 >= 2 && i % 100 <= 19 ? 'few' : 'other'),
  'be': _position((i) {
    final ones = i % 10;
    final tens = i % 100;
    return (ones == 2 || ones == 3) && tens != 12 && tens != 13
        ? 'few'
        : 'other';
  }),
  'uk': _position((i) => i % 10 == 3 && i % 100 != 13 ? 'few' : 'other'),
  'tk': _position(
    (i) => i % 10 == 6 || i % 10 == 9 || i == 10 ? 'few' : 'other',
  ),
  'kk': _position((i) {
    final ones = i % 10;
    return ones == 6 || ones == 9 || (ones == 0 && i != 0) ? 'many' : 'other';
  }),
  for (final language in const ['it', 'lld', 'sc', 'vec'])
    language: _position(_italianOrdinal),
  'lij': _position(_ligurianOrdinal),
  'scn': _position(_ligurianOrdinal),
  // Two forms apart from `other`.
  'ka': _position((i) {
    if (i == 1) return 'one';
    final tens = i % 100;
    if (i == 0 ||
        (tens >= 2 && tens <= 20) ||
        tens == 40 ||
        tens == 60 ||
        tens == 80) {
      return 'many';
    }
    return 'other';
  }),
  'sq': _position((i) {
    if (i == 1) return 'one';
    if (i % 10 == 4 && i % 100 != 14) return 'many';
    return 'other';
  }),
  'kw': _position((i) {
    final tens = i % 100;
    if ((i >= 1 && i <= 4) || (tens < 85 && tens % 20 >= 1 && tens % 20 <= 4)) {
      return 'one';
    }
    if (tens == 5) return 'many';
    return 'other';
  }),
  // Three forms apart from `other`.
  'blo': _position((i) {
    if (i == 0) return 'zero';
    if (i == 1) return 'one';
    if (i >= 2 && i <= 6) return 'few';
    return 'other';
  }),
  'bg': _position((i) {
    final ones = i % 10;
    final tens = i % 100;
    if (ones == 1 && tens != 11) return 'one';
    if (ones == 2 && tens != 12) return 'two';
    if ((ones == 3 || ones == 4) && tens != 13 && tens != 14) return 'few';
    return 'other';
  }),
  'mr': _position(_marathiOrdinal),
  'kok': _position(_marathiOrdinal),
  'gd': _position((i) {
    if (i == 1 || i == 11) return 'one';
    if (i == 2 || i == 12) return 'two';
    if (i == 3 || i == 13) return 'few';
    return 'other';
  }),
  'ca': _position(
    (i) => switch (i) {
      1 || 3 => 'one',
      2 => 'two',
      4 => 'few',
      _ => 'other',
    },
  ),
  'mk': _position((i) {
    final ones = i % 10;
    final tens = i % 100;
    if (ones == 1 && tens != 11) return 'one';
    if (ones == 2 && tens != 12) return 'two';
    if ((ones == 7 || ones == 8) && tens != 17 && tens != 18) return 'many';
    return 'other';
  }),
  'az': _position((i) {
    final ones = i % 10;
    final tens = i % 100;
    if (const {1, 2, 5, 7, 8}.contains(ones) ||
        const {20, 50, 70, 80}.contains(tens)) {
      return 'one';
    }
    if (ones == 3 || ones == 4 || (i % 1000 != 0 && i % 100 == 0)) {
      return 'few';
    }
    if (i == 0 || ones == 6 || tens == 40 || tens == 60 || tens == 90) {
      return 'many';
    }
    return 'other';
  }),
  // Four and five forms apart from `other`.
  'hi': _position(_hindiOrdinal),
  'gu': _position(_hindiOrdinal),
  'bn': _position(_bengaliOrdinal),
  'as': _position(_bengaliOrdinal),
  'or': _position(
    (i) => switch (i) {
      1 || 5 || 7 || 8 || 9 => 'one',
      2 || 3 => 'two',
      4 => 'few',
      6 => 'many',
      _ => 'other',
    },
  ),
  'cy': _position(
    (i) => switch (i) {
      0 || 7 || 8 || 9 => 'zero',
      1 => 'one',
      2 => 'two',
      3 || 4 => 'few',
      5 || 6 => 'many',
      _ => 'other',
    },
  ),
};

const _rules = <String, PluralRule>{
  'en': _oneOther,
  'de': _oneOther,
  'nl': _oneOther,
  'sv': _oneOther,
  'nb': _oneOther,
  'fi': _oneOther,
  'el': _oneOther,
  'hu': _oneOther,
  'tr': _oneOther,
  'fr': _french,
  'ru': _eastSlavic,
  'uk': _eastSlavic,
  'pl': _polish,
  'cs': _czech,
  'sk': _czech,
  'ar': _arabic,
  'ja': _other,
  'zh': _other,
  'ko': _other,
  'vi': _other,
  'th': _other,
  'id': _other,
};
