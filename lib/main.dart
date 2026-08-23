import 'package:flutter/material.dart';

import 'screens/home_screen.dart';

void main() {
  runApp(const CoolRouteTokyoApp());
}

class CoolRouteTokyoApp extends StatelessWidget {
  const CoolRouteTokyoApp({super.key});

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF0B7285);
    final colorScheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: Brightness.light,
    );
    return MaterialApp(
      title: 'CoolRoute Tokyo',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: colorScheme,
        scaffoldBackgroundColor: const Color(0xFFF7F8FA),
        fontFamilyFallback: const [
          'Noto Sans JP',
          'Yu Gothic',
          'Hiragino Kaku Gothic ProN',
          'Meiryo',
        ],
        appBarTheme: AppBarTheme(
          backgroundColor: colorScheme.surface,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          centerTitle: false,
          titleSpacing: 4,
          iconTheme: IconThemeData(color: colorScheme.primary),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size(48, 48),
            textStyle: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 44),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            minimumSize: const Size(0, 44),
          ),
        ),
        snackBarTheme: SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
        dividerTheme: DividerThemeData(color: colorScheme.outlineVariant),
      ),
      home: const HomeScreen(),
    );
  }
}
