import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

/// Thrown when decryption fails. GCM cannot tell a wrong password apart
/// from a modified file, so both cases use this one message.
class DecryptionException implements Exception {
  const DecryptionException();

  static const String message = 'Wrong password or file has been tampered with.';

  @override
  String toString() => message;
}

class CryptoService {
  /// Lower [iterations] is only meant for fast unit tests.
  CryptoService({this.iterations = defaultIterations});

  static const int defaultIterations = 600000; // OWASP guidance for PBKDF2-SHA256
  static const int saltLength = 16;
  static const int nonceLength = 12;
  static const int macLength = 16; // GCM authentication tag

  final int iterations;

  final AesGcm _aes = AesGcm.with256bits();
  final Random _random = Random.secure();

  Uint8List _randomBytes(int length) =>
      Uint8List.fromList(List<int>.generate(length, (_) => _random.nextInt(256)));

  Uint8List generateSalt() => _randomBytes(saltLength);

  /// A new nonce must be generated for every encryption.
  Uint8List generateNonce() => _randomBytes(nonceLength);

  /// PBKDF2-HMAC-SHA256 -> 256-bit key.
  Future<SecretKey> deriveKey(String password, Uint8List salt) {
    final pbkdf2 = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: iterations,
      bits: 256,
    );
    return pbkdf2.deriveKeyFromPassword(password: password, nonce: salt);
  }

  /// AES-256-GCM. Returns ciphertext followed by the 16-byte tag.
  /// [aad] is authenticated but not encrypted (used for the file header).
  Future<Uint8List> encrypt(
    Uint8List plaintext,
    SecretKey key,
    Uint8List nonce, {
    List<int> aad = const [],
  }) async {
    final box = await _aes.encrypt(
      plaintext,
      secretKey: key,
      nonce: nonce,
      aad: aad,
    );
    final out = BytesBuilder(copy: false)
      ..add(box.cipherText)
      ..add(box.mac.bytes);
    return out.toBytes();
  }

  /// Throws [DecryptionException] if the password, ciphertext, nonce or [aad]
  /// is wrong. No partial data is ever returned.
  Future<Uint8List> decrypt(
    Uint8List ciphertext,
    SecretKey key,
    Uint8List nonce, {
    List<int> aad = const [],
  }) async {
    if (ciphertext.length < macLength) throw const DecryptionException();

    final split = ciphertext.length - macLength;
    final box = SecretBox(
      ciphertext.sublist(0, split),
      nonce: nonce,
      mac: Mac(ciphertext.sublist(split)),
    );
    try {
      final clear = await _aes.decrypt(box, secretKey: key, aad: aad);
      return Uint8List.fromList(clear);
    } on SecretBoxAuthenticationError {
      throw const DecryptionException();
    }
  }
}