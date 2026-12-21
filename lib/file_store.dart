/// A store that keeps applied updates in a file. Uses `dart:io`, so it is
/// not part of the main library and is not available on the web.
library;

import 'dart:convert';
import 'dart:io';

import 'src/store.dart';

/// An [UpdateStore] that keeps the updates in one JSON file.
///
/// ```dart
/// final l10n = Localizer(
///   locale: 'de',
///   messages: shipped,
///   store: FileUpdateStore(File('${directory.path}/translations.json')),
/// );
/// ```
class FileUpdateStore implements UpdateStore {
  /// [file] does not have to exist yet. Its directory is created on the
  /// first [save].
  FileUpdateStore(this.file);

  /// The file the updates are kept in.
  final File file;

  /// The content of [file], or an empty [SavedUpdates] when there is no file.
  ///
  /// Throws a [FormatException] when the file is damaged: not JSON, or JSON
  /// of another shape. Throws a [FileSystemException] when it cannot be read.
  /// A `Localizer` catches both, starts without saved updates and reports
  /// the error; the next [save] replaces the damaged file.
  @override
  SavedUpdates load() {
    if (!file.existsSync()) return const SavedUpdates();
    return SavedUpdates.fromJson(jsonDecode(file.readAsStringSync()));
  }

  /// Writes [updates] to a temporary file next to [file] and renames it over
  /// [file], so a crash in the middle leaves the old content in place.
  ///
  /// Throws a [FileSystemException] when the directory or the file cannot be
  /// written.
  @override
  void save(SavedUpdates updates) {
    file.parent.createSync(recursive: true);
    final temporary = File('${file.path}.tmp');
    try {
      temporary.writeAsStringSync(jsonEncode(updates.toJson()), flush: true);
      temporary.renameSync(file.path);
    } on FileSystemException {
      try {
        if (temporary.existsSync()) temporary.deleteSync();
      } on FileSystemException {
        // The first error is the one to report.
      }
      rethrow;
    }
  }
}
