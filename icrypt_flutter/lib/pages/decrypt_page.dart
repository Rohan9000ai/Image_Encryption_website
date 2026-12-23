import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../models/enc_file.dart';
import '../services/crypto_service.dart';
import '../services/file_service.dart';
import '../widgets/image_preview_card.dart';

const Color _green = Color(0xFF10B981);

class DecryptPage extends StatefulWidget {
  const DecryptPage({super.key});

  @override
  State<DecryptPage> createState() => _DecryptPageState();
}

class _DecryptPageState extends State<DecryptPage> {
  final CryptoService _crypto = CryptoService();
  final TextEditingController _passwordController = TextEditingController();

  Uint8List? _encBytes;
  String? _encName;

  Uint8List? _restoredBytes;
  String? _restoredName;
  String _restoredMime = 'unknown';

  bool _obscure = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  void _showMessage(String text, {bool error = false}) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(text),
        backgroundColor: error ? Colors.red.shade700 : _green,
        behavior: SnackBarBehavior.floating,
      ),
    );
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
      final bytes = await file.readAsBytes();
      setState(() {
        _encBytes = bytes;
        _encName = file.name;
        _error = null;
        _clearRestored();
      });
    } catch (_) {
      _showMessage('Could not read the selected file.', error: true);
    }
  }

  /// The name comes from the file header, so strip path characters.
  String _safeFileName(String name) {
    final cleaned = name.replaceAll(RegExp(r'[\\/]'), '_').trim();
    return cleaned.isEmpty ? 'decrypted_image' : cleaned;
  }

  Future<void> _decrypt() async {
    final data = _encBytes;
    if (data == null) return;

    final password = _passwordController.text;
    if (password.isEmpty) {
      setState(() => _error = 'Please enter the password.');
      return;
    }

    setState(() {
      _error = null;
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
      if (!mounted) return;
      setState(() {
        _restoredBytes = plain;
        _restoredName = name;
        _restoredMime = FileService.detectMimeType(plain) ?? 'unknown';
      });
      _passwordController.clear();

      await FileService.downloadBytes(plain, name);
      _showMessage('Image decrypted. Your file has been downloaded.');
    } on FormatException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } on DecryptionException {
      if (mounted) setState(() => _error = DecryptionException.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Decryption failed. Please try again.');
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

  Widget _buildCard() {
    final restored = _restoredBytes;
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: Colors.white24),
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
                  color: _green,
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
                      style: TextStyle(color: Colors.white70),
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
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _passwordController,
            obscureText: _obscure,
            enabled: !_busy,
            enableSuggestions: false,
            autocorrect: false,
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            onSubmitted: (_) => _decrypt(),
            decoration: InputDecoration(
              hintText: 'Enter the password used to encrypt this file',
              filled: true,
              fillColor: Colors.white10,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Colors.white24),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Colors.white24),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: _green, width: 2),
              ),
              suffixIcon: IconButton(
                tooltip: _obscure ? 'Show password' : 'Hide password',
                icon: Icon(
                  _obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                ),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.red.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.redAccent),
              ),
              child: Row(
                children: [
                  const Icon(Icons.error_outline, color: Colors.redAccent),
                  const SizedBox(width: 10),
                  Expanded(child: Text(_error!)),
                ],
              ),
            ),
          ],
          const SizedBox(height: 24),
          SizedBox(
            height: 52,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: _green,
                foregroundColor: Colors.white,
                disabledBackgroundColor: _green.withValues(alpha: 0.35),
                disabledForegroundColor: Colors.white60,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                textStyle: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              onPressed: (_encBytes == null || _busy) ? null : _decrypt,
              icon: _busy
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.lock_open_outlined),
              label: Text(_busy ? 'Decrypting...' : 'Decrypt Image'),
            ),
          ),
          if (restored != null) ...[
            const SizedBox(height: 24),
            const Text(
              'Restored image',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            ImagePreviewCard(
              bytes: restored,
              fileName: _restoredName ?? 'decrypted_image',
              mimeType: _restoredMime,
              onClear: () => setState(_clearRestored),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 48,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: _green),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () => FileService.downloadBytes(
                  restored,
                  _restoredName ?? 'decrypted_image',
                ),
                icon: const Icon(Icons.download),
                label: const Text('Download again'),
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
            Icon(Icons.enhanced_encryption_outlined, size: 40, color: _green),
            SizedBox(height: 12),
            Text('Click to select an encrypted file',
                style: TextStyle(fontWeight: FontWeight.w600)),
            SizedBox(height: 4),
            Text('.enc files only', style: TextStyle(color: Colors.white60)),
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
          const Icon(Icons.insert_drive_file_outlined, size: 40, color: _green),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _encName ?? 'encrypted file',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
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
                      _error = null;
                      _clearRestored();
                    }),
          ),
        ],
      ),
    );
  }
}