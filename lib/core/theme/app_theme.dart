import 'package:flutter/material.dart';

class AppColors {
  final Color background;
  final Color surface;
  final Color surfaceSubtle;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;
  final Color brand;
  final Color onBrand;
  final Color brandSoft;
  final Color accent;
  final Color accentSoft;
  final Color income;
  final Color incomeSoft;
  final Color expense;
  final Color expenseSoft;

  const AppColors({
    required this.background,
    required this.surface,
    required this.surfaceSubtle,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.brand,
    required this.onBrand,
    required this.brandSoft,
    required this.accent,
    required this.accentSoft,
    required this.income,
    required this.incomeSoft,
    required this.expense,
    required this.expenseSoft,
  });

  static const light = AppColors(
    background: Color(0xFFF7F6F2),
    surface: Color(0xFFFFFFFF),
    surfaceSubtle: Color(0xFFEFEDE6),
    border: Color(0xFFE0DDD3),
    textPrimary: Color(0xFF141A18),
    textSecondary: Color(0xFF535D58),
    brand: Color(0xFF0F5132),
    onBrand: Color(0xFFFFFFFF),
    brandSoft: Color(0xFFE6F2EC),
    accent: Color(0xFFB45309),
    accentSoft: Color(0xFFFEF3C7),
    income: Color(0xFF15803D),
    incomeSoft: Color(0xFFDCFCE7),
    expense: Color(0xFFBE123C),
    expenseSoft: Color(0xFFFFE4E6),
  );

  static const dark = AppColors(
    background: Color(0xFF0E1412),
    surface: Color(0xFF17201D),
    surfaceSubtle: Color(0xFF202B27),
    border: Color(0xFF2A3833),
    textPrimary: Color(0xFFF1F5F3),
    textSecondary: Color(0xFF9BA8A2),
    brand: Color(0xFF34D399),
    onBrand: Color(0xFF06281B),
    brandSoft: Color(0xFF123528),
    accent: Color(0xFFFBBF24),
    accentSoft: Color(0xFF332609),
    income: Color(0xFF4ADE80),
    incomeSoft: Color(0xFF11301D),
    expense: Color(0xFFFB7185),
    expenseSoft: Color(0xFF35141E),
  );

  static AppColors of(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark ? dark : light;
  }
}

class AppTheme {
  static ThemeData buildLight() => _build(AppColors.light, Brightness.light);
  static ThemeData buildDark() => _build(AppColors.dark, Brightness.dark);

  static ThemeData _build(AppColors c, Brightness brightness) {
    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
    );

    return base.copyWith(
      scaffoldBackgroundColor: c.background,
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: c.brand,
        onPrimary: c.onBrand,
        secondary: c.accent,
        onSecondary: brightness == Brightness.dark ? const Color(0xFF1F1604) : Colors.white,
        error: c.expense,
        onError: brightness == Brightness.dark ? const Color(0xFF2B0711) : Colors.white,
        surface: c.surface,
        onSurface: c.textPrimary,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: c.background,
        foregroundColor: c.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: c.textPrimary,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      cardTheme: CardThemeData(
        color: c.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: c.border, width: 1),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: c.border,
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.surfaceSubtle,
        labelStyle: TextStyle(color: c.textSecondary, fontSize: 14),
        hintStyle: TextStyle(color: c.textSecondary, fontSize: 14),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: c.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: c.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: c.brand, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: c.expense),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: c.brand,
          foregroundColor: c.onBrand,
          elevation: 0,
          minimumSize: const Size(44, 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: c.textPrimary,
          minimumSize: const Size(44, 48),
          side: BorderSide(color: c.border),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: c.brand,
          minimumSize: const Size(44, 44),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: c.surface,
        indicatorColor: c.brandSoft,
        surfaceTintColor: Colors.transparent,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? c.brand : c.textSecondary,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: selected ? c.brand : c.textSecondary,
          );
        }),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }
}
