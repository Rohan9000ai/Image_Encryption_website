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
}