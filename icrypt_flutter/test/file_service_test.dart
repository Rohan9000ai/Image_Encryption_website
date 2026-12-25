import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:icrypt_flutter/services/file_service.dart';

void main() {
  final png = Uint8List.fromList(
      [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 0]);
  final jpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 0, 0, 0, 0]);
  final text = Uint8List.fromList('hello world'.codeUnits);

  test('real PNG and JPEG are accepted', () {
    expect(FileService.validateImage(png, 'a.png'), isTrue);
    expect(FileService.validateImage(jpeg, 'a.jpg'), isTrue);
    expect(FileService.validateImage(jpeg, 'A.JPEG'), isTrue);
  });

  test('.txt file is rejected', () {
    expect(FileService.validateImage(text, 'note.txt'), isFalse);
  });

  test('text renamed to .png is rejected (magic bytes)', () {
    expect(FileService.validateImage(text, 'fake.png'), isFalse);
  });

  test('PNG data with a wrong extension is rejected', () {
    expect(FileService.validateImage(png, 'a.gif'), isFalse);
    expect(FileService.validateImage(png, 'noextension'), isFalse);
  });

  test('empty or very short data is rejected', () {
    expect(FileService.validateImage(Uint8List(0), 'a.png'), isFalse);
    expect(FileService.validateImage(Uint8List.fromList([0xFF]), 'a.jpg'), isFalse);
  });

  test('size limit is 20 MB', () {
    expect(FileService.maxFileBytes, 20 * 1024 * 1024);
  });

  test('detectMimeType', () {
    expect(FileService.detectMimeType(png), 'image/png');
    expect(FileService.detectMimeType(jpeg), 'image/jpeg');
    expect(FileService.detectMimeType(text), isNull);
  });
}