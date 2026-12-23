import 'dart:typed_data';

import 'package:regula/services/key_vault/vault_crypto.dart';
import 'package:regula/services/key_vault/vault_failure.dart';
import 'package:sodium/sodium_sumo.dart';

/// Bir yuvanın sarılı içeriği. Ömrü boyunca değişmez, PIN değişince aynı
/// içerik yeni anahtarla yeniden sarılır.
///
/// [companion] asıl günlükte öteki günlüğün anahtarıdır, öteki günlükte
/// rastgele bayttır. İkisi de 32 bayttır.
final class SlotContent {
  SlotContent._(this.bytes);

  factory SlotContent({
    required bool isPrimary,
    required Uint8List key,
    required Uint8List companion,
  }) => SlotContent._(
    Uint8List(length)
      ..[0] = isPrimary ? 1 : 0
      ..setAll(1, key)
      ..setAll(1 + VaultCrypto.keyLength, companion),
  );

  static SlotContent? tryParse(Uint8List? bytes) {
    if (bytes == null || bytes.length != length) return null;
    return SlotContent._(bytes);
  }

  static const length = 1 + 2 * VaultCrypto.keyLength;

  final Uint8List bytes;

  bool get isPrimary => bytes[0] == 1;

  /// [bytes] üzerinde görünüm, kopya değil.
  Uint8List get key =>
      Uint8List.sublistView(bytes, 1, 1 + VaultCrypto.keyLength);

  Uint8List get companion =>
      Uint8List.sublistView(bytes, 1 + VaultCrypto.keyLength);

  void dispose() => wipe(bytes);
}

/// Depodaki yuva kaydı. İki yuvanın alanları ve boyu her durumda aynıdır.
///
/// ```text
/// 1  biçim sürümü        1  Argon2id (2)
/// 1  Argon2 sürümü 0x13  1  paralellik
/// 4  tur                 4  bellek (KiB)
/// 16 tuz                                      } buraya kadarı ek veri (AAD)
/// 24 nonce               81 sarılı içerik
/// 24 not nonce           17 sarılı not
/// ```
///
/// Not, yuvanın kendi günlük anahtarıyla kapatılır. Asıl günlükte ikinci
/// PIN'in kurulu olup olmadığını tutar, ötekinde hep 0'dır.
final class SlotRecord {
  SlotRecord(this.bytes) {
    if (bytes.length != length ||
        bytes[0] != 1 ||
        bytes[1] != 2 ||
        bytes[2] != 0x13 ||
        bytes[3] != 1) {
      throw VaultFailure.damaged;
    }
  }

  static const _headerLength = 12 + VaultCrypto.saltLength;
  static const _sealedAt = _headerLength + VaultCrypto.nonceLength;
  static const _noteNonceAt =
      _sealedAt + SlotContent.length + VaultCrypto.tagLength;
  static const _noteAt = _noteNonceAt + VaultCrypto.nonceLength;
  static const length = _noteAt + 1 + VaultCrypto.tagLength;

  final Uint8List bytes;

  KdfParams get kdf {
    final data = ByteData.sublistView(bytes);
    return KdfParams(passes: data.getUint32(4), memoryKiB: data.getUint32(8));
  }

  Uint8List get salt => Uint8List.sublistView(bytes, 12, _headerLength);

  static Uint8List header(KdfParams kdf, Uint8List salt) {
    final header = Uint8List(_headerLength)
      ..setAll(0, const [1, 2, 0x13, 1])
      ..setAll(12, salt);
    ByteData.sublistView(header)
      ..setUint32(4, kdf.passes)
      ..setUint32(8, kdf.memoryKiB);
    return header;
  }

  static SlotRecord seal(
    VaultCrypto crypto, {
    required int slot,
    required Uint8List header,
    required SlotContent content,
    required SecureKey key,
    required bool note,
  }) {
    final nonce = crypto.randomBytes(VaultCrypto.nonceLength);
    final bytes = Uint8List(length)
      ..setAll(0, header)
      ..setAll(_headerLength, nonce)
      ..setAll(
        _sealedAt,
        crypto.seal(
          content.bytes,
          key: key,
          nonce: nonce,
          header: _aad(slot, header),
        ),
      );
    return SlotRecord(bytes).withNote(crypto, slot, content, note: note);
  }

  SlotContent? open(VaultCrypto crypto, int slot, SecureKey key) =>
      SlotContent.tryParse(
        crypto.open(
          Uint8List.sublistView(bytes, _sealedAt, _noteNonceAt),
          key: key,
          nonce: Uint8List.sublistView(bytes, _headerLength, _sealedAt),
          header: _aad(slot, Uint8List.sublistView(bytes, 0, _headerLength)),
        ),
      );

  SlotRecord withNote(
    VaultCrypto crypto,
    int slot,
    SlotContent content, {
    required bool note,
  }) {
    final nonce = crypto.randomBytes(VaultCrypto.nonceLength);
    final key = _noteKey(crypto, content);
    try {
      return SlotRecord(
        Uint8List.fromList(bytes)
          ..setAll(_noteNonceAt, nonce)
          ..setAll(
            _noteAt,
            crypto.seal(
              Uint8List.fromList([if (note) 1 else 0]),
              key: key,
              nonce: nonce,
              header: Uint8List.fromList([slot]),
            ),
          ),
      );
    } finally {
      key.dispose();
    }
  }

  /// [content] bu yuvaya ait değilse `null`.
  bool? readNote(VaultCrypto crypto, int slot, SlotContent content) {
    final key = _noteKey(crypto, content);
    try {
      final note = crypto.open(
        Uint8List.sublistView(bytes, _noteAt),
        key: key,
        nonce: Uint8List.sublistView(bytes, _noteNonceAt, _noteAt),
        header: Uint8List.fromList([slot]),
      );
      return note == null ? null : note[0] == 1;
    } finally {
      key.dispose();
    }
  }

  static SecureKey _noteKey(VaultCrypto crypto, SlotContent content) {
    final key = crypto.takeSecret(Uint8List.fromList(content.key));
    try {
      return crypto.combine(key, Uint8List(0), 'regula/vault/note/v1');
    } finally {
      key.dispose();
    }
  }

  static Uint8List _aad(int slot, Uint8List header) =>
      Uint8List.fromList([slot, ...header]);
}

/// Kasanın tek kaydı. PIN değişimi tek yazmayla, bölünmeden olur.
final class VaultRecord {
  VaultRecord({
    required this.pinSet,
    required this.deviceSecret,
    required this.slots,
  }) : assert(slots.length == 2, 'Her kurulumda iki yuva vardır.');

  factory VaultRecord.decode(Uint8List bytes) {
    if (bytes.length != _length || bytes[0] != 1 || bytes[1] > 1) {
      throw VaultFailure.damaged;
    }
    const second = _slotsAt + SlotRecord.length;
    return VaultRecord(
      pinSet: bytes[1] == 1,
      deviceSecret: bytes.sublist(2, _slotsAt),
      slots: [
        SlotRecord(bytes.sublist(_slotsAt, second)),
        SlotRecord(bytes.sublist(second)),
      ],
    );
  }

  static const _slotsAt = 2 + VaultCrypto.keyLength;
  static const _length = _slotsAt + 2 * SlotRecord.length;

  final bool pinSet;
  final Uint8List deviceSecret;
  final List<SlotRecord> slots;

  VaultRecord copyWith({bool? pinSet, Map<int, SlotRecord>? slots}) =>
      VaultRecord(
        pinSet: pinSet ?? this.pinSet,
        deviceSecret: deviceSecret,
        slots: [for (var i = 0; i < 2; i++) slots?[i] ?? this.slots[i]],
      );

  Uint8List encode() => Uint8List(_length)
    ..[0] = 1
    ..[1] = pinSet ? 1 : 0
    ..setAll(2, deviceSecret)
    ..setAll(_slotsAt, slots[0].bytes)
    ..setAll(_slotsAt + SlotRecord.length, slots[1].bytes);
}
