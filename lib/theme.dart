import 'package:material_ui/material_ui.dart';

const ivory = Color(0xFFF6F1E8);
const paper = Color(0xFFFFFDF8);
const charcoal = Color(0xFF2A2A24);
const taupe = Color(0xFF7A7368);
const line = Color(0xFFE4DCCF);
const sand = Color(0xFFE8DED0);
const leaf = Color(0xFF2F6B4F);
const leafDark = Color(0xFF1E4A36);
const champagne = Color(0xFFC4A56B);
const clay = Color(0xFF9E514B);

ThemeData locentraTheme() {
  const radius = BorderRadius.all(Radius.circular(18));
  return ThemeData(
    useMaterial3: true,
    scaffoldBackgroundColor: ivory,
    colorScheme: ColorScheme.fromSeed(
      seedColor: leaf,
      surface: ivory,
      primary: leafDark,
    ),
    fontFamily: 'Roboto',
    visualDensity: VisualDensity.standard,
    textTheme: const TextTheme(
      bodyLarge: TextStyle(color: charcoal, fontSize: 15, height: 1.4),
      bodyMedium: TextStyle(color: charcoal, fontSize: 14, height: 1.4),
      bodySmall: TextStyle(color: taupe, fontSize: 12, height: 1.35),
      titleLarge: TextStyle(
        color: charcoal,
        fontFamily: 'Georgia',
        fontSize: 24,
        fontWeight: FontWeight.w500,
      ),
      titleMedium: TextStyle(
        color: charcoal,
        fontSize: 16,
        fontWeight: FontWeight.w700,
      ),
      labelLarge: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: ivory,
      foregroundColor: charcoal,
      elevation: 0,
    ),
    dividerColor: line,
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: paper,
      indicatorColor: Color(0xFFDCE6D7),
      labelTextStyle: WidgetStatePropertyAll(
        TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
      ),
      height: 72,
      elevation: 2,
      indicatorShape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(16)),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: leafDark,
        foregroundColor: paper,
        elevation: 0,
        shape: const RoundedRectangleBorder(borderRadius: radius),
        minimumSize: const Size(0, 52),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: leafDark,
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: leafDark,
        side: const BorderSide(color: line),
        shape: const RoundedRectangleBorder(borderRadius: radius),
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: paper,
      hintStyle: const TextStyle(color: Color(0xFF9A9388), fontSize: 13),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      constraints: const BoxConstraints(minHeight: 54),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: leaf, width: 1.4),
      ),
    ),
    chipTheme: ChipThemeData(
      selectedColor: charcoal,
      backgroundColor: paper,
      side: const BorderSide(color: line),
      labelStyle: const TextStyle(fontSize: 11, color: taupe),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
  );
}
