import 'dart:typed_data';

/// The raw 256-bit database key. It never shows up in [toString].
class DatabaseKey {
  DatabaseKey(List<int> bytes) : _bytes = Uint8List.fromList(bytes) {
    // A Uint8List silently cuts larger numbers down to one byte.
    if (bytes.length != length || bytes.any((b) => b < 0 || b > 255)) {
      throw ArgumentError('The database key must be $length bytes');
    }
  }

  static const length = 32;

  final Uint8List _bytes;
  bool _cleared = false;

  /// Zeroes the bytes. The key cannot open anything afterwards.
  void clear() {
    _cleared = true;
    _bytes.fillRange(0, length, 0);
  }

  /// SQL literal of a raw key. SQLCipher derives nothing from this form.
  String toSqlLiteral() {
    if (_cleared) throw StateError('The database key was cleared');
    final hex = StringBuffer();
    for (final byte in _bytes) {
      hex.write(byte.toRadixString(16).padLeft(2, '0'));
    }
    return '"x\'$hex\'"';
  }

  @override
  String toString() => 'DatabaseKey(hidden)';
}
