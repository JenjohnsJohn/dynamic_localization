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
