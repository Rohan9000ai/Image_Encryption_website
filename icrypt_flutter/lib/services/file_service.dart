import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

class PickedImage {
  const PickedImage({
    required this.bytes,
    required this.name,
    required this.mimeType,
  });

  final Uint8List bytes;
  final String name;
  final String mimeType;

  int get sizeBytes => bytes.length;
}

class FileService {
  static const List<int> _pngSignature = [
    0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
  ];
  static const List<int> _jpegSignature = [0xFF, 0xD8, 0xFF];
  static const List<String> allowedExtensions = ['png', 'jpg', 'jpeg'];
  /// Maximum file size (browser memory limit).
  static const int maxFileBytes = 20 * 1024 * 1024; // 20 MB

  static bool _startsWith(Uint8List bytes, List<int> signature) {
    if (bytes.length < signature.length) return false;
    for (var i = 0; i < signature.length; i++) {
      if (bytes[i] != signature[i]) return false;
    }
    return true;
  }

  /// Returns 'image/png' or 'image/jpeg' from the file's first bytes,
  /// or null if it is neither.
  static String? detectMimeType(Uint8List bytes) {
    if (_startsWith(bytes, _pngSignature)) return 'image/png';
    if (_startsWith(bytes, _jpegSignature)) return 'image/jpeg';
    return null;
  }

  /// True only if the extension is allowed AND the magic bytes match PNG/JPEG.
  static bool validateImage(Uint8List bytes, String filename) {
    final dot = filename.lastIndexOf('.');
    final extension = dot == -1 ? '' : filename.substring(dot + 1).toLowerCase();
    if (!allowedExtensions.contains(extension)) return false;
    return detectMimeType(bytes) != null;
  }

  /// Opens the browser file picker.
  /// Returns null if the user cancels.
  /// Throws [FormatException] if the file is not a valid PNG/JPEG.
  static Future<PickedImage?> pickImage() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: allowedExtensions,
    );
    if (file == null) return null; // user cancelled
    // Check the size BEFORE loading the file into memory.
    final length = await file.length();
    if (length != null && length > maxFileBytes) {
      throw const FormatException('File is too large. Maximum size is 20 MB.');
    }

    final Uint8List bytes;
    try {
      bytes = await file.readAsBytes();
    } catch (_) {
      throw const FormatException('Could not read the selected file.');
    }
    if (!validateImage(bytes, file.name)) {
      throw const FormatException('Only valid PNG or JPEG images are supported.');
    }
    return PickedImage(
      bytes: bytes,
      name: file.name,
      mimeType: detectMimeType(bytes)!,
    );
  }

  /// Triggers a browser download of [bytes] as [filename].
  static Future<void> downloadBytes(Uint8List bytes, String filename) async {
    await FilePicker.saveFile(fileName: filename, bytes: bytes);
  }
}