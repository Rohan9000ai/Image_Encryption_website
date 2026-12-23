import 'package:material_ui/material_ui.dart';

import '../models/enc_file.dart';
import '../services/crypto_service.dart';
import '../services/file_service.dart';
import '../widgets/image_preview_card.dart';

const Color _green = Color(0xFF10B981);

class EncryptPage extends StatefulWidget {
  const EncryptPage({super.key});

  @override
  State<EncryptPage> createState() => _EncryptPageState();
}

class _EncryptPageState extends State<EncryptPage> {
    static const int _minPasswordLength = 8;
  static const int _minDigits = 4;

  /// Returns a message listing the unmet rules, or null if the password is valid.
  static String? _validatePassword(String password) {
    final missing = <String>[];
    if (password.length < _minPasswordLength) {
      missing.add('at least $_minPasswordLength characters');
    }
    if (!RegExp(r'[A-Z]').hasMatch(password)) {
      missing.add('1 capital letter');
    }
    if (RegExp(r'[0-9]').allMatches(password).length < _minDigits) {
      missing.add('at least $_minDigits digits');
    }
    if (!RegExp(r'[^A-Za-z0-9\s]').hasMatch(password)) {
      missing.add('1 symbol (e.g. ! @ # %)');
    }
    if (missing.isEmpty) return null;
    return 'Password needs: ${missing.join(', ')}.';
  }

  final CryptoService _crypto = CryptoService();
  final TextEditingController _passwordController = TextEditingController();

  PickedImage? _image;
  bool _obscure = true;
  bool _busy = false;
  String? _passwordError;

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

  Future<void> _pickImage() async {
    try {
      final picked = await FileService.pickImage();
      if (picked == null) return; // user cancelled
      setState(() => _image = picked);
    } on FormatException catch (e) {
      _showMessage(e.message, error: true);
    } catch (_) {
      _showMessage('Could not open the file picker.', error: true);
    }
  }

  Future<void> _encrypt() async {
    final image = _image;
    if (image == null) return;

    final password = _passwordController.text;
    final problem = _validatePassword(password);
    if (problem != null) {
      setState(() => _passwordError = problem);
      return;
    }
    setState(() {
      _passwordError = null;
      _busy = true;
    });
    // Let the loading spinner paint before the heavy key derivation starts.
    await Future<void>.delayed(const Duration(milliseconds: 50));

    try {
      final salt = _crypto.generateSalt();
      final nonce = _crypto.generateNonce(); // new nonce for every encryption
      final header = EncFile.buildHeader(salt, nonce, image.name);

      final key = await _crypto.deriveKey(password, salt);
      final ciphertext =
          await _crypto.encrypt(image.bytes, key, nonce, aad: header);

      final encBytes = EncFile(
        salt: salt,
        nonce: nonce,
        originalFileName: image.name,
        ciphertext: ciphertext,
      ).toBytes();

      await FileService.downloadBytes(encBytes, '${image.name}.enc');

      if (!mounted) return;
      _passwordController.clear();
      _showMessage('Image encrypted. Your .enc file has been downloaded.');
    } catch (_) {
      _showMessage('Encryption failed. Please try again.', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildCard(),
              const SizedBox(height: 24),
              _buildPrivacyNote(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCard() {
    final image = _image;
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.08),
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
                child: const Icon(Icons.lock_outline, color: Colors.white),
              ),
              const SizedBox(width: 16),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Encrypt Images',
                      style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                    ),
                    Text(
                      'Secure your images with AES-256 encryption',
                      style: TextStyle(color: Colors.white70),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          if (image == null)
            _buildPickArea()
          else
            ImagePreviewCard(
              bytes: image.bytes,
              fileName: image.name,
              mimeType: image.mimeType,
              onClear: _busy ? () {} : () => setState(() => _image = null),
            ),
          const SizedBox(height: 24),
          const Text(
            'Encryption Password',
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
              if (_passwordError != null) setState(() => _passwordError = null);
            },
            onSubmitted: (_) => _encrypt(),
            decoration: InputDecoration(
              hintText: 'Min 8 chars, 1 capital, 4 digits, 1 symbol',
              errorText: _passwordError,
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
          const SizedBox(height: 8),
          const Text(
            'Use at least 8 characters, including 1 capital letter, 4 digits and 1 symbol',
            style: TextStyle(fontSize: 12, color: Colors.white60),
          ),
          const SizedBox(height: 24),
          SizedBox(
            height: 52,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: _green,
                foregroundColor: Colors.white,
                disabledBackgroundColor: _green.withOpacity(0.35),
                disabledForegroundColor: Colors.white60,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                textStyle: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              onPressed: (image == null || _busy) ? null : _encrypt,
              icon: _busy
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.lock_outline),
              label: Text(_busy ? 'Encrypting...' : 'Encrypt Image'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPickArea() {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: _busy ? null : _pickImage,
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
            Icon(Icons.add_photo_alternate_outlined, size: 40, color: _green),
            SizedBox(height: 12),
            Text('Click to select an image',
                style: TextStyle(fontWeight: FontWeight.w600)),
            SizedBox(height: 4),
            Text('PNG or JPEG', style: TextStyle(color: Colors.white60)),
          ],
        ),
      ),
    );
  }

  Widget _buildPrivacyNote() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white12),
      ),
      child: const Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.shield_outlined, size: 18, color: _green),
              SizedBox(width: 8),
              Text('Your privacy is our priority',
                  style: TextStyle(fontWeight: FontWeight.w600)),
            ],
          ),
          SizedBox(height: 8),
          Text(
            'All encryption and decryption happens locally in your browser. '
            'Your files and passwords never leave your device.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white70),
          ),
        ],
      ),
    );
  }
}