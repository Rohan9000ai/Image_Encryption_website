import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:icrypt_flutter/models/enc_file.dart';
import 'package:icrypt_flutter/services/crypto_service.dart';

void main() {
  // Few iterations keep the tests fast; the default is checked separately.
  final crypto = CryptoService(iterations: 1000);
  final plaintext = Uint8List.fromList(utf8.encode('fake image bytes \u0000\u00ff'));
  const password = 'correct horse battery staple';

  test('default PBKDF2 iterations is 600000', () {
    expect(CryptoService().iterations, 600000);
  });

  test('salt is 16 bytes, nonce is 12 bytes and nonces are not repeated', () {
    expect(crypto.generateSalt().length, 16);
    expect(crypto.generateNonce().length, 12);
    expect(crypto.generateNonce(), isNot(equals(crypto.generateNonce())));
  });

  test('round trip: encrypt then decrypt returns the original bytes', () async {
    final salt = crypto.generateSalt();
    final nonce = crypto.generateNonce();
    final key = await crypto.deriveKey(password, salt);

    final encrypted = await crypto.encrypt(plaintext, key, nonce);
    expect(encrypted.length, plaintext.length + 16);
    expect(encrypted, isNot(equals(plaintext)));

    final decrypted = await crypto.decrypt(encrypted, key, nonce);
    expect(decrypted, plaintext);
  });

  test('wrong password throws DecryptionException', () async {
    final salt = crypto.generateSalt();
    final nonce = crypto.generateNonce();
    final key = await crypto.deriveKey(password, salt);
    final encrypted = await crypto.encrypt(plaintext, key, nonce);

    final wrongKey = await crypto.deriveKey('not the password', salt);
    await expectLater(
      crypto.decrypt(encrypted, wrongKey, nonce),
      throwsA(isA<DecryptionException>()),
    );
  });

  test('tampered ciphertext throws DecryptionException', () async {
    final salt = crypto.generateSalt();
    final nonce = crypto.generateNonce();
    final key = await crypto.deriveKey(password, salt);
    final encrypted = await crypto.encrypt(plaintext, key, nonce);

    final tampered = Uint8List.fromList(encrypted);
    tampered[0] ^= 0x01; // flip one bit
    await expectLater(
      crypto.decrypt(tampered, key, nonce),
      throwsA(isA<DecryptionException>()),
    );
  });

  test('tampered authentication tag throws DecryptionException', () async {
    final salt = crypto.generateSalt();
    final nonce = crypto.generateNonce();
    final key = await crypto.deriveKey(password, salt);
    final encrypted = await crypto.encrypt(plaintext, key, nonce);

    final tampered = Uint8List.fromList(encrypted);
    tampered[tampered.length - 1] ^= 0x01;
    await expectLater(
      crypto.decrypt(tampered, key, nonce),
      throwsA(isA<DecryptionException>()),
    );
  });

  test('modified header (AAD) throws DecryptionException', () async {
    final salt = crypto.generateSalt();
    final nonce = crypto.generateNonce();
    final key = await crypto.deriveKey(password, salt);
    final header = EncFile.buildHeader(salt, nonce, 'photo.png');
    final encrypted = await crypto.encrypt(plaintext, key, nonce, aad: header);

    final otherHeader = EncFile.buildHeader(salt, nonce, 'evil.png');
    await expectLater(
      crypto.decrypt(encrypted, key, nonce, aad: otherHeader),
      throwsA(isA<DecryptionException>()),
    );
    // The untouched header still works.
    expect(await crypto.decrypt(encrypted, key, nonce, aad: header), plaintext);
  });

  test('EncFile toBytes / fromBytes round trip with real encryption', () async {
    final salt = crypto.generateSalt();
    final nonce = crypto.generateNonce();
    final key = await crypto.deriveKey(password, salt);
    const name = 'my photo \u00e9.png';
    final header = EncFile.buildHeader(salt, nonce, name);
    final ciphertext = await crypto.encrypt(plaintext, key, nonce, aad: header);

    final bytes = EncFile(
      salt: salt,
      nonce: nonce,
      originalFileName: name,
      ciphertext: ciphertext,
    ).toBytes();

    final parsed = EncFile.fromBytes(bytes);
    expect(parsed.salt, salt);
    expect(parsed.nonce, nonce);
    expect(parsed.originalFileName, name);
    expect(parsed.ciphertext, ciphertext);

    final key2 = await crypto.deriveKey(password, parsed.salt);
    final decrypted = await crypto.decrypt(
      parsed.ciphertext,
      key2,
      parsed.nonce,
      aad: parsed.headerBytes,
    );
    expect(decrypted, plaintext);
  });

  test('EncFile.fromBytes rejects invalid data', () {
    expect(
      () => EncFile.fromBytes(Uint8List.fromList([1, 2, 3])),
      throwsFormatException,
    );
    final valid = EncFile(
      salt: Uint8List(16),
      nonce: Uint8List(12),
      originalFileName: 'a.png',
      ciphertext: Uint8List(20),
    ).toBytes();
    final badMagic = Uint8List.fromList(valid)..[0] = 0x00;
    expect(() => EncFile.fromBytes(badMagic), throwsFormatException);
    final truncated = Uint8List.sublistView(valid, 0, valid.length - 5);
    expect(() => EncFile.fromBytes(truncated), throwsFormatException);
  });
    test('empty plaintext round trip', () async {
    final salt = crypto.generateSalt();
    final nonce = crypto.generateNonce();
    final key = await crypto.deriveKey(password, salt);
    final encrypted = await crypto.encrypt(Uint8List(0), key, nonce);
    expect(encrypted.length, 16); // only the authentication tag
    expect(await crypto.decrypt(encrypted, key, nonce), isEmpty);
  });

  test('1 MB random data round trip', () async {
    final big = crypto.generateSalt(); // 16 random bytes, repeated below
    final data = Uint8List.fromList(
      List<int>.generate(1024 * 1024, (i) => big[i % 16] ^ (i & 0xFF)),
    );
    final salt = crypto.generateSalt();
    final nonce = crypto.generateNonce();
    final key = await crypto.deriveKey(password, salt);
    final encrypted = await crypto.encrypt(data, key, nonce);
    expect(await crypto.decrypt(encrypted, key, nonce), data);
  });

  test('wrong nonce throws DecryptionException', () async {
    final salt = crypto.generateSalt();
    final nonce = crypto.generateNonce();
    final key = await crypto.deriveKey(password, salt);
    final encrypted = await crypto.encrypt(plaintext, key, nonce);
    await expectLater(
      crypto.decrypt(encrypted, key, crypto.generateNonce()),
      throwsA(isA<DecryptionException>()),
    );
  });

  test('ciphertext shorter than the tag throws DecryptionException', () async {
    final salt = crypto.generateSalt();
    final key = await crypto.deriveKey(password, salt);
    await expectLater(
      crypto.decrypt(Uint8List(5), key, crypto.generateNonce()),
      throwsA(isA<DecryptionException>()),
    );
  });

  test('same password and salt give the same key, different salt differs', () async {
    final salt = crypto.generateSalt();
    final k1 = await (await crypto.deriveKey(password, salt)).extractBytes();
    final k2 = await (await crypto.deriveKey(password, salt)).extractBytes();
    final k3 = await (await crypto.deriveKey(password, crypto.generateSalt()))
        .extractBytes();
    expect(k1, k2);
    expect(k1, isNot(equals(k3)));
    expect(k1.length, 32); // 256 bits
  });

  test('EncFile rejects an oversized file name length', () {
    final valid = EncFile(
      salt: Uint8List(16),
      nonce: Uint8List(12),
      originalFileName: 'a.png',
      ciphertext: Uint8List(20),
    ).toBytes();
    final bad = Uint8List.fromList(valid);
    // The name length field is a 4-byte number at offset 33 (4+1+16+12).
    bad[33] = 0x00;
    bad[34] = 0x01; // 65536 bytes, over the 1024 limit
    bad[35] = 0x00;
    bad[36] = 0x00;
    expect(() => EncFile.fromBytes(bad), throwsFormatException);
  });
}