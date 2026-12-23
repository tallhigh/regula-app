import 'dart:io';

/// The files of the two diaries in one folder, named after the slot number of
/// the vault. The number is random, so a name does not tell which is which.
final class DiaryFiles {
  DiaryFiles(this._root);

  final Directory _root;

  static const _folder = 'diary';
  static const _markName = 'erasing';

  late final Directory _diaries = Directory('${_root.path}/$_folder');
  late final File _mark = File('${_diaries.path}/$_markName');

  File database(int slot) => File('${_diaries.path}/$slot.db');

  /// Whether anything of a diary is on this device. Throws if that cannot be
  /// told: `existsSync` would answer "no", and the vault may then delete keys.
  bool hasData() {
    final names = _root.listSync(followLinks: false).map(_name);
    return names.contains(_folder) &&
        _diaries.listSync(followLinks: false).isNotEmpty;
  }

  /// Notes that [slots] must be erased. From here on the erasure is certain:
  /// if the app stops, the next start finishes it.
  void startErasing(Set<int> slots) {
    _diaries.createSync(recursive: true);
    _writeMark({...erasing, ...slots});
  }

  /// Slots whose erasure has not been finished.
  Set<int> get erasing => {
    if (_mark.existsSync())
      for (final slot in const [0, 1])
        if (_mark.readAsStringSync().contains('$slot')) slot,
  };

  /// To be called when the new, empty diary in [slot] is ready for use.
  void finishErasing(int slot) {
    final left = erasing..remove(slot);
    left.isEmpty ? _mark.deleteSync() : _writeMark(left);
  }

  /// Deletes the database of [slot] with its journal and any other side file.
  void delete(int slot) {
    if (!_diaries.existsSync()) return;
    for (final entry in _diaries.listSync(followLinks: false)) {
      if (_name(entry).startsWith('$slot.db')) entry.deleteSync();
    }
  }

  void _writeMark(Set<int> slots) {
    File('${_mark.path}.new')
      ..writeAsStringSync(slots.join(), flush: true)
      ..renameSync(_mark.path);
  }

  static String _name(FileSystemEntity entry) => entry.path.split('/').last;
}
