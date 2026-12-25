import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../main.dart' show AppColors;
import '../models/enc_file.dart';
import '../services/crypto_service.dart';
import '../services/file_service.dart';
import '../widgets/action_button.dart';
import '../widgets/image_preview_card.dart';

class DecryptPage extends StatefulWidget {
  const DecryptPage({super.key});

  @override
  State<DecryptPage> createState() => _DecryptPageState();
}

class _DecryptPageState extends State<DecryptPage> {
  // The .enc header and GCM tag add a little on top of the image size.
  static const int _maxEncBytes = FileService.maxFileBytes + 1024;

  final CryptoService _crypto = CryptoService();
  final TextEditingController _passwordController = TextEditingController();

  Uint8List? _encBytes;
  String? _encName;

  Uint8List? _restoredBytes;
  String? _restoredName;
  String _restoredMime = 'unknown';

  bool _obscure = true;
  bool _busy = false;

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  void _clearRestored() {
    _restoredBytes = null;
    _restoredName = null;
    _restoredMime = 'unknown';
  }

  Future<void> _pickEncFile() async {
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['enc'],
      );
      if (file == null) return; // user cancelled

      // Check the size BEFORE loading the file into memory.
      final length = await file.length();
      if (length != null && length > _maxEncBytes) {
        if (mounted) {
          showAppSnackBar(context, 'File is too large. Maximum size is 20 MB.',
              error: true);
        }
        return;
      }

      final bytes = await file.readAsBytes();
      if (bytes.length > _maxEncBytes) {
        if (mounted) {
          showAppSnackBar(context, 'File is too large. Maximum size is 20 MB.',
              error: true);
        }
        return;
      }
      setState(() {
        _encBytes = bytes;
        _encName = file.name;
        _clearRestored();
      });
    } catch (_) {
      if (mounted) {
        showAppSnackBar(context, 'Could not read the selected file.', error: true);
      }
    }
  }

  /// The name comes from the file header, so strip path characters.
  String _safeFileName(String name) {
    final cleaned = name.replaceAll(RegExp(r'[\\/]'), '_').trim();
    return cleaned.isEmpty ? 'decrypted_image' : cleaned;
  }

  Future<void> _decrypt() async {
    if (_busy) return;
    final data = _encBytes;
    if (data == null) return;

    final password = _passwordController.text;
    if (password.isEmpty) {
      showAppSnackBar(context, 'Please enter the password.', error: true);
      return;
    }

    setState(() {
      _busy = true;
      _clearRestored();
    });
    // Let the spinner paint before the heavy key derivation starts.
    await Future<void>.delayed(const Duration(milliseconds: 50));

    try {
      final enc = EncFile.fromBytes(data); // FormatException if not valid
      final key = await _crypto.deriveKey(password, enc.salt);
      final plain = await _crypto.decrypt(
        enc.ciphertext,
        key,
        enc.nonce,
        aad: enc.headerBytes, // header is authenticated too
      ); // DecryptionException on wrong password / tampering

      final name = _safeFileName(enc.originalFileName);
      if (!FileService.validateImage(plain, name)) {
        throw const FormatException(
          'The decrypted file is not a valid PNG or JPEG image, so it was not saved.',
        );
      }
      if (!mounted) return;
      // Clean up temporary state; keep only the restored image.
      setState(() {
        _restoredBytes = plain;
        _restoredName = name;
        _restoredMime = FileService.detectMimeType(plain) ?? 'unknown';
        _encBytes = null;
        _encName = null;
        _passwordController.clear();
      });

      await FileService.downloadBytes(plain, name);
      if (mounted) {
        showAppSnackBar(context, 'Image decrypted. Your file has been downloaded.');
      }
    } on FormatException catch (e) {
      if (mounted) showAppSnackBar(context, e.message, error: true);
    } on DecryptionException {
      if (mounted) showAppSnackBar(context, DecryptionException.message, error: true);
    } catch (_) {
      if (mounted) {
        showAppSnackBar(context, 'Decryption failed. Please try again.', error: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _sizeText(int length) {
    final mb = length / (1024 * 1024);
    if (mb >= 0.01) return '${mb.toStringAsFixed(2)} MB';
    return '${(length / 1024).toStringAsFixed(1)} KB';
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: _buildCard(),
        ),
      ),
    );
  }

  OutlineInputBorder _border(Color color, {double width = 1}) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: color, width: width),
    );
  }

  Widget _buildCard() {
    final restored = _restoredBytes;
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: Colors.white24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.3),
            blurRadius: 30,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppColors.accent,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.lock_open_outlined, color: Colors.white),
              ),
              const SizedBox(width: 16),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Decrypt Images',
                      style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                    ),
                    Text(
                      'Restore your image from an encrypted .enc file',
                      style: TextStyle(fontSize: 14, color: Colors.white70),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          if (_encBytes == null) _buildPickArea() else _buildEncFileCard(),
          const SizedBox(height: 24),
          const Text(
            'Decryption Password',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _passwordController,
            obscureText: _obscure,
            enabled: !_busy,
            enableSuggestions: false,
            autocorrect: false,
            onSubmitted: (_) => _decrypt(),
            decoration: InputDecoration(
              hintText: 'Enter the password used to encrypt this file',
              filled: true,
              fillColor: Colors.white10,
              border: _border(Colors.white24),
              enabledBorder: _border(Colors.white24),
              focusedBorder: _border(AppColors.accent, width: 2),
              suffixIcon: IconButton(
                tooltip: _obscure ? 'Show password' : 'Hide password',
                icon: Icon(
                  _obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                ),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
          ),
          const SizedBox(height: 24),
          ActionButton(
            label: 'Decrypt Image',
            busyLabel: 'Decrypting...',
            icon: Icons.lock_open_outlined,
            busy: _busy,
            onPressed: _encBytes == null ? null : _decrypt,
          ),
          if (restored != null) ...[
            const SizedBox(height: 24),
            const Text(
              'Restored image',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            ImagePreviewCard(
              bytes: restored,
              fileName: _restoredName ?? 'decrypted_image',
              mimeType: _restoredMime,
              onClear: () => setState(_clearRestored),
            ),
            const SizedBox(height: 12),
            ActionButton(
              label: 'Download again',
              icon: Icons.download,
              outlined: true,
              onPressed: () => FileService.downloadBytes(
                restored,
                _restoredName ?? 'decrypted_image',
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPickArea() {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: _busy ? null : _pickEncFile,
      child: Container(
        height: 150,
        width: double.infinity,
        decoration: BoxDecoration(
          color: Colors.white10,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white24),
        ),
        child: const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.enhanced_encryption_outlined, size: 40, color: AppColors.accent),
            SizedBox(height: 12),
            Text('Click to select an encrypted file',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
            SizedBox(height: 4),
            Text('.enc files only',
                style: TextStyle(fontSize: 13, color: Colors.white60)),
          ],
        ),
      ),
    );
  }

  Widget _buildEncFileCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white10,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white12),
      ),
      child: Row(
        children: [
          const Icon(Icons.insert_drive_file_outlined, size: 40, color: AppColors.accent),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _encName ?? 'encrypted file',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Text(
                  'Size: ${_sizeText(_encBytes!.length)}',
                  style: const TextStyle(fontSize: 13, color: Colors.white60),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Remove file',
            icon: const Icon(Icons.close, color: Colors.white70),
            onPressed: _busy
                ? null
                : () => setState(() {
                      _encBytes = null;
                      _encName = null;
                    }),
          ),
        ],
      ),
    );
  }
}