import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:plant_pal/screens/splash_screen.dart';

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final baseTheme = ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: Colors.green),
      useMaterial3: true,
    );
    final snigletTextTheme = GoogleFonts.snigletTextTheme(baseTheme.textTheme);
    final styledTextTheme = snigletTextTheme.copyWith(
      displayLarge: snigletTextTheme.displayLarge?.copyWith(fontWeight: FontWeight.w800),
      displayMedium: snigletTextTheme.displayMedium?.copyWith(fontWeight: FontWeight.w800),
      displaySmall: snigletTextTheme.displaySmall?.copyWith(fontWeight: FontWeight.w800),
      headlineLarge: snigletTextTheme.headlineLarge?.copyWith(fontWeight: FontWeight.w800),
      headlineMedium: snigletTextTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800),
      headlineSmall: snigletTextTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
      titleLarge: snigletTextTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
      titleMedium: snigletTextTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
      titleSmall: snigletTextTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
      bodyLarge: snigletTextTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w400),
      bodyMedium: snigletTextTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w400),
      bodySmall: snigletTextTheme.bodySmall?.copyWith(fontWeight: FontWeight.w400),
      labelLarge: snigletTextTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
      labelMedium: snigletTextTheme.labelMedium?.copyWith(fontWeight: FontWeight.w600),
      labelSmall: snigletTextTheme.labelSmall?.copyWith(fontWeight: FontWeight.w400),
    );

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: baseTheme.copyWith(
        textTheme: styledTextTheme,
        primaryTextTheme: styledTextTheme,
        appBarTheme: AppBarTheme(
          titleTextStyle: GoogleFonts.sniglet(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: Colors.green[800],
          ),
        ),
        bottomNavigationBarTheme: BottomNavigationBarThemeData(
          selectedLabelStyle: GoogleFonts.sniglet(fontWeight: FontWeight.w700),
          unselectedLabelStyle: GoogleFonts.sniglet(fontWeight: FontWeight.w400),
        ),
      ),
      home: SplashScreen(),
    );
  }
}

void main() {
  runApp(const MyApp());
}