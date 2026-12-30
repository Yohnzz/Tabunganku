import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/theme_provider.dart';

class ThemeToggleButton extends StatelessWidget {
  const ThemeToggleButton({super.key});

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();
    final c = AppColors.of(context);
    final isDark = themeProvider.isDark;

    return IconButton(
      tooltip: isDark ? 'Ganti ke Light Mode' : 'Ganti ke Dark Mode',
      onPressed: themeProvider.toggleTheme,
      style: IconButton.styleFrom(
        minimumSize: const Size(44, 44),
        backgroundColor: c.surfaceSubtle,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: c.border),
        ),
      ),
      icon: Icon(
        isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
        size: 20,
        color: c.textPrimary,
      ),
    );
  }
}
