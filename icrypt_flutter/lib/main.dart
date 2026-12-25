import 'package:material_ui/material_ui.dart';

import 'pages/home_page.dart';
import 'dart:async';
import 'package:flutter/widgets.dart';

void main() {
  runZonedGuarded(() {
    WidgetsFlutterBinding.ensureInitialized();
    runApp(const IcryptApp());
  }, (error, stack) {
    // Log only the error type, never passwords or file contents.
    debugPrint('Unhandled error: ${error.runtimeType}');
  });
}

class AppColors {
  static const gradientStart = Color(0xFF2A1A4A);
  static const gradientMiddle = Color(0xFF581C87);
  static const gradientEnd = Color(0xFF111827);
  static const accent = Color(0xFF10B981);
}

class IcryptApp extends StatelessWidget {
  const IcryptApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'iCrypt',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.gradientMiddle,
          brightness: Brightness.dark,
        ).copyWith(primary: AppColors.accent, onPrimary: Colors.white),
        scaffoldBackgroundColor: Colors.transparent,
      ),
      // Paints the gradient behind every screen.
      builder: (context, child) => DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppColors.gradientStart,
              AppColors.gradientMiddle,
              AppColors.gradientEnd,
            ],
          ),
        ),
        child: child,
      ),
      home: const HomePage(),
    );
  }
}