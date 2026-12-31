import 'dart:async';

import 'pattern.dart';
import 'plural.dart';
import 'store.dart';

/// What [Localizer.update] did with the messages it was given.
class UpdateReport {
  const UpdateReport({
    required this.applied,
    required this.rejected,
    this.removed = const [],
    this.version,
    this.saveError,
  });

  /// Keys whose message was replaced or added.
  final List<String> applied;

  /// Keys of `update(removed: ...)` that an earlier update had brought and
  /// that this one took back. Empty for an update that removed nothing.
  final List<String> removed;

  /// Keys that were left as they were, with the reason.
  final Map<String, String> rejected;

  /// The version that was recorded for the locale, or null when the update
  /// came without one or a rejection kept it from being recorded.
  final String? version;

  /// What the store threw when this update was saved, or null when it was
  /// saved or there is no store. The update is applied in memory either way;
  /// the next update that saves writes the whole state again.
  final Object? saveError;

  bool get hasRejections => rejected.isNotEmpty;

  @override
  String toString() =>
      'UpdateReport(applied: ${applied.length}, rejected: $rejected'
      '${removed.isEmpty ? '' : ', removed: $removed'}'
      '${version == null ? '' : ', version: $version'}'
      '${saveError == null ? '' : ', saveError: $saveError'})';
}

/// What a [Localizer] did with the saved updates when it was created.
class RestoreReport {
  const RestoreReport({
    this.locales = const {},
    this.error,
    this.discarded = const [],
    this.discardedBuild,
  });

  /// One report per saved locale: the keys that are in use again, the keys
  /// that no longer pass the checks, and the version that was taken over.
  final Map<String, UpdateReport> locales;

  /// What the store threw when it was read, or null. With an error nothing
  /// was restored and the `Localizer` runs on the shipped messages.
  final Object? error;

  /// The locales whose saved updates were left out because another build of
  /// the app saved them. See `Localizer(build: ...)`. Empty otherwise.
  final List<String> discarded;

  /// The build that saved what was left out, or null when it was saved
  /// without one.
  final String? discardedBuild;

  /// Whether the store could not be read or a saved message was skipped.
  /// Updates left out because of the build are not a problem.
  bool get hasProblems =>
      error != null || locales.values.any((report) => report.hasRejections);

  @override
  String toString() {
    final left = discarded.isEmpty
        ? ''
        : ', discarded: $discarded'
              '${discardedBuild == null ? '' : ' of build $discardedBuild'}';
    return 'RestoreReport(locales: $locales$left'
        '${error == null ? '' : ', error: $error'})';
  }
}

/// What [Localizer.revert] took back.
class RevertReport {
  const RevertReport({required this.reverted, this.version, this.saveError});

  /// Keys that show the shipped message again, or no message of their own
  /// when an update had added them.
  final List<String> reverted;

  /// The version an update had recorded for the locale and that was dropped,
  /// or null when none was dropped. Only a revert of the whole locale drops
  /// it.
  final String? version;

  /// What the store threw when the new state was saved, or null. As with an
  /// update, the revert holds in memory either way.
  final Object? saveError;

  @override
  String toString() =>
      'RevertReport(reverted: $reverted'
      '${version == null ? '' : ', version: $version'}'
      '${saveError == null ? '' : ', saveError: $saveError'})';
}

/// Where the text of a key comes from. See [Localizer.originOf].
class MessageOrigin {
  const MessageOrigin({
    required this.locale,
    required this.fallback,
    required this.updated,
  });

  /// The locale the message is in, written like [Localizer.locale]. For a
  /// reader of `de-at` this is `de-at`, a parent (`de`) or the fallback
  /// locale.
  final String locale;

  /// Whether the text is there only because of the fallback locale: neither
  /// the reader's locale nor one of its parents has the key. False for a
  /// reader whose locale is the fallback locale or a child of it.
  final bool fallback;

  /// Whether an update brought this text (also one a store gave back at the
  /// start), as opposed to the messages the app was built with. An update
  /// that brought the same words as the shipped message counts as well;
  /// `revert` makes it false again.
  final bool updated;

  @override
  bool operator ==(Object other) =>
      other is MessageOrigin &&
      other.locale == locale &&
      other.fallback == fallback &&
      other.updated == updated;

  @override
  int get hashCode => Object.hash(locale, fallback, updated);

  @override
  String toString() =>
      'MessageOrigin($locale'
      '${fallback ? ', fallback' : ''}'
      '${updated ? ', updated' : ''})';
}

/// One of the seven questions [Localizer.check] asks about the messages of a
/// locale. Each has a method of its own on [Localizer] that says what
/// counts.
enum Check {
  /// A key of the fallback locale without a message:
  /// [Localizer.missingKeys].
  missingKey,

  /// A key the fallback locale does not have: [Localizer.extraKeys].
  extraKey,

  /// Other arguments than in the fallback locale:
  /// [Localizer.differingArguments].
  differingArguments,

  /// A plural form of the language without a case:
  /// [Localizer.missingPluralCases].
  missingPluralCase,

  /// A plural case that no number reaches:
  /// [Localizer.unreachablePluralCases].
  unreachablePluralCase,

  /// A `select` case the fallback locale does not have:
  /// [Localizer.unknownSelectCases].
  unknownSelectCase,

  /// A message without a text where the fallback locale has one:
  /// [Localizer.emptyMessages].
  emptyMessage,
}

/// One thing [Localizer.check] found: a key of a locale and what is wrong
/// with it.
class Finding {
  const Finding({
    required this.locale,
    required this.key,
    required this.check,
    required this.sentence,
  });

  /// The locale the finding is about, written like [Localizer.locale].
  final String locale;

  /// The dotted key of the message.
  final String key;

  /// The question that found it.
  final Check check;

  /// What is wrong, as the method of the check words it:
  /// `plural of {count} has no case for few (2), many (0)`. For a missing
  /// and an extra key, which have no sentence there, it says which locale
  /// has or lacks the key.
  final String sentence;

  @override
  bool operator ==(Object other) =>
      other is Finding &&
      other.locale == locale &&
      other.key == key &&
      other.check == check &&
      other.sentence == sentence;

  @override
  int get hashCode => Object.hash(locale, key, check, sentence);

  /// `de/greeting: Arguments {nmae} differ from {name} in en`
  @override
  String toString() => '$locale/$key: $sentence';
}

/// What [Localizer.check] found in the messages of every locale.
class CheckReport {
  CheckReport(List<Finding> findings, List<String> locales)
    : findings = List.unmodifiable(findings),
      locales = List.unmodifiable(locales);

  /// Every finding: locale by locale in alphabetical order, within a locale
  /// in the order of [Check], within a check in the order of its method.
  /// Not modifiable.
  final List<Finding> findings;

  /// The locales that were looked at, in alphabetical order. A locale
  /// without a message is not among them and has no findings.
  final List<String> locales;

  /// Whether nothing was found.
  bool get isClean => findings.isEmpty;

  /// The findings of one check.
  List<Finding> of(Check check) => [
    for (final finding in findings)
      if (finding.check == check) finding,
  ];

  /// The findings of one locale, however it is written (`de_AT`).
  List<Finding> forLocale(String locale) {
    final target = Localizer._normalise(locale);
    return [
      for (final finding in findings)
        if (finding.locale == target) finding,
    ];
  }

  /// A line with the count and the locales, then a line for each finding,
  /// for the message of a failed test.
  @override
  String toString() {
    final where = locales.isEmpty ? 'no locale' : locales.join(', ');
    if (findings.isEmpty) return 'Nothing found in $where';
    final count = findings.length == 1
        ? '1 finding'
        : '${findings.length} findings';
    return ['$count in $where', ...findings].join('\n');
  }
}

/// Writes [value] for a reader of [locale], for example with the
/// `NumberFormat` of package `intl`. See `Localizer(formatNumber: ...)`.
///
/// [locale] is lower-cased with `-` between its parts, as in
/// [Localizer.locale]: `de-at`.
typedef NumberFormatter = String Function(num value, String locale);

/// Looks up messages for a locale and lets them be replaced at runtime.
///
/// Messages come as maps, one per locale, usually decoded from JSON. Nested
/// maps become dotted keys: `{"cart": {"total": "Total"}}` is `cart.total`.
class Localizer {
  /// [messages] maps a locale (`en`, `de-AT`) to its messages. They are the
  /// ones shipped with the app, so a message that cannot be parsed throws a
  /// [FormatException] here, with its locale and key.
  /// So does a key that two entries of one map lead to, a name with a dot
  /// and a group: `{"cart.total": ..., "cart": {"total": ...}}`.
  ///
  /// [fallbackLocale] is the locale every key exists in. It is also the
  /// reference that updates are checked against.
  ///
  /// [versions] says which version of its messages each locale starts with,
  /// for example the one the shipped files were exported at. See [versionOf].
  ///
  /// [store] keeps applied updates and their versions across a restart. What
  /// it has saved is applied here, over [messages], with the checks of
  /// [update]: a saved message that no longer passes is skipped, and nothing
  /// the store holds or throws makes the constructor throw. [restored] says
  /// what happened. A saved version replaces the one in [versions].
  ///
  /// [build] names the build of the app, for example its build number. With
  /// it, saved updates are only applied when the same build saved them.
  /// Updates of another build, or saved without one, are left out: the app
  /// starts with the messages and versions it ships, [restored] lists the
  /// locales in `discarded`, and the next request asks the server from the
  /// shipped version. The store is not written here; the next update or
  /// revert that saves replaces what was left out. The build is compared as
  /// text and never ordered, so going back to an older build starts clean
  /// as well.
  ///
  /// [formatNumber] writes the numbers of messages: the `#` of a `plural`
  /// or `selectordinal` and an argument written as `{n, number}`. The
  /// package has no number formats of its own, so without it such a number
  /// is written the way Dart prints it (`1234567`). A plain `{n}` is never
  /// formatted: it may be an order number or a year. See [t] for the locale
  /// it is called with. When it throws, that one number is written the way
  /// Dart prints it.
  Localizer({
    required String locale,
    String fallbackLocale = 'en',
    Map<String, Map<String, Object?>> messages = const {},
    Map<String, PluralRule> pluralRules = const {},
    Map<String, PluralRule> ordinalRules = const {},
    Map<String, String> versions = const {},
    UpdateStore? store,
    String? build,
    this.onMissing,
    this.formatNumber,
  }) : _store = store,
       _build = build,
       _locale = _normalise(locale),
       fallbackLocale = _normalise(fallbackLocale),
       _pluralRules = {
         for (final MapEntry(:key, :value) in pluralRules.entries)
           key.toLowerCase(): value,
       },
       _ordinalRules = {
         for (final MapEntry(:key, :value) in ordinalRules.entries)
           key.toLowerCase(): value,
       } {
    if (build != null && build.trim().isEmpty) {
      throw ArgumentError.value(build, 'build', 'Empty');
    }
    messages.forEach((locale, tree) {
      final table = _messages.putIfAbsent(_normalise(locale), () => {});
      final twice = <String>{};
      final flat = _flatten(tree, twice: twice);
      if (twice.isNotEmpty) {
        final key = (twice.toList()..sort()).first;
        throw FormatException('$locale/$key: $_twice');
      }
      flat.forEach((key, source) {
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
    _messages.forEach((locale, table) => _shipped[locale] = {...table});
    _shippedVersions.addAll(_versions);
    _restored = _restore();
  }

  final String fallbackLocale;

  /// Called when a key is in neither the locale nor the fallback locale.
  final void Function(String key, String locale)? onMissing;

  /// Writes the number of a `#` and of a `{n, number}`, or null when
  /// numbers are written the way Dart prints them.
  final NumberFormatter? formatNumber;

  final Map<String, PluralRule> _pluralRules;
  final Map<String, PluralRule> _ordinalRules;
  final Map<String, Map<String, Pattern>> _messages = {};
  final Map<String, String> _versions = {};
  final Map<String, Map<String, Pattern>> _shipped = {};
  final Map<String, String> _shippedVersions = {};
  final UpdateStore? _store;
  final String? _build;
  final Map<String, Map<String, String>> _applied = {};
  final Map<String, String> _appliedVersions = {};
  late final RestoreReport _restored;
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
  ///
  /// Never throws, also when a function the app passed in does: a plural
  /// rule that throws gives the `other` case, a `formatNumber` that throws
  /// the number as Dart prints it, and what `onMissing` throws is dropped.
  ///
  /// Plural forms follow the locale the message was found in. Numbers are
  /// written by `formatNumber` for the current locale when the message is
  /// its own or one of its parents' (`de-CH` reading a `de` text gets Swiss
  /// digits), and for the fallback locale when the text comes from there:
  /// an English sentence gets an English number.
  String t(String key, {Map<String, Object?> args = const {}}) {
    final format = formatNumber;
    final found = _find(key);
    if (found != null) {
      final (locale, pattern, fallback: fallback) = found;
      final reader = fallback ? locale : _locale;
      return pattern.format(
        args,
        _ruleFor(locale),
        ordinalRule: _ordinalRuleFor(locale),
        formatNumber: format == null ? null : (n) => format(n, reader),
      );
    }
    try {
      onMissing?.call(key, _locale);
    } catch (_) {
      // The report is lost; the key is still what the page shows.
    }
    return key;
  }

  /// The message [t] uses for [key] and the locale it is in, or null.
  /// `fallback` says that neither the locale nor a parent had the key.
  (String, Pattern, {bool fallback})? _find(String key) {
    final own = _chain(_locale, withFallback: false);
    for (final locale in _chain(_locale)) {
      final pattern = _messages[locale]?[key];
      if (pattern != null) {
        return (locale, pattern, fallback: !own.contains(locale));
      }
    }
    return null;
  }

  /// Where the text that [t] shows for [key] comes from, or null when the
  /// key has no message and `t` returns the key itself.
  ///
  /// For a screen that helps translators and testers ("why is this line
  /// English?"), and for the page itself: a text from the fallback locale
  /// is in another language than the rest, which a screen reader should be
  /// told (`Semantics(attributedLabel: ...)` with a `LocaleStringAttribute`
  /// in Flutter).
  ///
  /// Follows the current [locale] and the messages that are there now, so
  /// the answer can change after an update, a revert or a new locale. It
  /// calls nothing the app passed in, `onMissing` included, and never
  /// throws.
  MessageOrigin? originOf(String key) {
    final found = _find(key);
    if (found == null) return null;
    final (locale, _, fallback: fallback) = found;
    return MessageOrigin(
      locale: locale,
      fallback: fallback,
      updated: _applied[locale]?.containsKey(key) ?? false,
    );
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

  /// What happened to the saved updates when this `Localizer` was created.
  /// Empty without a store and when nothing was saved.
  RestoreReport get restored => _restored;

  /// Replaces or adds messages of [locale], for example after a download.
  ///
  /// Each message is checked on its own and the others still apply:
  /// a message that cannot be parsed is rejected, and so is one that uses
  /// different arguments than the same key in the fallback locale, because
  /// the calling code passes exactly those. A key that two entries of
  /// [messages] lead to (`"cart.total"` and `"total"` inside `"cart"`) is
  /// rejected as well, whatever the two texts are. A rejected key keeps its
  /// old text.
  ///
  /// [version] is what the server calls the state these messages bring the
  /// locale to. It is recorded only when nothing was rejected: with a
  /// rejection the locale is not at that version, and the next request
  /// should still ask from the old one. An update without messages records
  /// it too ("nothing changed up to here"). An empty version is ignored.
  ///
  /// [removed] names the keys (dotted, `promo.banner`) that the server no
  /// longer has for the locale, so a download of "what changed" can also
  /// say what went away. Only what updates brought is taken back: a key an
  /// update had added has no message in the locale afterwards, and a key
  /// the app was built with shows its shipped text again, because the code
  /// still asks for it. A key no update touched is left out of
  /// [UpdateReport.removed], and so is a key the same update brings a
  /// message for: that one is replaced, or keeps its old text when the new
  /// one is rejected. Removing cannot fail, so it does not hold the
  /// version back.
  ///
  /// With a store, every update that applied or removed a message or
  /// recorded a version is saved, together with all earlier ones. When
  /// saving fails the update still applies and [UpdateReport.saveError]
  /// holds what the store threw. [changes] fires once for the whole update.
  UpdateReport update(
    String locale,
    Map<String, Object?> messages, {
    String? version,
    Iterable<String> removed = const [],
  }) => _apply(locale, messages, version, removed: removed, live: true);

  /// The work of [update]. A restore is not [live]: it is neither saved
  /// again nor announced on [changes].
  UpdateReport _apply(
    String locale,
    Map<String, Object?> messages,
    String? version, {
    Iterable<String> removed = const [],
    required bool live,
  }) {
    final target = _normalise(locale);
    final reference = _messages[fallbackLocale] ?? const {};
    final applied = <String>[];
    final rejected = <String, String>{};

    final Map<String, String> flat;
    final twice = <String>{};
    try {
      flat = _flatten(messages, twice: twice);
    } on FormatException catch (error) {
      return UpdateReport(applied: const [], rejected: {'*': error.message});
    }

    final accepted = <String, Pattern>{};
    final sources = <String, String>{};
    flat.forEach((key, source) {
      if (twice.contains(key)) {
        rejected[key] = _twice;
        return;
      }
      final Pattern pattern;
      try {
        pattern = Pattern.parse(source);
      } on FormatException catch (error) {
        rejected[key] = error.message;
        return;
      }
      final problem = target == fallbackLocale
          ? null
          : _argumentProblem(pattern, reference[key]);
      if (problem != null) {
        rejected[key] = problem;
        return;
      }
      accepted[key] = pattern;
      sources[key] = source;
      applied.add(key);
    });

    final gone = _takeBack(target, [
      for (final key in removed)
        if (!flat.containsKey(key)) key,
    ]);
    if (accepted.isNotEmpty) {
      _messages.putIfAbsent(target, () => {}).addAll(accepted);
      _applied.putIfAbsent(target, () => {}).addAll(sources);
    }
    if (live && (accepted.isNotEmpty || gone.isNotEmpty)) _changes.add(null);
    String? recorded;
    if (version != null && version.trim().isNotEmpty && rejected.isEmpty) {
      _versions[target] = _appliedVersions[target] = recorded = version;
    }
    Object? saveError;
    final store = _store;
    if (live &&
        store != null &&
        (accepted.isNotEmpty || gone.isNotEmpty || recorded != null)) {
      try {
        store.save(_snapshot());
      } catch (error) {
        saveError = error;
      }
    }
    return UpdateReport(
      applied: applied,
      rejected: rejected,
      removed: gone,
      version: recorded,
      saveError: saveError,
    );
  }

  /// Takes updates of [locale] back, so the messages given to the
  /// constructor are in use again.
  ///
  /// Without [keys] every update of the locale goes, and with them the
  /// version they recorded: the locale is at the version it was shipped
  /// with again, or at none. That is the call for a release that ships newer
  /// messages than the saved downloads.
  ///
  /// With [keys] (dotted, `cart.checkout`) only those messages go back and
  /// the version stays, so the next request does not bring the same texts
  /// again; the server sends a key again when it changes it. A key no update
  /// touched is left out of the report.
  ///
  /// A key that an update added, and that was not shipped, has no message in
  /// the locale afterwards and is looked up in its parents and the fallback
  /// locale as before the update.
  ///
  /// With a store the new state is saved, so the next start does not apply
  /// what was taken back. [changes] fires once when a message went back.
  RevertReport revert(String locale, {Iterable<String>? keys}) {
    final target = _normalise(locale);
    final reverted = _takeBack(target, keys ?? [...?_applied[target]?.keys]);

    String? dropped;
    if (keys == null) {
      dropped = _appliedVersions.remove(target);
      if (dropped != null) {
        final shipped = _shippedVersions[target];
        if (shipped == null) {
          _versions.remove(target);
        } else {
          _versions[target] = shipped;
        }
      }
    }
    if (reverted.isEmpty && dropped == null) {
      return const RevertReport(reverted: []);
    }
    if (reverted.isNotEmpty) _changes.add(null);
    Object? saveError;
    try {
      _store?.save(_snapshot());
    } catch (error) {
      saveError = error;
    }
    return RevertReport(
      reverted: reverted,
      version: dropped,
      saveError: saveError,
    );
  }

  /// Takes back what updates brought for [keys] of the locale [target]:
  /// each one shows its shipped message again, or has none when it was not
  /// shipped. Answers with the keys that had an update, each once, in the
  /// order given.
  List<String> _takeBack(String target, Iterable<String> keys) {
    final applied = _applied[target];
    if (applied == null) return const [];
    final taken = <String>[];
    for (final key in keys) {
      if (applied.remove(key) == null) continue;
      taken.add(key);
      final shipped = _shipped[target]?[key];
      if (shipped == null) {
        _messages[target]?.remove(key);
      } else {
        _messages[target]![key] = shipped;
      }
    }
    if (applied.isEmpty) _applied.remove(target);
    return taken;
  }

  /// Applies what the store has. The fallback locale goes first, because the
  /// other locales are checked against it.
  RestoreReport _restore() {
    final store = _store;
    if (store == null) return const RestoreReport();
    final saved = <String, SavedLocale>{};
    final String? savedBuild;
    try {
      final loaded = store.load();
      savedBuild = loaded.build;
      loaded.locales.forEach((locale, entry) {
        saved[_normalise(locale)] = entry;
      });
    } catch (error) {
      return RestoreReport(error: error);
    }
    if (_build != null && savedBuild != _build) {
      final discarded = [
        for (final MapEntry(:key, :value) in saved.entries)
          if (value.messages.isNotEmpty || value.version != null) key,
      ];
      if (discarded.isEmpty) return const RestoreReport();
      return RestoreReport(
        discarded: List.unmodifiable(discarded),
        discardedBuild: savedBuild,
      );
    }
    final reports = <String, UpdateReport>{};
    for (final locale in [
      if (saved.containsKey(fallbackLocale)) fallbackLocale,
      ...saved.keys.where((locale) => locale != fallbackLocale),
    ]) {
      final entry = saved[locale]!;
      reports[locale] = _apply(
        locale,
        entry.messages,
        entry.version,
        live: false,
      );
    }
    return RestoreReport(locales: Map.unmodifiable(reports));
  }

  /// Everything updates applied so far, copied for the store.
  SavedUpdates _snapshot() => SavedUpdates({
    for (final locale in {..._applied.keys, ..._appliedVersions.keys})
      locale: SavedLocale(
        messages: {...?_applied[locale]},
        version: _appliedVersions[locale],
      ),
  }, _build);

  /// Keys of the fallback locale that [locale] and its parents do not have:
  /// what a reader of [locale] still sees in the fallback language.
  Set<String> missingKeys(String locale) {
    final chain = _chain(_normalise(locale), withFallback: false);
    return {
      for (final key in (_messages[fallbackLocale] ?? const {}).keys)
        if (!chain.any((l) => _messages[l]?.containsKey(key) ?? false)) key,
    };
  }

  /// Keys with a message in exactly [locale] that the fallback locale does
  /// not have, in the order of the locale's messages.
  ///
  /// The fallback locale is the one every key exists in, so such a key is
  /// usually left over: the code renamed or dropped it and the translation
  /// stayed behind, or a translator misspelt it. `t` still finds it for a
  /// reader of [locale] and shows the key itself to everybody else.
  ///
  /// The opposite of [missingKeys], and meant for the same place, a test
  /// over the shipped messages. Parents are not looked at: `de-AT` lists
  /// only what its own messages add, the keys of `de` are listed for `de`.
  /// Follows the messages that are there now, so a key an update brought
  /// counts as well. Empty for the fallback locale and for a locale without
  /// messages.
  Set<String> extraKeys(String locale) {
    final reference = _messages[fallbackLocale] ?? const {};
    return {
      for (final key in (_messages[_normalise(locale)] ?? const {}).keys)
        if (!reference.containsKey(key)) key,
    };
  }

  /// Keys with a message in exactly [locale] that uses other arguments
  /// than the same key in the fallback locale, each with the sentence
  /// [update] rejects such a message with: `Arguments {nmae} differ from
  /// {name} in en`. In the order of the locale's messages.
  ///
  /// The calling code passes the arguments of the fallback locale, so a
  /// message with another name shows `{nmae}` on the page, and one that
  /// leaves an argument out hides what the code passed. An update with such
  /// a message is rejected; the messages given to the constructor are not
  /// checked there, because a translator's slip should not keep the app
  /// from starting. This is the check for them, for a test over the
  /// shipped messages next to [missingKeys] and [extraKeys].
  ///
  /// Only the names count, in any branch of the message, as for an update:
  /// a translation may use an argument twice, in another order or as
  /// another kind (`{n}` for `{n, number}`). A key the fallback locale does
  /// not have is left out; [extraKeys] lists it. Parents are not looked at:
  /// `de-AT` answers for its own messages only.
  ///
  /// Follows the messages that are there now. An update of [locale] cannot
  /// add an entry, an update of the fallback locale can: when it changes
  /// the arguments of a key, the translations of that key are listed until
  /// they follow. Empty for the fallback locale and for a locale without
  /// messages. Calls nothing the app passed in.
  Map<String, String> differingArguments(String locale) {
    final target = _normalise(locale);
    final reference = _messages[fallbackLocale] ?? const {};
    final differing = <String, String>{};
    (_messages[target] ?? const {}).forEach((key, pattern) {
      final problem = _argumentProblem(pattern, reference[key]);
      if (problem != null) differing[key] = problem;
    });
    return differing;
  }

  /// Keys with a message in exactly [locale] whose `plural` or
  /// `selectordinal` has no case for a form the language has, each with a
  /// sentence that names the forms and a number for each:
  /// `plural of {count} has no case for few (2), many (5)`. In the order of
  /// the locale's messages; two blocks of one message are joined by `; `.
  ///
  /// Such a message parses and is accepted by [update], because every
  /// number still gets a text: the `other` case. That text is the wrong
  /// one. A Polish message with the two cases of its English original
  /// writes "5 pliki" for "5 plików", and nobody who reads only English
  /// sees it.
  ///
  /// [numbers] are the numbers that are tried, by default the whole numbers
  /// from 0 to 200. Each goes through a block the way [t] takes it: an
  /// exact case (`=1`) covers its number, otherwise the rule of the locale
  /// names the form of what is left after the offset, and a form without a
  /// case is listed with the first number that asked for it. The rules are
  /// the ones [t] uses for a message of [locale], the ones given to the
  /// constructor included; a rule that throws says nothing about that
  /// number. Pass your own numbers when the app counts something else:
  /// `[1.5]` for amounts with a fraction, or a million for the form that
  /// French, Spanish, Italian, Portuguese and a few others have for it.
  ///
  /// Unlike [extraKeys] and [differingArguments] this asks nothing of the
  /// fallback locale, so the fallback locale has an answer too: an English
  /// `{n, plural, other{# files}}` is listed for `one (1)`. Parents are
  /// not looked at. Follows the messages that are there now, downloaded
  /// ones included. Empty for a locale without messages.
  Map<String, String> missingPluralCases(
    String locale, {
    Iterable<num>? numbers,
  }) {
    final target = _normalise(locale);
    final tried = numbers?.toList() ?? [for (var n = 0; n <= 200; n++) n];
    final rule = _ruleFor(target);
    final ordinalRule = _ordinalRuleFor(target);
    final missing = <String, String>{};
    (_messages[target] ?? const {}).forEach((key, pattern) {
      final gaps = pattern.missingCases(tried, rule, ordinalRule: ordinalRule);
      if (gaps.isNotEmpty) missing[key] = gaps.join('; ');
    });
    return missing;
  }

  /// Keys with a message in exactly [locale] whose `plural` or
  /// `selectordinal` has a case that no number reaches, each with a
  /// sentence that names the cases:
  /// `plural of {count} has the case One that no number reaches`. In the
  /// order of the locale's messages; two blocks of one message are joined
  /// by `; `.
  ///
  /// A number gets the exact case written as the number itself (`=1`),
  /// then the case of its form (`zero`, `one`, `two`, `few`, `many`), then
  /// `other`. The parser takes any other name as well, and
  /// such a case is never chosen: `One` or `on` for `one`, `1` for `=1`,
  /// `=01` or `=1.0`, which are not how a number is written. The message
  /// parses, [update] accepts it, and the text of the case is never shown.
  ///
  /// Whether the language has the form is not asked: `few` in an English
  /// message is not listed, because a rule given to the constructor may
  /// name it. A rule is taken to answer with one of the six categories, as
  /// the built-in ones do; a rule of the app that answers `dual` does reach
  /// a case of that name, and the case is listed all the same.
  /// [missingPluralCases] is the other half; a message with `One{...}` in
  /// place of `one{...}` is usually in both lists.
  ///
  /// Like [missingPluralCases] this asks nothing of the fallback locale, so
  /// the fallback locale has an answer too. Parents are not looked at.
  /// Follows the messages that are there now, downloaded ones included.
  /// Empty for a locale without messages. Calls nothing the app passed in.
  Map<String, String> unreachablePluralCases(String locale) {
    final unreachable = <String, String>{};
    (_messages[_normalise(locale)] ?? const {}).forEach((key, pattern) {
      final dead = pattern.unreachableCases;
      if (dead.isNotEmpty) unreachable[key] = dead.join('; ');
    });
    return unreachable;
  }

  /// Keys with a message in exactly [locale] whose `select` has a case the
  /// same key in the fallback locale does not have, each with a sentence
  /// that names the cases and the ones the fallback locale has:
  /// `select of {gender} has the case weiblich that en does not have (en
  /// has female, male)`. In the order of the locale's messages; two
  /// arguments of one message are joined by `; `.
  ///
  /// The name of a case is not a text. The code passes the values the
  /// fallback locale has cases for, so a case that was translated along
  /// with its text (`weiblich{...}`), misspelt (`femal`) or written with a
  /// capital (`Female`) is never chosen: the message parses, [update]
  /// accepts it, and every reader it was written for gets the `other` case.
  ///
  /// The cases are compared by argument, over all `select` blocks of the
  /// message in any branch, and `other` is left out on both sides. Only a
  /// case the fallback locale lacks is listed. One it has and the
  /// translation leaves out is not: a language that needs no word of its
  /// own for it lets `other` write it. An argument the fallback locale
  /// has no `select` on is left out as well, because nothing says which
  /// values the code passes; so is a key the fallback locale does not
  /// have, which [extraKeys] lists.
  ///
  /// Parents are not looked at. Follows the messages that are there now,
  /// downloaded ones included. Empty for the fallback locale and for a
  /// locale without messages. Calls nothing the app passed in.
  Map<String, String> unknownSelectCases(String locale) {
    final target = _normalise(locale);
    final unknown = <String, String>{};
    if (target == fallbackLocale) return unknown;
    final reference = _messages[fallbackLocale] ?? const {};
    (_messages[target] ?? const {}).forEach((key, pattern) {
      final expected = reference[key]?.selectCases;
      if (expected == null) return;
      final problems = <String>[];
      pattern.selectCases.forEach((name, cases) {
        final known = expected[name];
        if (known == null) return;
        final extra = cases.difference(known);
        if (extra.isEmpty) return;
        problems.add(
          'select of {$name} has the case${extra.length == 1 ? '' : 's'} '
          '${extra.join(', ')} that $fallbackLocale does not have '
          '($fallbackLocale has '
          '${known.isEmpty ? 'other alone' : known.join(', ')})',
        );
      });
      if (problems.isNotEmpty) unknown[key] = problems.join('; ');
    });
    return unknown;
  }

  /// Keys with a message in exactly [locale] that has no text, while the
  /// same key in the fallback locale has one, each with a sentence:
  /// `Empty, en has a text`, or `Only spaces, en has a text` for a message
  /// of spaces, tabs or line breaks. In the order of the locale's messages.
  ///
  /// A file that comes out of a translation tool often has `""` for what
  /// nobody has translated yet. Such a key is not missing: [t] finds the
  /// message and writes it, so the reader gets a button without a label
  /// where the fallback language would have been better, and
  /// [missingKeys] does not list it. With arguments in the fallback text
  /// [differingArguments] lists the key as well; without them this is the
  /// only check that does.
  ///
  /// A message with an argument or a block has a text here, whatever its
  /// cases write: `{n, plural, other{}}` is not listed. A message that is
  /// empty in the fallback locale too is not listed either, because then
  /// the app means it to be empty, and neither is a key the fallback
  /// locale does not have, which [extraKeys] lists.
  ///
  /// Parents are not looked at: `de-AT` answers for its own messages.
  /// Follows the messages that are there now, downloaded ones included;
  /// [update] accepts an empty message. Empty for the fallback locale and
  /// for a locale without messages. Calls nothing the app passed in.
  Map<String, String> emptyMessages(String locale) {
    final target = _normalise(locale);
    final empty = <String, String>{};
    if (target == fallbackLocale) return empty;
    final reference = _messages[fallbackLocale] ?? const {};
    (_messages[target] ?? const {}).forEach((key, pattern) {
      final original = reference[key];
      if (original == null || original.isBlank || !pattern.isBlank) return;
      empty[key] =
          '${pattern.isEmpty ? 'Empty' : 'Only spaces'}, '
          '$fallbackLocale has a text';
    });
    return empty;
  }

  /// The seven checks over every locale that has a message, in one report:
  /// [missingKeys], [extraKeys], [differingArguments], [missingPluralCases],
  /// [unreachablePluralCases], [unknownSelectCases] and [emptyMessages].
  ///
  /// For a test over the files the app ships, which then needs no list of
  /// its locales and does not go out of date when a check is added to the
  /// test of one locale and not of the next:
  /// `expect(l10n.check().findings, isEmpty)`.
  ///
  /// Each check counts what its own method counts, and its sentences are
  /// the ones of that method. A regional locale (`de-AT`) is asked like any
  /// other: it is missing only what its parents lack as well, and the other
  /// six look at its own messages. A slip can be found twice, as with the
  /// methods: a renamed key is missing and extra, and a case written `One`
  /// is unreachable and leaves `one` without a case.
  ///
  /// [without] names the checks to leave out, for example
  /// [Check.missingKey] in an app that ships a language before it is fully
  /// translated; a check added to the package later is then asked as well.
  /// [only] names the checks to ask when a few are wanted. With both, a
  /// check named in each is left out. [numbers] are passed to
  /// [missingPluralCases].
  ///
  /// Follows the messages that are there now, downloaded ones included.
  /// The fallback locale is one of the locales; only the two checks that
  /// ask nothing of it can find something there.
  CheckReport check({
    Set<Check>? only,
    Set<Check> without = const {},
    Iterable<num>? numbers,
  }) {
    final asked = {
      for (final check in only ?? Check.values)
        if (!without.contains(check)) check,
    };
    final tried = numbers?.toList();
    final known = locales;
    final findings = <Finding>[];
    for (final locale in known) {
      void add(Check check, Map<String, String> found) {
        found.forEach((key, sentence) {
          findings.add(
            Finding(locale: locale, key: key, check: check, sentence: sentence),
          );
        });
      }

      if (asked.contains(Check.missingKey)) {
        add(Check.missingKey, {
          for (final key in missingKeys(locale))
            key: 'No message, shown in $fallbackLocale',
        });
      }
      if (asked.contains(Check.extraKey)) {
        add(Check.extraKey, {
          for (final key in extraKeys(locale))
            key: 'Not a key of $fallbackLocale',
        });
      }
      if (asked.contains(Check.differingArguments)) {
        add(Check.differingArguments, differingArguments(locale));
      }
      if (asked.contains(Check.missingPluralCase)) {
        add(
          Check.missingPluralCase,
          missingPluralCases(locale, numbers: tried),
        );
      }
      if (asked.contains(Check.unreachablePluralCase)) {
        add(Check.unreachablePluralCase, unreachablePluralCases(locale));
      }
      if (asked.contains(Check.unknownSelectCase)) {
        add(Check.unknownSelectCase, unknownSelectCases(locale));
      }
      if (asked.contains(Check.emptyMessage)) {
        add(Check.emptyMessage, emptyMessages(locale));
      }
    }
    return CheckReport(findings, known);
  }

  /// The locales that have at least one message, in alphabetical order and
  /// written like [locale] (`de-at`). An update can add one and a revert
  /// can take one away. Not modifiable.
  List<String> get locales => List.unmodifiable(
    [
      for (final MapEntry(:key, :value) in _messages.entries)
        if (value.isNotEmpty) key,
    ]..sort(),
  );

  /// The locale to use for a reader who prefers [preferred], most wanted
  /// first, as the device lists its languages:
  /// `l10n.locale = l10n.pickLocale(['de-CH', 'fr'])`.
  ///
  /// The languages are tried in the reader's order. One is taken when it
  /// has messages itself or one of its parents does (`de-CH` when there are
  /// `de` messages), and the answer is then the reader's own locale,
  /// `de-ch`: the texts come from the parent and `formatNumber` still hears
  /// where the reader is. Otherwise another locale of the same language is
  /// taken when there is one (`pt-br` for a reader of `pt-PT` or `pt`), the
  /// first in alphabetical order. Only then the next language is tried.
  /// When none fits, the answer is [fallbackLocale].
  ///
  /// Whether a locale has a message for every key is not looked at; see
  /// [missingKeys]. The answer follows the messages that are there now, so
  /// it can change after an update that brings a new locale. Empty entries
  /// are skipped. Never throws.
  String pickLocale(Iterable<String> preferred) {
    final known = locales;
    for (final entry in preferred) {
      final wanted = _normalise(entry);
      if (wanted.isEmpty) continue;
      if (_chain(wanted, withFallback: false).any(known.contains)) {
        return wanted;
      }
      final language = wanted.split('-').first;
      for (final locale in known) {
        if (locale.startsWith('$language-')) return locale;
      }
    }
    return fallbackLocale;
  }

  /// Closes [changes].
  Future<void> dispose() => _changes.close();

  PluralRule _ruleFor(String locale) {
    final language = locale.split('-').first;
    return _pluralRules[locale] ??
        _pluralRules[language] ??
        pluralRuleFor(locale);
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

  /// Why [pattern] cannot stand in for [reference], the message of the
  /// same key in the fallback locale, or null when it can or there is no
  /// such message.
  String? _argumentProblem(Pattern pattern, Pattern? reference) {
    final expected = reference?.arguments;
    if (expected == null || _sameSet(expected, pattern.arguments)) return null;
    return 'Arguments ${_list(pattern.arguments)} differ from '
        '${_list(expected)} in $fallbackLocale';
  }

  static bool _sameSet(Set<String> a, Set<String> b) =>
      a.length == b.length && a.containsAll(b);

  static String _list(Set<String> names) =>
      '{${(names.toList()..sort()).join(', ')}}';

  /// What a key says that two entries of one map lead to.
  static const _twice =
      'Twice: a name with a dot and a group lead to the same key';

  /// The messages of [tree] under their dotted keys. A key that two entries
  /// lead to, `{"cart.total": ..., "cart": {"total": ...}}`, is added to
  /// [twice]; which of the two texts it has here is left open.
  static Map<String, String> _flatten(
    Map<String, Object?> tree, {
    required Set<String> twice,
    String prefix = '',
  }) {
    final flat = <String, String>{};
    void put(String key, String source) {
      if (flat.containsKey(key)) twice.add(key);
      flat[key] = source;
    }

    tree.forEach((name, value) {
      final key = '$prefix$name';
      if (value is String) {
        put(key, value);
      } else if (value is Map) {
        _flatten(
          value.cast<String, Object?>(),
          twice: twice,
          prefix: '$key.',
        ).forEach(put);
      } else {
        throw FormatException('"$key" is neither text nor a group of messages');
      }
    });
    return flat;
  }
}
