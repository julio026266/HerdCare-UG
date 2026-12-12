// HerdCare UG look and feel.
//
// Built for farmers outdoors in bright sun on low-cost Android phones:
// - Atkinson Hyperlegible (made for low vision) for all text, so l / I / 1 and 0 / O never get
//   confused; Lexend for headings and screen titles.
// - Logo green (#007033) for farm actions on a pale mint background, with content on white
//   cards; gold for "due today"; red only for emergencies.
// - Violet-blue for everything about the vet: the vet dashboard, chat with the vet, the
//   Veterinarian button. Farmers and vets can tell at a glance which side of the app they are in.
// - The logo appears faintly behind the start screen, in the green header of the Today screen
//   and in empty lists, never behind tasks or records.
// - One colour per kind of animal, used everywhere (lists, tasks, charts). The animal's
//   name is always written beside its colour, so colour is never the only clue.
//   The six colours were checked with a colour-blindness validator (all checks pass;
//   gold is light on the background, so it is always paired with a text label).
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

// Logo (HerdCareMark) and animal icons (SpeciesIcon, SpeciesBadge) live in brand.dart.
export 'brand.dart';

class AppColors {
  static const pasture = Color(0xFF007033); // logo green: farm actions, headers
  static const pastureDark = Color(0xFF0A4A26); // text on pale green
  static const pastureSoft = Color(0xFFD2E8D8); // selected / tinted surfaces
  static const millet = Color(0xFFF2B41C); // gold: due today, highlights
  static const milletSoft = Color(0xFFFCEFC7);
  static const milletInk = Color(0xFF6B4A00); // text on pale gold
  static const emergency = Color(0xFFC62828); // emergencies and danger only
  static const surface = Color(0xFFEEF6EF); // app background: pale mint
  static const card = Color(0xFFFFFFFF);
  static const ink = Color(0xFF12261B);
  static const inkSoft = Color(0xFF46574C);
  static const line = Color(0xFFD3DED6);

  // The vet side of the app.
  static const vet = Color(0xFF4338CA); // violet-blue
  static const vetSoft = Color(0xFFECEBFC); // lavender chips and buttons
  static const vetInk = Color(0xFF2E2A8C); // text on lavender
  static const vetSurface = Color(0xFFF2F2FB); // vet dashboard background
  static const vetLine = Color(0xFFD9D7F2);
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
  /// Farmers and workers: logo green on mint.
  static ThemeData get light => _build(
        primary: AppColors.pasture,
        primarySoft: AppColors.pastureSoft,
        primaryInk: AppColors.pastureDark,
        background: AppColors.surface,
        line: AppColors.line,
      );

  /// The vet dashboard: violet-blue on pale lavender (green stays for farm records).
  static ThemeData get vet => _build(
        primary: AppColors.vet,
        primarySoft: AppColors.vetSoft,
        primaryInk: AppColors.vetInk,
        background: AppColors.vetSurface,
        line: AppColors.vetLine,
      );

  static ThemeData _build({
    required Color primary,
    required Color primarySoft,
    required Color primaryInk,
    required Color background,
    required Color line,
  }) {
    final scheme = ColorScheme.fromSeed(
      seedColor: primary,
      brightness: Brightness.light,
    ).copyWith(
      primary: primary,
      onPrimary: Colors.white,
      primaryContainer: primarySoft,
      onPrimaryContainer: primaryInk,
      secondary: AppColors.millet,
      onSecondary: AppColors.ink,
      secondaryContainer: AppColors.milletSoft,
      onSecondaryContainer: AppColors.ink,
      error: AppColors.emergency,
      surface: background,
      onSurface: AppColors.ink,
      onSurfaceVariant: AppColors.inkSoft,
      outline: const Color(0xFF8A968D),
      outlineVariant: line,
      surfaceContainerLowest: AppColors.card,
      surfaceContainerLow: AppColors.card,
      surfaceContainer: Color.alphaBlend(primary.withValues(alpha: 0.06), background),
      surfaceContainerHigh: Color.alphaBlend(primary.withValues(alpha: 0.10), background),
    );

    // Type scale (body 16, readable outdoors). Falls back to the system font if the
    // font cannot be fetched yet (first start without internet).
    final base = ThemeData(useMaterial3: true, colorScheme: scheme).textTheme;
    // Atkinson on every style, one TextStyle at a time. (GoogleFonts.getTextTheme returns a
    // TextTheme from the separate material_ui package on Flutter 3.50+, which does not fit ThemeData.)
    TextStyle? body(TextStyle? t) {
      if (t == null) return null;
      try {
        return GoogleFonts.getFont('Atkinson Hyperlegible', textStyle: t);
      } catch (_) {
        return t;
      }
    }

    TextTheme text = base.copyWith(
      displayLarge: body(base.displayLarge),
      displayMedium: body(base.displayMedium),
      displaySmall: body(base.displaySmall),
      headlineLarge: body(base.headlineLarge),
      headlineMedium: body(base.headlineMedium),
      headlineSmall: body(base.headlineSmall),
      titleLarge: body(base.titleLarge),
      titleMedium: body(base.titleMedium),
      titleSmall: body(base.titleSmall),
      bodyLarge: body(base.bodyLarge),
      bodyMedium: body(base.bodyMedium),
      bodySmall: body(base.bodySmall),
      labelLarge: body(base.labelLarge),
      labelMedium: body(base.labelMedium),
      labelSmall: body(base.labelSmall),
    );
    // Headings and screen titles in Lexend (friendly, very readable); everything else Atkinson.
    TextStyle? heading(TextStyle? t) {
      if (t == null) return null;
      try {
        return GoogleFonts.lexend(textStyle: t);
      } catch (_) {
        return t;
      }
    }

    text = text.copyWith(
      headlineMedium: heading(text.headlineMedium?.copyWith(fontSize: 27, fontWeight: FontWeight.w600, height: 1.15)),
      headlineSmall: heading(text.headlineSmall?.copyWith(fontSize: 23, fontWeight: FontWeight.w600, height: 1.2)),
      titleLarge: heading(text.titleLarge?.copyWith(fontSize: 20, fontWeight: FontWeight.w600)),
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
      scaffoldBackgroundColor: background,
      textTheme: text,
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: AppColors.ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 1,
        titleTextStyle: text.titleLarge,
      ),
      // Flat cards with a fine outline: hierarchy comes from spacing and type, not shadows.
      cardTheme: CardThemeData(
        color: AppColors.card,
        elevation: 0,
        margin: const EdgeInsets.symmetric(vertical: 5),
        shape: RoundedRectangleBorder(borderRadius: r16, side: BorderSide(color: line)),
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
          foregroundColor: primary,
          side: BorderSide(color: primary, width: 1.5),
          shape: const RoundedRectangleBorder(borderRadius: r12),
          textStyle: text.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: primary,
          minimumSize: const Size(48, 44),
          textStyle: text.labelLarge,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: primary,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: r16),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.card,
        border: OutlineInputBorder(borderRadius: r12, borderSide: BorderSide(color: line)),
        enabledBorder: OutlineInputBorder(borderRadius: r12, borderSide: BorderSide(color: line)),
        focusedBorder: OutlineInputBorder(borderRadius: r12, borderSide: BorderSide(color: primary, width: 2)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.card,
        selectedColor: primarySoft,
        side: BorderSide(color: line),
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
        indicatorColor: primarySoft,
        surfaceTintColor: Colors.transparent,
        height: 72,
        labelTextStyle: WidgetStatePropertyAll(text.labelMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w700)),
        iconTheme: const WidgetStatePropertyAll(IconThemeData(color: AppColors.ink)),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          selectedBackgroundColor: primarySoft,
          selectedForegroundColor: primaryInk,
          side: BorderSide(color: line),
          textStyle: text.labelLarge?.copyWith(fontSize: 14),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
      dividerTheme: DividerThemeData(color: line, space: 24),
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

// ---------------------------------------------------------------- logo in the background

/// The faint round logo used behind the start screen, in green headers and in empty lists.
const _emblem = 'assets/brand/herdcare_emblem.png';

/// Puts the round logo, very faint and large, behind [child] (for the start screen).
class LogoWatermark extends StatelessWidget {
  final Widget child;
  final double opacity;
  const LogoWatermark({super.key, required this.child, this.opacity = 0.07});

  @override
  Widget build(BuildContext context) => Stack(children: [
        Positioned(
          left: -80,
          right: -80,
          bottom: -60,
          child: IgnorePointer(
            child: Opacity(
              opacity: opacity,
              child: Image.asset(_emblem, fit: BoxFit.contain, excludeFromSemantics: true),
            ),
          ),
        ),
        child,
      ]);
}

/// A green banner with the logo's lines showing faintly in the corner (Today screen greeting).
class BrandHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Color color;
  const BrandHeader({super.key, required this.title, this.subtitle, this.color = AppColors.pasture});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(18)),
      child: Stack(children: [
        // The emblem's green matches the banner, so only its white lines show, softly.
        Positioned(
          right: -36,
          top: -30,
          width: 170,
          height: 170,
          child: IgnorePointer(
            child: Opacity(opacity: 0.22, child: Image.asset(_emblem, excludeFromSemantics: true)),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 96, 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: text.headlineMedium?.copyWith(color: Colors.white)),
            if (subtitle != null) ...[
              const SizedBox(height: 2),
              Text(subtitle!, style: text.bodyMedium?.copyWith(color: Colors.white.withValues(alpha: 0.9))),
            ],
          ]),
        ),
      ]),
    );
  }
}

/// An empty list: the faded logo with a short line of text (and an optional button).
class EmptyState extends StatelessWidget {
  final String text;
  final Widget? action;
  final double top;
  const EmptyState(this.text, {super.key, this.action, this.top = 16});

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(top: top, bottom: 16),
        child: Column(children: [
          Opacity(opacity: 0.35, child: Image.asset(_emblem, width: 84, height: 84, excludeFromSemantics: true)),
          const SizedBox(height: 8),
          Text(text, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.inkSoft)),
          if (action != null) ...[const SizedBox(height: 8), action!],
        ]),
      );
}
