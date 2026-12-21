import 'dart:async';

import 'pattern.dart';
import 'plural.dart';

/// What [Localizer.update] did with the messages it was given.
class UpdateReport {
  const UpdateReport({
    required this.applied,
    required this.rejected,
    this.version,
  });

  /// Keys whose message was replaced or added.
  final List<String> applied;

  /// Keys that were left as they were, with the reason.
  final Map<String, String> rejected;

  /// The version that was recorded for the locale, or null when the update
  /// came without one or a rejection kept it from being recorded.
  final String? version;

  bool get hasRejections => rejected.isNotEmpty;

  @override
  String toString() =>
      'UpdateReport(applied: ${applied.length}, rejected: $rejected'
      '${version == null ? '' : ', version: $version'})';
}

/// Looks up messages for a locale and lets them be replaced at runtime.
///
/// Messages come as maps, one per locale, usually decoded from JSON. Nested
/// maps become dotted keys: `{"cart": {"total": "Total"}}` is `cart.total`.
class Localizer {
  /// [messages] maps a locale (`en`, `de-AT`) to its messages. They are the
  /// ones shipped with the app, so a message that cannot be parsed throws a
  /// [FormatException] here, with its locale and key.
  ///
  /// [fallbackLocale] is the locale every key exists in. It is also the
  /// reference that updates are checked against.
  ///
  /// [versions] says which version of its messages each locale starts with,
  /// for example the one the shipped files were exported at. See [versionOf].
  Localizer({
    required String locale,
    String fallbackLocale = 'en',
    Map<String, Map<String, Object?>> messages = const {},
    Map<String, PluralRule> pluralRules = const {},
    Map<String, PluralRule> ordinalRules = const {},
    Map<String, String> versions = const {},
    this.onMissing,
  }) : _locale = _normalise(locale),
       fallbackLocale = _normalise(fallbackLocale),
       _pluralRules = {
         for (final MapEntry(:key, :value) in pluralRules.entries)
           key.toLowerCase(): value,
       },
       _ordinalRules = {
         for (final MapEntry(:key, :value) in ordinalRules.entries)
           key.toLowerCase(): value,
       } {
    messages.forEach((locale, tree) {
      final table = _messages.putIfAbsent(_normalise(locale), () => {});
      _flatten(tree).forEach((key, source) {
        try {
          table[key] = Pattern.parse(source);
        } on FormatException catch (error) {
          throw FormatException('$locale/$key: ${error.message}', source);
        }
      });
    });
    versions.forEach((locale, version) {
      if (version.trim().isEmpty) {
        throw ArgumentError.value(version, 'versions', 'Empty for $locale');
      }
      _versions[_normalise(locale)] = version;
    });
  }

  final String fallbackLocale;

  /// Called when a key is in neither the locale nor the fallback locale.
  final void Function(String key, String locale)? onMissing;

  final Map<String, PluralRule> _pluralRules;
  final Map<String, PluralRule> _ordinalRules;
  final Map<String, Map<String, Pattern>> _messages = {};
  final Map<String, String> _versions = {};
  final StreamController<void> _changes = StreamController.broadcast();
  String _locale;

  /// The locale messages are looked up in first, lower-cased (`de-at`).
  String get locale => _locale;

  set locale(String value) {
    final next = _normalise(value);
    if (next == _locale) return;
    _locale = next;
    _changes.add(null);
  }

  /// Fires after the locale changed or an update replaced a message, so the
  /// user interface knows when to rebuild.
  Stream<void> get changes => _changes.stream;

  /// The message for [key] with [args] filled in.
  ///
  /// Looked up in the locale, then in its parents (`de-AT`, then `de`), then
  /// in the fallback locale. A key that is nowhere is returned as it is.
  String t(String key, {Map<String, Object?> args = const {}}) {
    for (final locale in _chain(_locale)) {
      final pattern = _messages[locale]?[key];
      if (pattern != null) {
        return pattern.format(
          args,
          _ruleFor(locale),
          ordinalRule: _ordinalRuleFor(locale),
        );
      }
    }
    onMissing?.call(key, _locale);
    return key;
  }

  /// Whether [key] has a message in the current locale or a fallback.
  bool has(String key) => _chain(
    _locale,
  ).any((locale) => _messages[locale]?.containsKey(key) ?? false);

  /// The version of the messages of exactly [locale], or null when none was
  /// given. `de-AT` and `de` are separate downloads and have separate
  /// versions; nothing is inherited.
  ///
  /// A version is whatever the server calls its state: a number, a
  /// timestamp, an ETag. It is stored and handed back, never compared.
  String? versionOf(String locale) => _versions[_normalise(locale)];

  /// Every locale that has a version, with it. Send this to the server to
  /// get back only what changed. Not modifiable.
  Map<String, String> get versions => Map.unmodifiable(_versions);

  /// Replaces or adds messages of [locale], for example after a download.
  ///
  /// Each message is checked on its own and the others still apply:
  /// a message that cannot be parsed is rejected, and so is one that uses
  /// different arguments than the same key in the fallback locale, because
  /// the calling code passes exactly those. A rejected key keeps its old text.
  ///
  /// [version] is what the server calls the state these messages bring the
  /// locale to. It is recorded only when nothing was rejected: with a
  /// rejection the locale is not at that version, and the next request
  /// should still ask from the old one. An update without messages records
  /// it too ("nothing changed up to here"). An empty version is ignored.
  UpdateReport update(
    String locale,
    Map<String, Object?> messages, {
    String? version,
  }) {
    final target = _normalise(locale);
    final reference = _messages[fallbackLocale] ?? const {};
    final applied = <String>[];
    final rejected = <String, String>{};

    final Map<String, String> flat;
    try {
      flat = _flatten(messages);
    } on FormatException catch (error) {
      return UpdateReport(applied: const [], rejected: {'*': error.message});
    }

    final accepted = <String, Pattern>{};
    flat.forEach((key, source) {
      final Pattern pattern;
      try {
        pattern = Pattern.parse(source);
      } on FormatException catch (error) {
        rejected[key] = error.message;
        return;
      }
      final expected = reference[key]?.arguments;
      if (expected != null &&
          target != fallbackLocale &&
          !_sameSet(expected, pattern.arguments)) {
        rejected[key] =
            'Arguments ${_list(pattern.arguments)} differ from '
            '${_list(expected)} in $fallbackLocale';
        return;
      }
      accepted[key] = pattern;
      applied.add(key);
    });

    if (accepted.isNotEmpty) {
      _messages.putIfAbsent(target, () => {}).addAll(accepted);
      _changes.add(null);
    }
    String? recorded;
    if (version != null && version.trim().isNotEmpty && rejected.isEmpty) {
      _versions[target] = recorded = version;
    }
    return UpdateReport(
      applied: applied,
      rejected: rejected,
      version: recorded,
    );
  }

  /// Keys of the fallback locale that [locale] and its parents do not have.
  Set<String> missingKeys(String locale) {
    final chain = _chain(_normalise(locale), withFallback: false);
    return {
      for (final key in (_messages[fallbackLocale] ?? const {}).keys)
        if (!chain.any((l) => _messages[l]?.containsKey(key) ?? false)) key,
    };
  }

  /// Closes [changes].
  Future<void> dispose() => _changes.close();

  PluralRule _ruleFor(String locale) {
    final language = locale.split('-').first;
    return _pluralRules[locale] ??
        _pluralRules[language] ??
        pluralRuleFor(language);
  }

  PluralRule _ordinalRuleFor(String locale) {
    final language = locale.split('-').first;
    return _ordinalRules[locale] ??
        _ordinalRules[language] ??
        ordinalRuleFor(language);
  }

  /// `de-at` gives `de-at`, `de` and, unless switched off, the fallback.
  List<String> _chain(String locale, {bool withFallback = true}) {
    final chain = <String>[];
    var tag = locale;
    while (true) {
      chain.add(tag);
      final cut = tag.lastIndexOf('-');
      if (cut < 0) break;
      tag = tag.substring(0, cut);
    }
    if (withFallback && !chain.contains(fallbackLocale)) {
      chain.add(fallbackLocale);
    }
    return chain;
  }

  static String _normalise(String locale) =>
      locale.trim().replaceAll('_', '-').toLowerCase();

  static bool _sameSet(Set<String> a, Set<String> b) =>
      a.length == b.length && a.containsAll(b);

  static String _list(Set<String> names) =>
      '{${(names.toList()..sort()).join(', ')}}';

  static Map<String, String> _flatten(
    Map<String, Object?> tree, [
    String prefix = '',
  ]) {
    final flat = <String, String>{};
    tree.forEach((name, value) {
      final key = '$prefix$name';
      if (value is String) {
        flat[key] = value;
      } else if (value is Map) {
        flat.addAll(_flatten(value.cast<String, Object?>(), '$key.'));
      } else {
        throw FormatException('"$key" is neither text nor a group of messages');
      }
    });
    return flat;
  }
}
