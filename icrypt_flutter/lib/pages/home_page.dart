import 'package:material_ui/material_ui.dart';

import '../main.dart' show AppColors;
import 'decrypt_page.dart';
import 'encrypt_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _selected = 0;

  // Changing a page's key throws away its State, which clears the selected
  // file, the typed password and any restored image.
  int _encryptGeneration = 0;
  int _decryptGeneration = 0;

  void _onToggle(int next) {
    if (next == _selected) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    setState(() {
      if (_selected == 0) {
        _encryptGeneration++;
      } else {
        _decryptGeneration++;
      }
      _selected = next;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 16),
            SegmentedButton<int>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: 0,
                  icon: Icon(Icons.lock_outline),
                  label: Text('Encrypt'),
                ),
                ButtonSegment(
                  value: 1,
                  icon: Icon(Icons.lock_open_outlined),
                  label: Text('Decrypt'),
                ),
              ],
              selected: {_selected},
              onSelectionChanged: (value) => _onToggle(value.first),
              style: SegmentedButton.styleFrom(
                backgroundColor: Colors.white10,
                foregroundColor: Colors.white70,
                selectedBackgroundColor: AppColors.accent,
                selectedForegroundColor: Colors.white,
                side: const BorderSide(color: Colors.white24),
                padding: const EdgeInsets.symmetric(horizontal: 24),
              ),
            ),
            const SizedBox(height: 32),
            Expanded(
              child: IndexedStack(
                index: _selected,
                children: [
                  EncryptPage(key: ValueKey('encrypt-$_encryptGeneration')),
                  DecryptPage(key: ValueKey('decrypt-$_decryptGeneration')),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}