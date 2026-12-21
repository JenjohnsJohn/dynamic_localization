import 'plural.dart';

/// A parsed message: literal text, `{name}` arguments and ICU-style
/// `{n, plural, ...}`, `{n, selectordinal, ...}` (both with an optional
/// `offset:`) and `{x, select, ...}` blocks.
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

  /// The message with [args] filled in.
  ///
  /// An argument that is missing is written as `{name}`, so a mistake shows
  /// on screen and does not throw while a page is being built.
  ///
  /// [rule] picks the category of a `plural`, [ordinalRule] the one of a
  /// `selectordinal`. Without an [ordinalRule] every position is `other`.
  String format(
    Map<String, Object?> args,
    PluralRule rule, {
    PluralRule? ordinalRule,
  }) {
    final out = StringBuffer();
    _write(_nodes, args, (rule, ordinalRule ?? _alwaysOther), out, null);
    return out.toString();
  }

  static String _alwaysOther(num n) => 'other';

  static Iterable<String> _names(List<_Node> nodes) sync* {
    for (final node in nodes) {
      switch (node) {
        case _Arg(:final name):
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
    (PluralRule cardinal, PluralRule ordinal) rules,
    StringBuffer out,
    num? count,
  ) {
    for (final node in nodes) {
      switch (node) {
        case _Text(:final text):
          out.write(text);
        case _Hash():
          out.write(count == null ? '#' : _number(count));
        case _Arg(:final name):
          out.write(args.containsKey(name) ? args[name] : '{$name}');
        case _Choice(:final name, :final kind, :final cases, :final offset):
          final value = args[name];
          if (kind == _Kind.select) {
            final branch = cases['$value'] ?? cases['other']!;
            _write(branch, args, rules, out, count);
          } else if (value is num) {
            // An exact case looks at the number itself; the category and `#`
            // use what is left after the offset.
            final rest = value - offset;
            final rule = kind == _Kind.ordinal ? rules.$2 : rules.$1;
            final branch =
                cases['=${_number(value)}'] ??
                cases[rule(rest)] ??
                cases['other']!;
            _write(branch, args, rules, out, rest);
          } else {
            out.write('{$name}');
          }
      }
    }
  }

  static String _number(num n) =>
      n == n.truncate() ? n.truncate().toString() : n.toString();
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
    final kind = _Kind.of(word);
    if (kind == null) {
      _fail(
        'Unknown type "$word" (plural, selectordinal and select are supported)',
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
