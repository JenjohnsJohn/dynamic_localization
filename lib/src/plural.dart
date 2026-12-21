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
/// The rules follow the CLDR ordinal rules for English, French, Hungarian,
/// Italian, Swedish, Ukrainian and Vietnamese. Every other language, and
/// every number that is not a whole number of at least zero, is `other`:
/// most languages write all positions the same way (`1.`, `2.`), so a
/// message with only an `other` case is right for them.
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

final _ordinalRules = <String, PluralRule>{
  'en': _position((i) {
    if (i % 10 == 1 && i % 100 != 11) return 'one';
    if (i % 10 == 2 && i % 100 != 12) return 'two';
    if (i % 10 == 3 && i % 100 != 13) return 'few';
    return 'other';
  }),
  'fr': _position((i) => i == 1 ? 'one' : 'other'),
  'vi': _position((i) => i == 1 ? 'one' : 'other'),
  'hu': _position((i) => i == 1 || i == 5 ? 'one' : 'other'),
  'it': _position(
    (i) => i == 8 || i == 11 || i == 80 || i == 800 ? 'many' : 'other',
  ),
  'sv': _position((i) {
    final ones = i % 10;
    final tens = i % 100;
    return (ones == 1 || ones == 2) && tens != 11 && tens != 12
        ? 'one'
        : 'other';
  }),
  'uk': _position((i) => i % 10 == 3 && i % 100 != 13 ? 'few' : 'other'),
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
