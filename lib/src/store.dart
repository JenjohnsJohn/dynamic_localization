/// The applied messages and the version of one locale, as an [UpdateStore]
/// keeps them.
class SavedLocale {
  const SavedLocale({this.messages = const {}, this.version});

  /// Dotted keys (`cart.total`) with the message text as it was applied.
  final Map<String, String> messages;

  /// The version an update recorded for the locale, or null when no update
  /// recorded one. A version the app ships with is not saved.
  final String? version;

  /// The form [SavedUpdates.toJson] writes for one locale.
  Map<String, Object?> toJson() => {
    if (version != null) 'version': version,
    'messages': {...messages},
  };
}

/// Everything a `Localizer` hands to an [UpdateStore]: per locale, the
/// messages that updates applied and the version they recorded.
///
/// [toJson] and [SavedUpdates.fromJson] give the wire format:
///
/// ```json
/// {"format": 1, "locales": {"de": {"version": "7", "messages": {"cart.checkout": "Zur Kasse"}}}}
/// ```
///
/// With a [build] there is a `"build"` entry next to `"format"`.
class SavedUpdates {
  const SavedUpdates([this.locales = const {}, this.build]);

  /// Reads what [toJson] wrote, after `jsonDecode`.
  ///
  /// Throws a [FormatException] when [json] has another shape or a format
  /// number this version does not know. The messages themselves are not
  /// parsed here; the `Localizer` checks them one by one when it starts.
  factory SavedUpdates.fromJson(Object? json) {
    if (json is! Map) {
      throw const FormatException('Saved updates are not a JSON object');
    }
    final format = json['format'];
    if (format != currentFormat) {
      throw FormatException(
        'Saved updates have format $format, expected $currentFormat',
      );
    }
    final locales = json['locales'];
    if (locales is! Map) {
      throw const FormatException('"locales" is not a JSON object');
    }
    final build = json['build'];
    if (build != null && build is! String) {
      throw const FormatException('"build" is not text');
    }
    final result = <String, SavedLocale>{};
    locales.forEach((locale, entry) {
      if (locale is! String || entry is! Map) {
        throw FormatException('Locale "$locale" is not a JSON object');
      }
      final version = entry['version'];
      if (version != null && version is! String) {
        throw FormatException('The version of "$locale" is not text');
      }
      final messages = entry['messages'] ?? const <String, String>{};
      if (messages is! Map) {
        throw FormatException('The messages of "$locale" are not an object');
      }
      final texts = <String, String>{};
      messages.forEach((key, text) {
        if (key is! String || text is! String) {
          throw FormatException('"$locale/$key" is not text');
        }
        texts[key] = text;
      });
      result[locale] = SavedLocale(
        messages: texts,
        version: version as String?,
      );
    });
    return SavedUpdates(result, build as String?);
  }

  /// The number [toJson] writes as `format`. It changes when the wire format
  /// changes in a way an older version cannot read.
  static const int currentFormat = 1;

  /// The saved state per locale (`de`, `de-at`).
  final Map<String, SavedLocale> locales;

  /// The build of the app that saved this, as it was given to
  /// `Localizer(build: ...)`, or null when the app gave none.
  final String? build;

  /// Whether no locale has a saved message or version.
  bool get isEmpty => locales.values.every(
    (locale) => locale.messages.isEmpty && locale.version == null,
  );

  /// Maps, lists and text only, ready for `jsonEncode`.
  Map<String, Object?> toJson() => {
    'format': currentFormat,
    if (build != null) 'build': build,
    'locales': {
      for (final MapEntry(:key, :value) in locales.entries) key: value.toJson(),
    },
  };
}

/// Where a `Localizer` keeps applied updates and their versions, so that
/// both are still there after a restart.
///
/// Both methods are synchronous, because the `Localizer` is created and
/// updated synchronously. With a store that can only be read asynchronously,
/// read it before the `Localizer` is created and hand the result to a
/// [MemoryUpdateStore], or implement [load] over what was read and let
/// [save] start the write.
///
/// The package brings [MemoryUpdateStore] and, in
/// `package:dynamic_localization/file_store.dart`, `FileUpdateStore`.
abstract interface class UpdateStore {
  /// What was saved last, or an empty [SavedUpdates] when nothing was.
  ///
  /// May throw when the saved data cannot be read. The `Localizer` then
  /// starts with the shipped messages and reports the error in
  /// `RestoreReport.error`.
  SavedUpdates load();

  /// Replaces what was saved with [updates]. It is always the whole state,
  /// never a difference.
  ///
  /// May throw when the data cannot be written. The update that caused the
  /// call stays applied in memory and the error is reported in
  /// `UpdateReport.saveError`.
  void save(SavedUpdates updates);
}

/// An [UpdateStore] that keeps the updates in memory.
///
/// For tests, and for an app that reads and writes its storage on its own:
/// start it with what was read, and take [load] after an update to write it.
class MemoryUpdateStore implements UpdateStore {
  /// [initial] is what [load] returns until the first [save].
  MemoryUpdateStore([SavedUpdates initial = const SavedUpdates()])
    : _saved = initial;

  SavedUpdates _saved;

  @override
  SavedUpdates load() => _saved;

  @override
  void save(SavedUpdates updates) => _saved = updates;
}
