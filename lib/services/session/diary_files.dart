import 'dart:io';

import 'package:regula/services/file_protection.dart';
import 'package:regula/services/session/session_types.dart';

/// The files of the two diaries in one folder, named after the slot number of
/// the vault. The number is random, so a name does not tell which is which.
final class DiaryFiles {
  DiaryFiles(this._root);

  final Directory _root;

  static const _folder = 'diary';
  static const _markName = 'erasing';
  static const _reminders = 'r';

  late final Directory _diaries = Directory('${_root.path}/$_folder');
  late final File _mark = File('${_diaries.path}/$_markName');

  /// Outside the diary folder, so that it survives the loss of that folder.
  late final Directory _settings = Directory('${_root.path}/settings');
  late final File _made = File('${_settings.path}/diaries_made');

  File database(int slot) => File('${_diaries.path}/$slot.db');

  /// The sealed key of [database], see `SealedKeys`.
  File key(int slot) => File('${_diaries.path}/$slot.key');

  /// Whether there is a file with content. SQLite would take an empty one for
  /// a new database.
  bool has(int slot) {
    final file = database(slot);
    return file.existsSync() && file.lengthSync() > 0;
  }

  /// Whether both files have been made once on this device. From then on a
  /// missing one is a loss. Says nothing about a second PIN.
  bool get made => _made.existsSync();

  /// Does nothing until both files are there.
  Future<void> markMade() async {
    if (!has(0) || !has(1)) return;
    _settings.createSync(recursive: true);
    await protectDirectory(_settings);
    _made.createSync();
  }

  void forgetMade() {
    if (made) _made.deleteSync();
  }

  /// Whether anything of a diary is on this device. Throws if that cannot be
  /// told: `existsSync` would answer "no", and the vault may then delete keys.
  bool hasData() {
    final names = _root.listSync(followLinks: false).map(_name);
    return names.contains(_folder) &&
        _diaries.listSync(followLinks: false).isNotEmpty;
  }

  /// Notes that [slots] and the reminders must be erased. From here on the
  /// erasure is certain: if the app stops, the next start finishes it.
  void startErasing(Set<int> slots) {
    _diaries.createSync(recursive: true);
    _writeMark({...erasing, ...slots}, reminders: true);
  }

  /// Whether the reminders have not been cleared yet. Apart from the slots: a
  /// diary may be finished much later, and must not clear them again.
  bool get erasingReminders => _readMark().contains(_reminders);

  void finishErasingReminders() {
    if (erasingReminders) _writeMark(erasing, reminders: false);
  }

  /// Slots whose erasure has not been finished.
  Set<int> get erasing => {
    for (final slot in const [0, 1])
      if (_readMark().contains('$slot')) slot,
  };

  /// Empty without a mark. An unknown one is an error: an erasure was decided,
  /// but not which. What the user wanted gone must not be shown.
  String _readMark() {
    if (!_mark.existsSync()) return '';
    final mark = _mark.readAsStringSync();
    if (!RegExp('^(?:[01]{1,2}$_reminders?|$_reminders)\$').hasMatch(mark)) {
      throw SessionProblem.damaged;
    }
    return mark;
  }

  /// To be called when the new, empty diary in [slot] is ready for use.
  void finishErasing(int slot) {
    _writeMark(erasing..remove(slot), reminders: erasingReminders);
  }

  /// Deletes the key of [slot], then the database with its journal and any
  /// other side file. Without the key the rest is unreadable already.
  void delete(int slot) {
    if (!_diaries.existsSync()) return;
    final entries = _diaries.listSync(followLinks: false);
    for (final start in ['$slot.key', '$slot.db']) {
      for (final entry in entries) {
        if (_name(entry).startsWith(start)) entry.deleteSync();
      }
    }
  }

  void _writeMark(Set<int> slots, {required bool reminders}) {
    if (slots.isEmpty && !reminders) return _mark.deleteSync();
    File('${_mark.path}.new')
      ..writeAsStringSync(
        '${slots.join()}${reminders ? _reminders : ''}',
        flush: true,
      )
      ..renameSync(_mark.path);
  }

  static String _name(FileSystemEntity entry) => entry.path.split('/').last;
}
