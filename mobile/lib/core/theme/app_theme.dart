import 'package:flutter/material.dart';

/// Spacing scale tokens for the Warm Editorial Ledger design system.
abstract final class LedgerSpacing {
  static const double xs = 4.0;
  static const double sm = 8.0;
  static const double md = 12.0;
  static const double lg = 16.0;
  static const double xl = 20.0;
  static const double xxl = 24.0;
}

/// Radius scale tokens for controls, cards, sheets, and pills.
abstract final class LedgerRadius {
  static const double control = 12.0;
  static const double card = 16.0;
  static const double sheet = 24.0;
  static const double pill = 999.0;
}

/// Reduced-motion-aware animation duration helper.
abstract final class LedgerMotion {
  static Duration duration(BuildContext context, [int ms = 160]) {
    return MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : Duration(milliseconds: ms);
  }
}

/// Semantic design tokens for the Warm Editorial Ledger design system (Light & Dark).
class LedgerPalette extends ThemeExtension<LedgerPalette> {
  const LedgerPalette({
    required this.canvas,
    required this.surface,
    required this.surfaceSubtle,
    required this.surfaceRaised,
    required this.text,
    required this.textMuted,
    required this.border,
    required this.borderInput,
    required this.borderStrong,
    required this.primary,
    required this.primaryStrong,
    required this.primarySoft,
    required this.onPrimary,
    required this.brandWarm,
    required this.onBrandWarm,
    required this.income,
    required this.incomeStrong,
    required this.incomeSoft,
    required this.onIncome,
    required this.expense,
    required this.expenseStrong,
    required this.expenseSoft,
    required this.onExpense,
    required this.warning,
    required this.warningStrong,
    required this.warningSoft,
    required this.heroStart,
    required this.heroEnd,
    required this.onHero,
    required this.onHeroMuted,
    required this.onHeroDanger,
    required this.onHeroPositive,
    required this.onHeroWarning,
    required this.scrim,
    required this.onScrim,
    required this.shadow,
    required this.chartColors,
  });

  final Color canvas;
  final Color surface;
  final Color surfaceSubtle;
  final Color surfaceRaised;
  final Color text;
  final Color textMuted;
  final Color border;
  final Color borderInput;
  final Color borderStrong;
  final Color primary;
  final Color primaryStrong;
  final Color primarySoft;
  final Color onPrimary;
  final Color brandWarm;
  final Color onBrandWarm;
  final Color income;
  final Color incomeStrong;
  final Color incomeSoft;
  final Color onIncome;
  final Color expense;
  final Color expenseStrong;
  final Color expenseSoft;
  final Color onExpense;
  final Color warning;
  final Color warningStrong;
  final Color warningSoft;
  final Color heroStart;
  final Color heroEnd;
  final Color onHero;
  final Color onHeroMuted;
  final Color onHeroDanger;
  final Color onHeroPositive;
  final Color onHeroWarning;
  final Color scrim;
  final Color onScrim;
  final Color shadow;
  final List<Color> chartColors;

  Color categoryColor(String category) {
    final index = switch (category) {
      'Minuman' => 0,
      'Jajan' => 1,
      'Makanan' => 2,
      'Transportasi' => 3,
      'Belanja' => 4,
      'Hiburan' => 5,
      'Kesehatan' => 6,
      _ => 7,
    };
    return chartColors[index % chartColors.length];
  }

  static const LedgerPalette light = LedgerPalette(
    canvas: Color(0xFFF4EFE6),
    surface: Color(0xFFFDFBF7),
    surfaceSubtle: Color(0xFFECE6DA),
    surfaceRaised: Color(0xFFF8F4EC),
    text: Color(0xFF182A28),
    textMuted: Color(0xFF4E5D59),
    border: Color(0xFFDDD5C8),
    borderInput: Color(0xFF858B87),
    borderStrong: Color(0xFFB5ACA0),
    primary: Color(0xFF1F5F5B),
    primaryStrong: Color(0xFF154744),
    primarySoft: Color(0xFFE3F0EE),
    onPrimary: Color(0xFFFAF8F4),
    brandWarm: Color(0xFFA45D11),
    onBrandWarm: Color(0xFFFAF8F4),
    income: Color(0xFF237A5E),
    incomeStrong: Color(0xFF1A624B),
    incomeSoft: Color(0xFFE2F3EC),
    onIncome: Color(0xFFFAF8F4),
    expense: Color(0xFFB83D30),
    expenseStrong: Color(0xFF9E3126),
    expenseSoft: Color(0xFFFBECE9),
    onExpense: Color(0xFFFAF8F4),
    warning: Color(0xFFB86E1A),
    warningStrong: Color(0xFF8F510D),
    warningSoft: Color(0xFFFAF0DF),
    heroStart: Color(0xFF1F5F5B),
    heroEnd: Color(0xFF154744),
    onHero: Color(0xFFFAF8F4),
    onHeroMuted: Color(0xFFD6E4E1),
    onHeroDanger: Color(0xFFFFD0C7),
    onHeroPositive: Color(0xFFB8F5DA),
    onHeroWarning: Color(0xFFFAD192),
    scrim: Color(0xFF0E1716),
    onScrim: Color(0xFFFAF8F4),
    shadow: Color(0x14182A28),
    chartColors: [
      Color(0xFF1F5F5B),
      Color(0xFFA45D11),
      Color(0xFF2D855A),
      Color(0xFF3A69A3),
      Color(0xFF7D53A3),
      Color(0xFFB85276),
      Color(0xFFB83D30),
      Color(0xFF5D6B67),
    ],
  );

  static const LedgerPalette dark = LedgerPalette(
    canvas: Color(0xFF111716),
    surface: Color(0xFF1A2321),
    surfaceSubtle: Color(0xFF222E2B),
    surfaceRaised: Color(0xFF161E1C),
    text: Color(0xFFF3EFE8),
    textMuted: Color(0xFFA1B0AB),
    border: Color(0xFF2B3A36),
    borderInput: Color(0xFF677B76),
    borderStrong: Color(0xFF435752),
    primary: Color(0xFF40B5A9),
    primaryStrong: Color(0xFF64CFC4),
    primarySoft: Color(0xFF193935),
    onPrimary: Color(0xFF0B1D1B),
    brandWarm: Color(0xFFE5A04B),
    onBrandWarm: Color(0xFF1E1407),
    income: Color(0xFF4EC29A),
    incomeStrong: Color(0xFF6DD4B0),
    incomeSoft: Color(0xFF16352C),
    onIncome: Color(0xFF0A211A),
    expense: Color(0xFFEC8274),
    expenseStrong: Color(0xFFF49D91),
    expenseSoft: Color(0xFF3A201D),
    onExpense: Color(0xFF250D0B),
    warning: Color(0xFFE5A04B),
    warningStrong: Color(0xFFF0B86E),
    warningSoft: Color(0xFF382A16),
    heroStart: Color(0xFF193E3B),
    heroEnd: Color(0xFF122C2A),
    onHero: Color(0xFFF3EFE8),
    onHeroMuted: Color(0xFFC5D5D2),
    onHeroDanger: Color(0xFFFFBDB3),
    onHeroPositive: Color(0xFFA7F3D0),
    onHeroWarning: Color(0xFFF6C478),
    scrim: Color(0xFF090F0E),
    onScrim: Color(0xFFF3EFE8),
    shadow: Color(0x33090F0E),
    chartColors: [
      Color(0xFF40B5A9),
      Color(0xFFE5A04B),
      Color(0xFF56C48E),
      Color(0xFF6FA0DB),
      Color(0xFFB48CD9),
      Color(0xFFE58BA9),
      Color(0xFFEC8274),
      Color(0xFF93A39E),
    ],
  );

  @override
  LedgerPalette copyWith({
    Color? canvas,
    Color? surface,
    Color? surfaceSubtle,
    Color? surfaceRaised,
    Color? text,
    Color? textMuted,
    Color? border,
    Color? borderInput,
    Color? borderStrong,
    Color? primary,
    Color? primaryStrong,
    Color? primarySoft,
    Color? onPrimary,
    Color? brandWarm,
    Color? onBrandWarm,
    Color? income,
    Color? incomeStrong,
    Color? incomeSoft,
    Color? onIncome,
    Color? expense,
    Color? expenseStrong,
    Color? expenseSoft,
    Color? onExpense,
    Color? warning,
    Color? warningStrong,
    Color? warningSoft,
    Color? heroStart,
    Color? heroEnd,
    Color? onHero,
    Color? onHeroMuted,
    Color? onHeroDanger,
    Color? onHeroPositive,
    Color? onHeroWarning,
    Color? scrim,
    Color? onScrim,
    Color? shadow,
    List<Color>? chartColors,
  }) {
    return LedgerPalette(
      canvas: canvas ?? this.canvas,
      surface: surface ?? this.surface,
      surfaceSubtle: surfaceSubtle ?? this.surfaceSubtle,
      surfaceRaised: surfaceRaised ?? this.surfaceRaised,
      text: text ?? this.text,
      textMuted: textMuted ?? this.textMuted,
      border: border ?? this.border,
      borderInput: borderInput ?? this.borderInput,
      borderStrong: borderStrong ?? this.borderStrong,
      primary: primary ?? this.primary,
      primaryStrong: primaryStrong ?? this.primaryStrong,
      primarySoft: primarySoft ?? this.primarySoft,
      onPrimary: onPrimary ?? this.onPrimary,
      brandWarm: brandWarm ?? this.brandWarm,
      onBrandWarm: onBrandWarm ?? this.onBrandWarm,
      income: income ?? this.income,
      incomeStrong: incomeStrong ?? this.incomeStrong,
      incomeSoft: incomeSoft ?? this.incomeSoft,
      onIncome: onIncome ?? this.onIncome,
      expense: expense ?? this.expense,
      expenseStrong: expenseStrong ?? this.expenseStrong,
      expenseSoft: expenseSoft ?? this.expenseSoft,
      onExpense: onExpense ?? this.onExpense,
      warning: warning ?? this.warning,
      warningStrong: warningStrong ?? this.warningStrong,
      warningSoft: warningSoft ?? this.warningSoft,
      heroStart: heroStart ?? this.heroStart,
      heroEnd: heroEnd ?? this.heroEnd,
      onHero: onHero ?? this.onHero,
      onHeroMuted: onHeroMuted ?? this.onHeroMuted,
      onHeroDanger: onHeroDanger ?? this.onHeroDanger,
      onHeroPositive: onHeroPositive ?? this.onHeroPositive,
      onHeroWarning: onHeroWarning ?? this.onHeroWarning,
      scrim: scrim ?? this.scrim,
      onScrim: onScrim ?? this.onScrim,
      shadow: shadow ?? this.shadow,
      chartColors: chartColors ?? this.chartColors,
    );
  }

  @override
  LedgerPalette lerp(covariant ThemeExtension<LedgerPalette>? other, double t) {
    if (other is! LedgerPalette) return this;
    final lerpedCharts = List<Color>.generate(
      chartColors.length,
      (i) => i < other.chartColors.length
          ? (Color.lerp(chartColors[i], other.chartColors[i], t) ??
                chartColors[i])
          : chartColors[i],
    );
    return LedgerPalette(
      canvas: Color.lerp(canvas, other.canvas, t) ?? canvas,
      surface: Color.lerp(surface, other.surface, t) ?? surface,
      surfaceSubtle:
          Color.lerp(surfaceSubtle, other.surfaceSubtle, t) ?? surfaceSubtle,
      surfaceRaised:
          Color.lerp(surfaceRaised, other.surfaceRaised, t) ?? surfaceRaised,
      text: Color.lerp(text, other.text, t) ?? text,
      textMuted: Color.lerp(textMuted, other.textMuted, t) ?? textMuted,
      border: Color.lerp(border, other.border, t) ?? border,
      borderInput:
          Color.lerp(borderInput, other.borderInput, t) ?? borderInput,
      borderStrong:
          Color.lerp(borderStrong, other.borderStrong, t) ?? borderStrong,
      primary: Color.lerp(primary, other.primary, t) ?? primary,
      primaryStrong:
          Color.lerp(primaryStrong, other.primaryStrong, t) ?? primaryStrong,
      primarySoft: Color.lerp(primarySoft, other.primarySoft, t) ?? primarySoft,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t) ?? onPrimary,
      brandWarm: Color.lerp(brandWarm, other.brandWarm, t) ?? brandWarm,
      onBrandWarm:
          Color.lerp(onBrandWarm, other.onBrandWarm, t) ?? onBrandWarm,
      income: Color.lerp(income, other.income, t) ?? income,
      incomeStrong:
          Color.lerp(incomeStrong, other.incomeStrong, t) ?? incomeStrong,
      incomeSoft: Color.lerp(incomeSoft, other.incomeSoft, t) ?? incomeSoft,
      onIncome: Color.lerp(onIncome, other.onIncome, t) ?? onIncome,
      expense: Color.lerp(expense, other.expense, t) ?? expense,
      expenseStrong:
          Color.lerp(expenseStrong, other.expenseStrong, t) ?? expenseStrong,
      expenseSoft: Color.lerp(expenseSoft, other.expenseSoft, t) ?? expenseSoft,
      onExpense: Color.lerp(onExpense, other.onExpense, t) ?? onExpense,
      warning: Color.lerp(warning, other.warning, t) ?? warning,
      warningStrong:
          Color.lerp(warningStrong, other.warningStrong, t) ?? warningStrong,
      warningSoft: Color.lerp(warningSoft, other.warningSoft, t) ?? warningSoft,
      heroStart: Color.lerp(heroStart, other.heroStart, t) ?? heroStart,
      heroEnd: Color.lerp(heroEnd, other.heroEnd, t) ?? heroEnd,
      onHero: Color.lerp(onHero, other.onHero, t) ?? onHero,
      onHeroMuted:
          Color.lerp(onHeroMuted, other.onHeroMuted, t) ?? onHeroMuted,
      onHeroDanger:
          Color.lerp(onHeroDanger, other.onHeroDanger, t) ?? onHeroDanger,
      onHeroPositive:
          Color.lerp(onHeroPositive, other.onHeroPositive, t) ?? onHeroPositive,
      onHeroWarning:
          Color.lerp(onHeroWarning, other.onHeroWarning, t) ?? onHeroWarning,
      scrim: Color.lerp(scrim, other.scrim, t) ?? scrim,
      onScrim: Color.lerp(onScrim, other.onScrim, t) ?? onScrim,
      shadow: Color.lerp(shadow, other.shadow, t) ?? shadow,
      chartColors: lerpedCharts,
    );
  }
}

extension LedgerThemeContext on BuildContext {
  LedgerPalette get ledger {
    final ext = Theme.of(this).extension<LedgerPalette>();
    if (ext != null) return ext;
    return Theme.of(this).brightness == Brightness.dark
        ? LedgerPalette.dark
        : LedgerPalette.light;
  }
}

/// Design tokens and Light/Dark themes for Warm Editorial Ledger.
class AppTheme {
  static const TextStyle tabularNumber = TextStyle(
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static void showErrorSnackBar(BuildContext context, String message) {
    final p = context.ledger;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: p.expense,
          content: Text(
            message,
            style: TextStyle(color: p.onExpense, fontWeight: FontWeight.w600),
          ),
        ),
      );
  }

  static void showInfoSnackBar(
    BuildContext context,
    String message, {
    bool isSuccess = false,
  }) {
    final p = context.ledger;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: isSuccess ? p.incomeStrong : p.text,
          content: Text(
            message,
            style: TextStyle(
              color: isSuccess ? p.onIncome : p.surface,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      );
  }

  static InputDecoration rupiahDecoration(
    BuildContext context, {
    String? labelText,
    String? hintText,
    double fontSize = 20,
  }) {
    final p = context.ledger;
    return InputDecoration(
      labelText: labelText,
      hintText: hintText,
      hintStyle: TextStyle(
        color: p.textMuted.withValues(alpha: 0.65),
        fontSize: fontSize,
        fontWeight: FontWeight.w700,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
      prefixIcon: Padding(
        padding: const EdgeInsets.only(left: 16, right: 6),
        child: Text(
          'Rp',
          style: TextStyle(
            color: p.textMuted,
            fontSize: fontSize,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
    );
  }

  static ThemeData get lightTheme => _buildTheme(
        brightness: Brightness.light,
        palette: LedgerPalette.light,
      );

  static ThemeData get darkTheme => _buildTheme(
        brightness: Brightness.dark,
        palette: LedgerPalette.dark,
      );

  static ThemeData _buildTheme({
    required Brightness brightness,
    required LedgerPalette palette,
  }) {
    final isDark = brightness == Brightness.dark;
    final base = ThemeData(
      brightness: brightness,
      useMaterial3: true,
    );

    const inputBorderRadius = BorderRadius.all(
      Radius.circular(LedgerRadius.control),
    );

    return base.copyWith(
      extensions: [palette],
      scaffoldBackgroundColor: palette.canvas,
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: palette.primary,
        onPrimary: palette.onPrimary,
        secondary: palette.brandWarm,
        onSecondary: palette.onBrandWarm,
        error: palette.expense,
        onError: palette.onExpense,
        surface: palette.surface,
        onSurface: palette.text,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: palette.canvas,
        foregroundColor: palette.text,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      dividerColor: palette.border,
      dialogTheme: DialogThemeData(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(LedgerRadius.card),
          side: BorderSide(color: palette.border),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: palette.borderStrong,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(LedgerRadius.sheet),
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: palette.text,
        contentTextStyle: TextStyle(
          color: palette.surface,
          fontWeight: FontWeight.w500,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(LedgerRadius.control),
        ),
      ),
      cardTheme: CardThemeData(
        color: palette.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(LedgerRadius.card),
          side: BorderSide(color: palette.border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? palette.surfaceSubtle : palette.surfaceRaised,
        hintStyle: TextStyle(color: palette.textMuted, fontSize: 14),
        labelStyle: TextStyle(color: palette.textMuted, fontSize: 14),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: LedgerSpacing.lg,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: inputBorderRadius,
          borderSide: BorderSide(color: palette.borderInput, width: 1.2),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: inputBorderRadius,
          borderSide: BorderSide(color: palette.borderInput, width: 1.2),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: inputBorderRadius,
          borderSide: BorderSide(color: palette.primary, width: 1.2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: inputBorderRadius,
          borderSide: BorderSide(color: palette.expense, width: 1.2),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: inputBorderRadius,
          borderSide: BorderSide(color: palette.expense, width: 1.2),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: palette.primary,
          foregroundColor: palette.onPrimary,
          elevation: 0,
          minimumSize: const Size.fromHeight(48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(LedgerRadius.control),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: palette.text,
          side: BorderSide(color: palette.borderStrong),
          minimumSize: const Size.fromHeight(46),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(LedgerRadius.control),
          ),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: palette.primaryStrong,
          minimumSize: const Size(44, 44),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}
