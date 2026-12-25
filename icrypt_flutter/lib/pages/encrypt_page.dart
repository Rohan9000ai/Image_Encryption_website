import 'package:material_ui/material_ui.dart';

import '../main.dart' show AppColors;
import '../models/enc_file.dart';
import '../services/crypto_service.dart';
import '../services/file_service.dart';
import '../widgets/action_button.dart';
import '../widgets/image_preview_card.dart';

class EncryptPage extends StatefulWidget {
  const EncryptPage({super.key});

  @override
  State<EncryptPage> createState() => _EncryptPageState();
}

class _EncryptPageState extends State<EncryptPage> {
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

  /// Each rule with whether [p] satisfies it.
  static List<(String, bool)> _rules(String p) => [
        ('At least 8 characters', p.length >= 8),
        ('1 capital letter', RegExp(r'[A-Z]').hasMatch(p)),
        ('At least 4 digits', RegExp(r'[0-9]').allMatches(p).length >= 4),
        ('1 symbol (e.g. ! @ # %)', RegExp(r'[^A-Za-z0-9\s]').hasMatch(p)),
      ];

  Future<void> _pickImage() async {
    try {
      final picked = await FileService.pickImage();
      if (picked == null) return; // user cancelled
      setState(() => _image = picked);
    } on FormatException catch (e) {
      if (mounted) showAppSnackBar(context, e.message, error: true);
    } catch (_) {
      if (mounted) {
        showAppSnackBar(context, 'Could not open the file picker.', error: true);
      }
    }
  }

  Future<void> _encrypt() async {
    if (_busy) return;
    final image = _image;
    if (image == null) return;

    final password = _passwordController.text;
    if (!_rules(password).every((rule) => rule.$2)) {
      setState(() => _passwordError = 'Password does not meet all requirements.');
      return;
    }
    setState(() {
      _passwordError = null;
      _busy = true;
    });
    // Let the spinner paint before the heavy key derivation starts.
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
      // Clean up temporary state after success.
      setState(() {
        _image = null;
        _passwordController.clear();
      });
      showAppSnackBar(context, 'Image encrypted. Your .enc file has been downloaded.');
    } catch (_) {
      if (mounted) {
        showAppSnackBar(context, 'Encryption failed. Please try again.', error: true);
      }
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
    final rules = _rules(_passwordController.text);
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
                      style: TextStyle(fontSize: 14, color: Colors.white70),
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
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _passwordController,
            obscureText: _obscure,
            enabled: !_busy,
            enableSuggestions: false,
            autocorrect: false,
            onChanged: (_) => setState(() => _passwordError = null),
            onSubmitted: (_) => _encrypt(),
            decoration: InputDecoration(
              hintText: 'Enter a strong password',
              errorText: _passwordError,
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
          const SizedBox(height: 12),
          Wrap(
            spacing: 16,
            runSpacing: 6,
            children: [
              for (final rule in rules)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      rule.$2 ? Icons.check_circle : Icons.radio_button_unchecked,
                      size: 16,
                      color: rule.$2 ? AppColors.accent : Colors.white38,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      rule.$1,
                      style: TextStyle(
                        fontSize: 12,
                        color: rule.$2 ? AppColors.accent : Colors.white60,
                      ),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 24),
          ActionButton(
            label: 'Encrypt Image',
            busyLabel: 'Encrypting...',
            icon: Icons.lock_outline,
            busy: _busy,
            onPressed: image == null ? null : _encrypt,
          ),
        ],
      ),
    );
  }

  OutlineInputBorder _border(Color color, {double width = 1}) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: color, width: width),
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
            Icon(Icons.add_photo_alternate_outlined, size: 40, color: AppColors.accent),
            SizedBox(height: 12),
            Text('Click to select an image',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
            SizedBox(height: 4),
            Text('PNG or JPEG, up to 20 MB',
                style: TextStyle(fontSize: 13, color: Colors.white60)),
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
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white12),
      ),
      child: const Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.shield_outlined, size: 18, color: AppColors.accent),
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
            style: TextStyle(fontSize: 13, color: Colors.white70),
          ),
        ],
      ),
    );
  }
}