import 'plural.dart';

/// A parsed message: literal text, `{name}` arguments, `{n, number}` and
/// ICU-style `{n, plural, ...}`, `{n, selectordinal, ...}` (both with an
/// optional `offset:`) and `{x, select, ...}` blocks.
class Pattern {
  Pattern._(this._nodes);

  /// Parses [source]. Throws a [FormatException] when it is not well formed.
  factory Pattern.parse(String source) {
    final parser = _Parser(source);
    final nodes = parser.message(null);
    if (parser.pos < source.length) {
      throw FormatException('Unexpected "}"', source, parser.pos);
    }
    return Pattern._(nodes);
  }

  final List<_Node> _nodes;

  /// The names of all arguments the message uses, in any branch.
  late final Set<String> arguments = {..._names(_nodes)};

  /// Whether the message is written without a single visible character:
  /// the empty text, or spaces, tabs and line breaks alone. A message with
  /// an argument or a block is not blank, whatever its cases write.
  late final bool isBlank = _nodes.every(
    (node) => node is _Text && node.text.trim().isEmpty,
  );

  /// Whether the message is the empty text.
  bool get isEmpty => _nodes.isEmpty;

  /// The message with [args] filled in.
  ///
  /// An argument that is missing is written as `{name}`, so a mistake shows
  /// on screen and does not throw while a page is being built.
  ///
  /// [rule] picks the category of a `plural`, [ordinalRule] the one of a
  /// `selectordinal`. Without an [ordinalRule] every position is `other`.
  /// A rule that throws, or names a case the message does not have, gets
  /// the `other` case.
  ///
  /// [formatNumber] writes the number of a `#` and of a `{n, number}`. A
  /// whole number is handed over as an `int`. Without it, and when it
  /// throws, the number is written the way Dart prints it.
  String format(
    Map<String, Object?> args,
    PluralRule rule, {
    PluralRule? ordinalRule,
    String Function(num value)? formatNumber,
  }) {
    final out = StringBuffer();
    final context = _Context(
      rule,
      ordinalRule ?? _alwaysOther,
      formatNumber == null ? _number : (n) => _formatted(n, formatNumber),
    );
    _write(_nodes, args, context, out, null);
    return out.toString();
  }

  /// The `plural` and `selectordinal` blocks of the message that have no
  /// case for a form the language has, one sentence per block:
  /// `plural of {count} has no case for few (2), many (5)`.
  ///
  /// Each of [numbers] is taken through every block the way [format] does
  /// it: an exact case (`=2`) covers its number, otherwise [rule], or
  /// [ordinalRule] for a `selectordinal`, names the category of what is left
  /// after the offset. A category the block has no case for is listed with
  /// the first number that asked for it; that number is written with the
  /// `other` case today. Blocks in any branch are looked at, and two blocks
  /// that give the same sentence are listed once.
  ///
  /// A rule that throws, or answers with something that is not a category,
  /// says nothing about that number.
  List<String> missingCases(
    Iterable<num> numbers,
    PluralRule rule, {
    PluralRule? ordinalRule,
  }) {
    final tried = numbers.toList();
    final context = _Context(rule, ordinalRule ?? _alwaysOther, _number);
    return {..._missing(_nodes, tried, context)}.toList();
  }

  /// The case names of the `select` blocks of the message, by argument and
  /// without `other`, in the order they are written. Blocks in any branch
  /// count, and the cases of two blocks on one argument are put together.
  /// An argument whose blocks have `other` alone is there with no names.
  /// Not modifiable.
  late final Map<String, Set<String>> selectCases = Map.unmodifiable({
    for (final MapEntry(:key, :value) in _selects(_nodes, {}).entries)
      key: Set<String>.unmodifiable(value),
  });

  static Map<String, Set<String>> _selects(
    List<_Node> nodes,
    Map<String, Set<String>> found,
  ) {
    for (final node in nodes) {
      if (node is! _Choice) continue;
      if (node.kind == _Kind.select) {
        found.putIfAbsent(node.name, () => {}).addAll([
          for (final name in node.cases.keys)
            if (name != 'other') name,
        ]);
      }
      for (final branch in node.cases.values) {
        _selects(branch, found);
      }
    }
    return found;
  }

  /// The cases of the `plural` and `selectordinal` blocks of the message
  /// that no number reaches, one sentence per block:
  /// `plural of {count} has the case One that no number reaches`.
  ///
  /// A number is given the exact case that is written as the number is
  /// (`=1`, `=1.5`), then the case of its category (`zero`, `one`, `two`,
  /// `few`, `many`), then `other`. A case with any other name parses and is
  /// never chosen: `One`, `on`, `1` without the `=`, `=01`, `=1.0`. Which
  /// categories the language has is not looked at, so `few` in an English
  /// message is not listed, and a rule that answers with a name of its own
  /// is not known here. Blocks in any branch are looked at, and two blocks
  /// that give the same sentence are listed once. Not modifiable.
  late final List<String> unreachableCases = List.unmodifiable({
    ..._unreachable(_nodes),
  });

  static Iterable<String> _unreachable(List<_Node> nodes) sync* {
    for (final node in nodes) {
      if (node is! _Choice) continue;
      final _Choice(:name, :kind, :cases) = node;
      if (kind != _Kind.select) {
        final dead = [
          for (final selector in cases.keys)
            if (!_reachable(selector)) selector,
        ];
        if (dead.isNotEmpty) {
          final word = kind == _Kind.ordinal ? 'selectordinal' : 'plural';
          yield '$word of {$name} has the case${dead.length == 1 ? '' : 's'} '
              '${dead.join(', ')} that no number reaches';
        }
      }
      for (final branch in cases.values) {
        yield* _unreachable(branch);
      }
    }
  }

  /// Whether some number is given the case [selector] of a plural or a
  /// selectordinal by some rule.
  static bool _reachable(String selector) {
    if (selector == 'other' || _forms.contains(selector)) return true;
    if (!selector.startsWith('=')) return false;
    final written = selector.substring(1);
    final n = num.tryParse(written);
    return n != null && n.isFinite && _number(n) == written;
  }

  /// The forms a rule can name apart from `other`, in the order of CLDR.
  static const _forms = ['zero', 'one', 'two', 'few', 'many'];

  static Iterable<String> _missing(
    List<_Node> nodes,
    List<num> numbers,
    _Context context,
  ) sync* {
    for (final node in nodes) {
      if (node is! _Choice) continue;
      final _Choice(:name, :kind, :cases, :offset) = node;
      if (kind != _Kind.select) {
        final rule = kind == _Kind.ordinal ? context.ordinal : context.cardinal;
        final first = <String, num>{};
        for (final n in numbers) {
          if (cases.containsKey('=${_number(n)}')) continue;
          final rest = n - offset;
          if (!rest.isFinite) continue;
          final form = _category(rule, rest);
          if (form == null || cases.containsKey(form)) continue;
          first.putIfAbsent(form, () => n);
        }
        final gaps = [
          for (final form in _forms)
            if (first.containsKey(form)) '$form (${_number(first[form]!)})',
        ];
        if (gaps.isNotEmpty) {
          final word = kind == _Kind.ordinal ? 'selectordinal' : 'plural';
          yield '$word of {$name} has no case for ${gaps.join(', ')}';
        }
      }
      for (final branch in cases.values) {
        yield* _missing(branch, numbers, context);
      }
    }
  }

  static String _alwaysOther(num n) => 'other';

  /// [n] as [formatNumber] writes it. A message is built while a page is
  /// built, so a formatter that throws costs the formatting of that one
  /// number and nothing else.
  static String _formatted(num n, String Function(num value) formatNumber) {
    try {
      return formatNumber(_isWhole(n) && n is! int ? n.truncate() : n);
    } catch (_) {
      return _number(n);
    }
  }

  /// The category [rule] gives [n], or null when the rule throws. The rule
  /// may be one the app passed in; like a formatter that throws, it costs
  /// its own answer and the message is written with the `other` case.
  static String? _category(PluralRule rule, num n) {
    try {
      return rule(n);
    } catch (_) {
      return null;
    }
  }

  static Iterable<String> _names(List<_Node> nodes) sync* {
    for (final node in nodes) {
      switch (node) {
        case _Arg(:final name) || _Num(:final name):
          yield name;
        case _Choice(:final name, :final cases):
          yield name;
          for (final branch in cases.values) {
            yield* _names(branch);
          }
        case _Text() || _Hash():
          break;
      }
    }
  }

  static void _write(
    List<_Node> nodes,
    Map<String, Object?> args,
    _Context context,
    StringBuffer out,
    num? count,
  ) {
    for (final node in nodes) {
      switch (node) {
        case _Text(:final text):
          out.write(text);
        case _Hash():
          out.write(count == null ? '#' : context.number(count));
        case _Arg(:final name):
          out.write(args.containsKey(name) ? args[name] : '{$name}');
        case _Num(:final name):
          final value = args[name];
          if (value is num) {
            out.write(context.number(value));
          } else {
            // Text is written as it is: the app formatted it already.
            out.write(args.containsKey(name) ? value : '{$name}');
          }
        case _Choice(:final name, :final kind, :final cases, :final offset):
          final value = args[name];
          if (kind == _Kind.select) {
            final branch = cases['$value'] ?? cases['other']!;
            _write(branch, args, context, out, count);
          } else if (value is num) {
            // An exact case looks at the number itself; the category and `#`
            // use what is left after the offset.
            final rest = value - offset;
            final rule = kind == _Kind.ordinal
                ? context.ordinal
                : context.cardinal;
            // A rule has nothing to say about infinity or NaN.
            final branch =
                cases['=${_number(value)}'] ??
                (rest.isFinite ? cases[_category(rule, rest)] : null) ??
                cases['other']!;
            _write(branch, args, context, out, rest);
          } else {
            out.write('{$name}');
          }
      }
    }
  }

  /// Whether [n] can be written without a fraction. A double from 2^53 up
  /// is whole as well, but may be more than an `int` holds, and neither
  /// infinity nor NaN can be truncated. Compiled to JavaScript every whole
  /// number is an `int`, infinity too, so that is asked first.
  static bool _isWhole(num n) =>
      n.isFinite &&
      (n is int || (n.abs() < 9007199254740992 && n == n.truncateToDouble()));

  static String _number(num n) =>
      _isWhole(n) ? n.truncate().toString() : n.toString();
}

/// What a message needs besides its arguments while it is written.
class _Context {
  const _Context(this.cardinal, this.ordinal, this.number);
  final PluralRule cardinal;
  final PluralRule ordinal;
  final String Function(num n) number;
}

sealed class _Node {}

class _Text extends _Node {
  _Text(this.text);
  final String text;
}

class _Arg extends _Node {
  _Arg(this.name);
  final String name;
}

/// `{name, number}`: an argument that is written by the number formatter
/// when it is a number.
class _Num extends _Node {
  _Num(this.name);
  final String name;
}

/// `#` inside a plural or selectordinal: the number the case was chosen for,
/// less its offset.
class _Hash extends _Node {}

/// What a block chooses its case by: how many (`plural`), which position
/// (`selectordinal`) or a text (`select`).
enum _Kind {
  plural,
  ordinal,
  select;

  static _Kind? of(String word) => switch (word) {
    'plural' => plural,
    'selectordinal' => ordinal,
    'select' => select,
    _ => null,
  };
}

class _Choice extends _Node {
  _Choice(this.name, this.cases, {required this.kind, this.offset = 0});
  final String name;
  final _Kind kind;

  /// What a plural or selectordinal takes off the number before it picks a
  /// category.
  final int offset;
  final Map<String, List<_Node>> cases;
}

class _Parser {
  _Parser(this.source);

  final String source;
  int pos = 0;

  Never _fail(String message) => throw FormatException(message, source, pos);

  /// Reads text and blocks up to the `}` that closes the enclosing branch.
  /// [inPlural] is true inside a branch of a plural or selectordinal, where
  /// `#` is the number.
  List<_Node> message(bool? inPlural) {
    final nodes = <_Node>[];
    final text = StringBuffer();
    void flush() {
      if (text.isNotEmpty) {
        nodes.add(_Text(text.toString()));
        text.clear();
      }
    }

    while (pos < source.length) {
      final char = source[pos];
      if (char == "'" && pos + 1 < source.length) {
        final next = source[pos + 1];
        if (next == "'") {
          text.write("'");
          pos += 2;
          continue;
        }
        if (next == '{' || next == '}' || next == '#') {
          // Quoted text runs to the next apostrophe.
          final end = source.indexOf("'", pos + 1);
          if (end < 0) _fail('Quote is not closed');
          text.write(source.substring(pos + 1, end));
          pos = end + 1;
          continue;
        }
      }
      if (char == '}') break;
      if (char == '{') {
        flush();
        pos++;
        nodes.add(_block());
      } else if (char == '#' && inPlural == true) {
        flush();
        nodes.add(_Hash());
        pos++;
      } else {
        text.write(char);
        pos++;
      }
    }
    flush();
    return nodes;
  }

  /// Reads what follows a `{`, up to and including its `}`.
  _Node _block() {
    final name = _until(',}').trim();
    if (!RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$').hasMatch(name)) {
      _fail('"$name" is not an argument name');
    }
    if (_take() == '}') return _Arg(name);

    final word = _until(',}').trim();
    if (word == 'number') {
      if (_take() == '}') return _Num(name);
      _fail('"number" takes no style: "{$name, number}" is the whole block');
    }
    final kind = _Kind.of(word);
    if (kind == null) {
      _fail(
        'Unknown type "$word" '
        '(number, plural, selectordinal and select are supported)',
      );
    }
    if (_take() == '}') _fail('"$word" needs its cases');

    final counts = kind != _Kind.select;
    final offset = counts ? _offset() : 0;
    final cases = <String, List<_Node>>{};
    while (true) {
      final selector = _until('{}').trim();
      if (_take() == '}') {
        if (selector.isNotEmpty) _fail('Case "$selector" has no text');
        break;
      }
      if (selector.isEmpty) _fail('A case needs a name before "{"');
      if (cases.containsKey(selector)) _fail('Case "$selector" appears twice');
      cases[selector] = message(counts);
      if (pos >= source.length) _fail('Case "$selector" is not closed');
      pos++;
    }
    if (!cases.containsKey('other')) _fail('"$word" needs an "other" case');
    return _Choice(name, cases, kind: kind, offset: offset);
  }

  /// Reads an optional `offset:n` at the start of the cases of a plural or
  /// selectordinal.
  int _offset() {
    const marker = 'offset:';
    var at = pos;
    while (at < source.length && source[at].trim().isEmpty) {
      at++;
    }
    if (!source.startsWith(marker, at)) return 0;
    pos = at + marker.length;
    final digits = RegExp(r'\s*(\d+)(?=[\s{}]|$)').matchAsPrefix(source, pos);
    if (digits == null) _fail('"offset:" needs a whole number');
    pos = digits.end;
    return int.parse(digits.group(1)!);
  }

  /// Reads up to (not including) the first of [stops].
  String _until(String stops) {
    final start = pos;
    while (pos < source.length && !stops.contains(source[pos])) {
      pos++;
    }
    if (pos >= source.length) _fail('"{" is not closed');
    return source.substring(start, pos);
  }

  String _take() => source[pos++];
}
