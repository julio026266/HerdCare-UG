// HerdCare UG look and feel.
//
// Built for farmers outdoors in bright sun on low-cost Android phones:
// - Atkinson Hyperlegible (made for low vision) so l / I / 1 and 0 / O never get confused.
// - High-contrast ink on a cool off-white; pasture green for actions; millet gold for
//   "where you are"; red only for emergencies.
// - One colour per kind of animal, used everywhere (lists, tasks, charts). The animal's
//   name is always written beside its colour, so colour is never the only clue.
//   The six colours were checked with a colour-blindness validator (all checks pass;
//   gold is light on the background, so it is always paired with a text label).
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

// Logo (HerdCareMark) and animal icons (SpeciesIcon, SpeciesBadge) live in brand.dart.
export 'brand.dart';

class AppColors {
  static const pasture = Color(0xFF1E5A3C); // primary actions, headers
  static const pastureSoft = Color(0xFFDCEBDF); // selected / tinted surfaces
  static const millet = Color(0xFFE3A41B); // highlight (selected tab, today)
  static const milletSoft = Color(0xFFF7E3B2);
  static const emergency = Color(0xFFB3261E); // emergencies and danger only
  static const surface = Color(0xFFF5F7F2); // app background (cool, not cream)
  static const card = Color(0xFFFFFFFF);
  static const ink = Color(0xFF14201A);
  static const inkSoft = Color(0xFF4D5A52);
  static const line = Color(0xFFD5DCD3);
}

/// Animal group colours (validated order: brown, gold, pink, green, blue, teal).
class SpeciesColors {
  static const cattle = Color(0xFF9A5518); // cattle brown
  static const poultry = Color(0xFFC98A00); // millet gold
  static const pigs = Color(0xFFD0527F);
  static const goatsSheep = Color(0xFF4E8F1E); // pasture green
  static const rabbits = Color(0xFF4A63D0);
  static const pets = Color(0xFF00918A);
}

Color speciesColor(String? species) => switch (species) {
      'Cattle' => SpeciesColors.cattle,
      'Broilers' || 'Layers' || 'Poultry' || 'Local chicken' || 'Improved chicken' || 'Turkey' || 'Duck' || 'Guinea fowl' =>
        SpeciesColors.poultry,
      'Pig' => SpeciesColors.pigs,
      'Goat' || 'Sheep' => SpeciesColors.goatsSheep,
      'Rabbit' => SpeciesColors.rabbits,
      'Dog' || 'Cat' => SpeciesColors.pets,
      _ => AppColors.inkSoft,
    };

class AppTheme {
  static ThemeData get light {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.pasture,
      brightness: Brightness.light,
    ).copyWith(
      primary: AppColors.pasture,
      onPrimary: Colors.white,
      primaryContainer: AppColors.pastureSoft,
      onPrimaryContainer: AppColors.ink,
      secondary: AppColors.millet,
      onSecondary: AppColors.ink,
      secondaryContainer: AppColors.milletSoft,
      onSecondaryContainer: AppColors.ink,
      error: AppColors.emergency,
      surface: AppColors.surface,
      onSurface: AppColors.ink,
      onSurfaceVariant: AppColors.inkSoft,
      outline: const Color(0xFF8A968D),
      outlineVariant: AppColors.line,
      surfaceContainerLowest: AppColors.card,
      surfaceContainerLow: AppColors.card,
      surfaceContainer: const Color(0xFFEEF2EC),
      surfaceContainerHigh: const Color(0xFFE7ECE5),
    );

    // Type scale (body 16, readable outdoors). Falls back to the system font if the
    // font cannot be fetched yet (first start without internet).
    final base = ThemeData(useMaterial3: true, colorScheme: scheme).textTheme;
    TextTheme text;
    try {
      text = GoogleFonts.getTextTheme('Atkinson Hyperlegible', base);
    } catch (_) {
      text = base;
    }
    text = text.copyWith(
      headlineMedium: text.headlineMedium?.copyWith(fontSize: 28, fontWeight: FontWeight.w700, height: 1.15),
      headlineSmall: text.headlineSmall?.copyWith(fontSize: 24, fontWeight: FontWeight.w700, height: 1.2),
      titleLarge: text.titleLarge?.copyWith(fontSize: 21, fontWeight: FontWeight.w700),
      titleMedium: text.titleMedium?.copyWith(fontSize: 17, fontWeight: FontWeight.w700),
      titleSmall: text.titleSmall?.copyWith(fontSize: 15, fontWeight: FontWeight.w700),
      bodyLarge: text.bodyLarge?.copyWith(fontSize: 17, height: 1.4),
      bodyMedium: text.bodyMedium?.copyWith(fontSize: 16, height: 1.4),
      bodySmall: text.bodySmall?.copyWith(fontSize: 14, height: 1.35, color: AppColors.inkSoft),
      labelLarge: text.labelLarge?.copyWith(fontSize: 16, fontWeight: FontWeight.w700),
    ).apply(bodyColor: AppColors.ink, displayColor: AppColors.ink);

    const r12 = BorderRadius.all(Radius.circular(12));
    const r16 = BorderRadius.all(Radius.circular(16));

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.surface,
      textTheme: text,
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 1,
        titleTextStyle: text.titleLarge,
      ),
      // Flat cards with a fine outline: hierarchy comes from spacing and type, not shadows.
      cardTheme: const CardThemeData(
        color: AppColors.card,
        elevation: 0,
        margin: EdgeInsets.symmetric(vertical: 5),
        shape: RoundedRectangleBorder(borderRadius: r16, side: BorderSide(color: AppColors.line)),
        clipBehavior: Clip.antiAlias,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 52),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          shape: const RoundedRectangleBorder(borderRadius: r12),
          textStyle: text.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 52),
          padding: const EdgeInsets.symmetric(horizontal: 18),
          foregroundColor: AppColors.pasture,
          side: const BorderSide(color: AppColors.pasture, width: 1.5),
          shape: const RoundedRectangleBorder(borderRadius: r12),
          textStyle: text.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.pasture,
          minimumSize: const Size(48, 44),
          textStyle: text.labelLarge,
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppColors.pasture,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: r16),
      ),
      inputDecorationTheme: const InputDecorationTheme(
        filled: true,
        fillColor: AppColors.card,
        border: OutlineInputBorder(borderRadius: r12, borderSide: BorderSide(color: AppColors.line)),
        enabledBorder: OutlineInputBorder(borderRadius: r12, borderSide: BorderSide(color: AppColors.line)),
        focusedBorder: OutlineInputBorder(borderRadius: r12, borderSide: BorderSide(color: AppColors.pasture, width: 2)),
        contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.card,
        side: const BorderSide(color: AppColors.line),
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(10))),
        labelStyle: text.bodyMedium?.copyWith(fontSize: 14),
      ),
      listTileTheme: const ListTileThemeData(
        contentPadding: EdgeInsets.symmetric(horizontal: 12),
        minVerticalPadding: 10,
        iconColor: AppColors.inkSoft,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.card,
        indicatorColor: AppColors.milletSoft,
        surfaceTintColor: Colors.transparent,
        height: 72,
        labelTextStyle: WidgetStatePropertyAll(text.labelMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w700)),
        iconTheme: const WidgetStatePropertyAll(IconThemeData(color: AppColors.ink)),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          selectedBackgroundColor: AppColors.pastureSoft,
          selectedForegroundColor: AppColors.ink,
          side: const BorderSide(color: AppColors.line),
          textStyle: text.labelLarge?.copyWith(fontSize: 14),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
      dividerTheme: const DividerThemeData(color: AppColors.line, space: 24),
      dialogTheme: const DialogThemeData(
        backgroundColor: AppColors.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(20))),
      ),
    );
  }
}

/// Coloured strip that marks which kind of animal a card is about.
class SpeciesStrip extends StatelessWidget {
  final String? species;
  final double height;
  const SpeciesStrip(this.species, {super.key, this.height = 44});

  @override
  Widget build(BuildContext context) => Container(
        width: 5,
        height: height,
        decoration: BoxDecoration(color: speciesColor(species), borderRadius: BorderRadius.circular(3)),
      );
}
