import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

class ImagePreviewCard extends StatelessWidget {
  const ImagePreviewCard({
    super.key,
    required this.bytes,
    required this.fileName,
    required this.mimeType,
    required this.onClear,
  });

  final Uint8List bytes;
  final String fileName;
  final String mimeType;
  final VoidCallback onClear;

  String get _sizeText {
    final mb = bytes.length / (1024 * 1024);
    if (mb >= 0.01) return '${mb.toStringAsFixed(2)} MB';
    return '${(bytes.length / 1024).toStringAsFixed(1)} KB';
  }

  @override
  Widget build(BuildContext context) {
    const muted = TextStyle(fontSize: 13, color: Colors.white60);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white10,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white12),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.memory(
              bytes,
              width: 88,
              height: 88,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const SizedBox(
                width: 88,
                height: 88,
                child: Icon(Icons.broken_image_outlined),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  fileName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text('Size: $_sizeText', style: muted),
                const SizedBox(height: 4),
                Text('Type: $mimeType', style: muted),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Remove image',
            icon: const Icon(Icons.close, color: Colors.white70),
            onPressed: onClear,
          ),
        ],
      ),
    );
  }
}