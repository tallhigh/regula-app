import 'dart:typed_data';

/// The raw 256-bit database key. It never shows up in [toString].
class DatabaseKey {
  DatabaseKey(List<int> bytes) : _bytes = Uint8List.fromList(bytes) {
    if (_bytes.length != length) {
      throw ArgumentError('The database key must have $length bytes');
    }
  }

  static const length = 32;

  final Uint8List _bytes;

  /// SQL literal of a raw key. SQLCipher derives nothing from this form.
  String toSqlLiteral() {
    final hex = StringBuffer();
    for (final byte in _bytes) {
      hex.write(byte.toRadixString(16).padLeft(2, '0'));
    }
    return '"x\'$hex\'"';
  }

  @override
  String toString() => 'DatabaseKey(hidden)';
}
