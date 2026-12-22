import 'package:material_ui/material_ui.dart';

import '../services/file_service.dart';
import '../widgets/image_preview_card.dart';

class EncryptPage extends StatefulWidget {
  const EncryptPage({super.key});

  @override
  State<EncryptPage> createState() => _EncryptPageState();
}

class _EncryptPageState extends State<EncryptPage> {
  PickedImage? _image;
  String? _error;

  Future<void> _pick() async {
    try {
      final picked = await FileService.pickImage();
      if (picked == null) return; // user cancelled
      setState(() {
        _image = picked;
        _error = null;
      });
    } on FormatException catch (e) {
      setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_image != null) ...[
                ImagePreviewCard(
                  bytes: _image!.bytes,
                  fileName: _image!.name,
                  mimeType: _image!.mimeType,
                  onClear: () => setState(() => _image = null),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  icon: const Icon(Icons.download),
                  label: const Text('Download (test)'),
                  onPressed: () =>
                      FileService.downloadBytes(_image!.bytes, _image!.name),
                ),
                const SizedBox(height: 8),
              ],
              FilledButton.icon(
                icon: const Icon(Icons.image_outlined),
                label: const Text('Select image'),
                onPressed: _pick,
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.redAccent),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}