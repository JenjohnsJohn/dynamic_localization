import 'cardinal_rules.dart';
import 'plural.dart';

/// The categories a condition can be given for, in the order they are tried.
const _categories = ['zero', 'one', 'two', 'few', 'many'];

/// Builds a rule from conditions written the way CLDR writes them, such as
/// `n % 10 = 1 and n % 100 != 11`.
///
/// [conditions] maps a category (`zero`, `one`, `two`, `few`, `many`) to its
/// condition. The categories are tried in that order and the first one whose
/// condition holds is returned; a number that fits none is `other`. An
/// `other` entry may be there, as it is in the CLDR files, but it must not
/// have a condition.
///
/// ```dart
/// final polish = pluralRuleFromCldr({
///   'one': 'i = 1 and v = 0',
///   'few': 'v = 0 and i % 10 = 2..4 and i % 100 != 12..14',
///   'many': 'v = 0 and i != 1 and i % 10 = 0..1 or '
///       'v = 0 and i % 10 = 5..9 or v = 0 and i % 100 = 12..14',
/// });
/// ```
///
/// A condition is made of relations joined by `and` and `or`; `and` binds
/// more tightly and there are no brackets. A relation compares an operand,
/// or its remainder (`n % 100`), with a list of whole numbers and ranges:
/// `= 1`, `!= 11`, `= 2..4,22..24`. A range holds whole numbers only, so
/// `n = 2..4` is not true for 2.5. The samples CLDR writes behind a
/// condition (everything from the first `@`) are ignored, so a line can be
/// copied from `plurals.xml` or `ordinals.xml` as it is.
///
/// The operands are those of CLDR: `n` is the number without its sign, `i`
/// its whole part, `v` the count of digits after the decimal point and `f`
/// those digits as a number. A fraction is read the way Dart prints it, so
/// `w` is the same as `v` and `t` the same as `f` (there are no zeros at
/// the end), and `c` and `e`, the exponent of a compact number, are
/// always 0.
///
/// The older words of the rule syntax (`is`, `in`, `within`, `not`, `mod`)
/// are not read; the CLDR files have not used them for years.
///
/// Throws a [FormatException] for a category that does not exist, a
/// category without a condition, or a condition that cannot be read. The
/// rule itself never throws.
PluralRule pluralRuleFromCldr(Map<String, String> conditions) {
  final tests = <(String, _Test)>[];
  for (final category in conditions.keys) {
    if (category != 'other' && !_categories.contains(category)) {
      throw FormatException(
        'Unknown plural category "$category"; the categories are '
        '${_categories.join(', ')} and other',
      );
    }
  }
  if (conditions['other'] case final other?) {
    if (_withoutSamples(other).isNotEmpty) {
      throw FormatException(
        '"other" takes every number that is left and cannot have a condition',
        other,
      );
    }
  }
  for (final category in _categories) {
    final text = conditions[category];
    if (text == null) continue;
    final condition = _withoutSamples(text);
    if (condition.isEmpty) {
      throw FormatException('The category "$category" has no condition', text);
    }
    tests.add((category, _Parser(condition).parse()));
  }
  return (n) {
    final number = _Number(n);
    for (final (category, test) in tests) {
      if (test(number)) return category;
    }
    return 'other';
  };
}

String _withoutSamples(String text) {
  final at = text.indexOf('@');
  return (at < 0 ? text : text.substring(0, at)).trim();
}

typedef _Test = bool Function(_Number number);
typedef _Value = num Function(_Number number);

/// A number with the operands of CLDR.
final class _Number {
  _Number(num number) : n = number.abs(), operands = Operands.of(number);

  final num n;
  final Operands operands;
}

const _operands = <String, _Value>{
  'n': _n,
  'i': _i,
  'v': _v,
  'w': _v,
  'f': _f,
  't': _f,
  'c': _zero,
  'e': _zero,
};

num _n(_Number number) => number.n;
num _i(_Number number) => number.operands.i;
num _v(_Number number) => number.operands.v;
num _f(_Number number) => number.operands.f;
num _zero(_Number number) => 0;

/// Reads one condition: relations joined by `and`, those joined by `or`.
final class _Parser {
  _Parser(this.source) : _tokens = _tokenize(source);

  static final _token = RegExp(r'\s*(?:([a-z]+)|(\d+)|(\.\.|!=|=|%|,))');

  final String source;
  final List<String> _tokens;
  var _next = 0;

  static List<String> _tokenize(String source) {
    final tokens = <String>[];
    var at = 0;
    while (at < source.length) {
      final match = _token.matchAsPrefix(source, at);
      if (match == null) {
        if (source.substring(at).trim().isEmpty) break;
        throw FormatException('Cannot read the condition', source, at);
      }
      tokens.add(match[1] ?? match[2] ?? match[3]!);
      at = match.end;
    }
    return tokens;
  }

  String? get _peek => _next < _tokens.length ? _tokens[_next] : null;

  Never _fail(String message) =>
      throw FormatException('$message in the condition', source);

  _Test parse() {
    final test = _or();
    if (_peek != null) _fail('Unexpected "$_peek"');
    return test;
  }

  _Test _or() {
    final parts = [_and()];
    while (_peek == 'or') {
      _next++;
      parts.add(_and());
    }
    if (parts.length == 1) return parts.single;
    return (number) => parts.any((part) => part(number));
  }

  _Test _and() {
    final parts = [_relation()];
    while (_peek == 'and') {
      _next++;
      parts.add(_relation());
    }
    if (parts.length == 1) return parts.single;
    return (number) => parts.every((part) => part(number));
  }

  _Test _relation() {
    final name = _peek;
    final operand = _operands[name];
    if (operand == null) {
      _fail(
        name == null
            ? 'An operand (n, i, v, w, f, t, c or e) is missing'
            : 'Unknown operand "$name"',
      );
    }
    _next++;
    var value = operand;
    if (_peek == '%') {
      _next++;
      final divisor = _number();
      if (divisor == 0) _fail('A remainder of 0 cannot be taken');
      value = (number) => operand(number) % divisor;
    }
    final relation = _peek;
    if (relation != '=' && relation != '!=') {
      _fail(
        relation == null
            ? '"=" or "!=" is missing'
            : 'Expected "=" or "!=", found "$relation"',
      );
    }
    _next++;
    final ranges = [_range()];
    while (_peek == ',') {
      _next++;
      ranges.add(_range());
    }
    bool within(_Number number) {
      final x = value(number);
      return ranges.any(((int, int) range) => range.$1 <= x && x <= range.$2) &&
          x == x.truncate();
    }

    return relation == '=' ? within : (number) => !within(number);
  }

  (int, int) _range() {
    final from = _number();
    if (_peek != '..') return (from, from);
    _next++;
    final to = _number();
    if (to < from) _fail('The range $from..$to runs backwards');
    return (from, to);
  }

  int _number() {
    final token = _peek;
    final value = token == null ? null : int.tryParse(token);
    if (value == null) {
      _fail(
        token == null
            ? 'A number is missing'
            : 'Expected a number, found "$token"',
      );
    }
    _next++;
    return value;
  }
}
