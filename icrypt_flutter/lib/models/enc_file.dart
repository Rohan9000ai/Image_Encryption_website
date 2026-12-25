import 'dart:convert';
import 'dart:typed_data';

/// Layout of a .enc file (all numbers big-endian):
///   [4]  magic "ICRY"
///   [1]  version
///   [16] salt
///   [12] nonce
///   [4]  file name length N
///   [N]  file name (UTF-8)
///   [4]  ciphertext length M
///   [M]  AES-GCM ciphertext + 16-byte tag
class EncFile {
  EncFile({
    required this.salt,
    required this.nonce,
    required this.originalFileName,
    required this.ciphertext,
  });

  static const List<int> magic = [0x49, 0x43, 0x52, 0x59]; // "ICRY"
  static const int version = 1;
  static const int saltLength = 16;
  static const int nonceLength = 12;

  final Uint8List salt;
  final Uint8List nonce;
  final String originalFileName;
  final Uint8List ciphertext;

  /// Everything before the ciphertext length field. It is passed to AES-GCM
  /// as AAD, so editing the header makes decryption fail.
  static Uint8List buildHeader(
    Uint8List salt,
    Uint8List nonce,
    String originalFileName,
  ) {
    final name = utf8.encode(originalFileName);
    final out = BytesBuilder()
      ..add(magic)
      ..addByte(version)
      ..add(salt)
      ..add(nonce)
      ..add(_uint32(name.length))
      ..add(name);
    return out.toBytes();
  }

  Uint8List get headerBytes => buildHeader(salt, nonce, originalFileName);

  Uint8List toBytes() {
    final out = BytesBuilder()
      ..add(headerBytes)
      ..add(_uint32(ciphertext.length))
      ..add(ciphertext);
    return out.toBytes();
  }

  /// Throws [FormatException] if [data] is not a valid .enc file.
  factory EncFile.fromBytes(Uint8List data) {
    final view = ByteData.sublistView(data);
    var offset = 0;

    void need(int count) {
      if (count < 0 || offset + count > data.length) {
        throw const FormatException('Invalid or corrupted .enc file.');
      }
    }

    need(magic.length);
    for (var i = 0; i < magic.length; i++) {
      if (data[offset + i] != magic[i]) {
        throw const FormatException('Not an iCrypt .enc file.');
      }
    }
    offset += magic.length;

    need(1);
    if (data[offset] != version) {
      throw const FormatException('Unsupported .enc file version.');
    }
    offset += 1;

    need(saltLength);
    final salt = data.sublist(offset, offset + saltLength);
    offset += saltLength;

    need(nonceLength);
    final nonce = data.sublist(offset, offset + nonceLength);
    offset += nonceLength;

    need(4);
    final nameLength = view.getUint32(offset);
    offset += 4;
    if (nameLength > 1024) {
      throw const FormatException('Invalid or corrupted .enc file.');
    }

    need(nameLength);
    final String name;
    try {
      name = utf8.decode(data.sublist(offset, offset + nameLength));
    } on FormatException {
      throw const FormatException('Invalid or corrupted .enc file.');
    }
    offset += nameLength;

    need(4);
    final cipherLength = view.getUint32(offset);
    offset += 4;

    need(cipherLength);
    final ciphertext = data.sublist(offset, offset + cipherLength);
    offset += cipherLength;

    if (offset != data.length) {
      throw const FormatException('Invalid or corrupted .enc file.');
    }

    return EncFile(
      salt: salt,
      nonce: nonce,
      originalFileName: name,
      ciphertext: ciphertext,
    );
  }

  static Uint8List _uint32(int value) {
    final bytes = ByteData(4)..setUint32(0, value);
    return bytes.buffer.asUint8List();
  }
}