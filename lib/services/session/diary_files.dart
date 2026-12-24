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

  /// Every later format of the mark starts with this. This one never does.
  static const _laterFormat = 'v';

  late final Directory _diaries = Directory('${_root.path}/$_folder');
  late final File _mark = File('${_diaries.path}/$_markName');

  /// Outside the diary folder, so that it survives the loss of that folder.
  late final Directory _settings = Directory('${_root.path}/settings');
  late final File _made = File('${_settings.path}/diaries_made');

  File database(int slot) => File('${_diaries.path}/$slot.db');

  /// The sealed key of [database], see `SealedKeys`.
  File key(int slot) => File('${_diaries.path}/$slot.key');

  /// Whether there is a file with content. SQLite would take an empty one for
  /// a new database, and one of a single byte too.
  bool has(int slot) {
    final file = database(slot);
    return _isThere(file) && file.lengthSync() > 1;
  }

  /// Whether so little of the file is left that not even the salt of its first
  /// page is there. SQLite reports a read error for it, as for a sound file
  /// that cannot be read now.
  bool isCut(int slot) =>
      has(slot) && database(slot).lengthSync() < _saltLength;

  static const _saltLength = 16;

  bool hasKey(int slot) => _isThere(key(slot));

  /// Throws if that cannot be told: `existsSync` would answer "no", and a sound
  /// diary would pass for a lost one, which may be replaced.
  bool _isThere(File file) =>
      _namesIn(_root).contains(_name(file.parent)) &&
      _namesIn(file.parent).contains(_name(file));

  static Iterable<String> _namesIn(Directory folder) =>
      folder.listSync(followLinks: false).map(_name);

  /// Whether both files have been made once on this device. From then on a
  /// missing one is a loss. Says nothing about a second PIN.
  bool get made => _isThere(_made);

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
  bool hasData() =>
      _namesIn(_root).contains(_folder) && _namesIn(_diaries).isNotEmpty;

  /// Notes that [slots] must be erased, and the reminders unless [reminders] is
  /// false. From here on the erasure is certain: if the app stops, the next
  /// start finishes it.
  void startErasing(Set<int> slots, {bool reminders = true}) {
    _diaries.createSync(recursive: true);
    _writeMark({
      ...erasing,
      ...slots,
    }, reminders: reminders || erasingReminders);
  }

  /// Whether an erasure was decided but the mark no longer says which. Not so
  /// for the mark of a newer app version: that one is only unknown here.
  bool get erasingUnknown => !canReadErasing && !_isLater(_storedMark()!);

  /// Whether [erasing] and [erasingReminders] can be asked.
  bool get canReadErasing => _isKnown(_storedMark());

  /// Turns an unknown mark into the widest erasure there is. Nothing less is
  /// sure to include what the user wanted gone.
  void eraseAllForUnknown() {
    if (erasingUnknown) _writeMark({0, 1}, reminders: true);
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
    final mark = _storedMark();
    if (_isKnown(mark)) return mark ?? '';
    throw _isLater(mark!)
        ? SessionProblem.newerVersion
        : SessionProblem.damaged;
  }

  static bool _isLater(String mark) => mark.startsWith(_laterFormat);

  static bool _isKnown(String? mark) =>
      mark == null ||
      RegExp('^(?:[01]{1,2}$_reminders?|$_reminders)\$').hasMatch(mark);

  /// Null without a mark. Read as bytes: damaged text would be an error of the storage, not of the
  /// mark.
  String? _storedMark() =>
      _isThere(_mark) ? String.fromCharCodes(_mark.readAsBytesSync()) : null;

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
