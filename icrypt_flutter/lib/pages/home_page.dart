import 'package:material_ui/material_ui.dart';

import 'decrypt_page.dart';
import 'encrypt_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _selected = 0;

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
              onSelectionChanged: (value) =>
                  setState(() => _selected = value.first),
              style: SegmentedButton.styleFrom(
                backgroundColor: Colors.white10,
                foregroundColor: Colors.white70,
                selectedBackgroundColor: const Color(0xFF10B981),
                selectedForegroundColor: Colors.white,
                side: const BorderSide(color: Colors.white24),
                padding: const EdgeInsets.symmetric(horizontal: 24),
              ),
            ),
            const SizedBox(height: 32),
            Expanded(
              child: IndexedStack(
                index: _selected,
                children: const [EncryptPage(), DecryptPage()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}