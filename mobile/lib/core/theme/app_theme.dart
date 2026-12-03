import 'package:flutter/material.dart';

/// Semantic design tokens for the Calm Ledger design system (Light & Dark).
class LedgerPalette extends ThemeExtension<LedgerPalette> {
  const LedgerPalette({
    required this.canvas,
    required this.surface,
    required this.surfaceSubtle,
    required this.surfaceRaised,
    required this.text,
    required this.textMuted,
    required this.border,
    required this.borderStrong,
    required this.primary,
    required this.primaryStrong,
    required this.primarySoft,
    required this.brandWarm,
    required this.income,
    required this.incomeStrong,
    required this.incomeSoft,
    required this.expense,
    required this.expenseStrong,
    required this.expenseSoft,
    required this.warning,
    required this.warningStrong,
    required this.warningSoft,
  });

  final Color canvas;
  final Color surface;
  final Color surfaceSubtle;
  final Color surfaceRaised;
  final Color text;
  final Color textMuted;
  final Color border;
  final Color borderStrong;
  final Color primary;
  final Color primaryStrong;
  final Color primarySoft;
  final Color brandWarm;
  final Color income;
  final Color incomeStrong;
  final Color incomeSoft;
  final Color expense;
  final Color expenseStrong;
  final Color expenseSoft;
  final Color warning;
  final Color warningStrong;
  final Color warningSoft;

  static const LedgerPalette light = LedgerPalette(
    canvas: Color(0xFFF5F7FB),
    surface: Color(0xFFFFFFFF),
    surfaceSubtle: Color(0xFFEEF2F7),
    surfaceRaised: Color(0xFFFFFFFF),
    text: Color(0xFF182033),
    textMuted: Color(0xFF647087),
    border: Color(0xFFDCE2EC),
    borderStrong: Color(0xFF9BA6B8),
    primary: Color(0xFF2563EB),
    primaryStrong: Color(0xFF1D4ED8),
    primarySoft: Color(0xFFEAF1FF),
    brandWarm: Color(0xFFF97316),
    income: Color(0xFF10B981),
    incomeStrong: Color(0xFF059669),
    incomeSoft: Color(0xFFE8FBF3),
    expense: Color(0xFFEF4444),
    expenseStrong: Color(0xFFDC2626),
    expenseSoft: Color(0xFFFDECEC),
    warning: Color(0xFFF59E0B),
    warningStrong: Color(0xFFB45309),
    warningSoft: Color(0xFFFEF6E6),
  );

  static const LedgerPalette dark = LedgerPalette(
    canvas: Color(0xFF0F172A),
    surface: Color(0xFF182235),
    surfaceSubtle: Color(0xFF222E44),
    surfaceRaised: Color(0xFF1D283D),
    text: Color(0xFFF8FAFC),
    textMuted: Color(0xFF94A3B8),
    border: Color(0xFF2B3A55),
    borderStrong: Color(0xFF475569),
    primary: Color(0xFF3B82F6),
    primaryStrong: Color(0xFF60A5FA),
    primarySoft: Color(0xFF1E3A5F),
    brandWarm: Color(0xFFFB923C),
    income: Color(0xFF34D399),
    incomeStrong: Color(0xFF34D399),
    incomeSoft: Color(0xFF12362C),
    expense: Color(0xFFF87171),
    expenseStrong: Color(0xFFF87171),
    expenseSoft: Color(0xFF3E1D24),
    warning: Color(0xFFFBBF24),
    warningStrong: Color(0xFFFBBF24),
    warningSoft: Color(0xFF3B2C16),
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
    Color? borderStrong,
    Color? primary,
    Color? primaryStrong,
    Color? primarySoft,
    Color? brandWarm,
    Color? income,
    Color? incomeStrong,
    Color? incomeSoft,
    Color? expense,
    Color? expenseStrong,
    Color? expenseSoft,
    Color? warning,
    Color? warningStrong,
    Color? warningSoft,
  }) {
    return LedgerPalette(
      canvas: canvas ?? this.canvas,
      surface: surface ?? this.surface,
      surfaceSubtle: surfaceSubtle ?? this.surfaceSubtle,
      surfaceRaised: surfaceRaised ?? this.surfaceRaised,
      text: text ?? this.text,
      textMuted: textMuted ?? this.textMuted,
      border: border ?? this.border,
      borderStrong: borderStrong ?? this.borderStrong,
      primary: primary ?? this.primary,
      primaryStrong: primaryStrong ?? this.primaryStrong,
      primarySoft: primarySoft ?? this.primarySoft,
      brandWarm: brandWarm ?? this.brandWarm,
      income: income ?? this.income,
      incomeStrong: incomeStrong ?? this.incomeStrong,
      incomeSoft: incomeSoft ?? this.incomeSoft,
      expense: expense ?? this.expense,
      expenseStrong: expenseStrong ?? this.expenseStrong,
      expenseSoft: expenseSoft ?? this.expenseSoft,
      warning: warning ?? this.warning,
      warningStrong: warningStrong ?? this.warningStrong,
      warningSoft: warningSoft ?? this.warningSoft,
    );
  }

  @override
  LedgerPalette lerp(covariant ThemeExtension<LedgerPalette>? other, double t) {
    if (other is! LedgerPalette) return this;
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
      borderStrong:
          Color.lerp(borderStrong, other.borderStrong, t) ?? borderStrong,
      primary: Color.lerp(primary, other.primary, t) ?? primary,
      primaryStrong:
          Color.lerp(primaryStrong, other.primaryStrong, t) ?? primaryStrong,
      primarySoft: Color.lerp(primarySoft, other.primarySoft, t) ?? primarySoft,
      brandWarm: Color.lerp(brandWarm, other.brandWarm, t) ?? brandWarm,
      income: Color.lerp(income, other.income, t) ?? income,
      incomeStrong:
          Color.lerp(incomeStrong, other.incomeStrong, t) ?? incomeStrong,
      incomeSoft: Color.lerp(incomeSoft, other.incomeSoft, t) ?? incomeSoft,
      expense: Color.lerp(expense, other.expense, t) ?? expense,
      expenseStrong:
          Color.lerp(expenseStrong, other.expenseStrong, t) ?? expenseStrong,
      expenseSoft: Color.lerp(expenseSoft, other.expenseSoft, t) ?? expenseSoft,
      warning: Color.lerp(warning, other.warning, t) ?? warning,
      warningStrong:
          Color.lerp(warningStrong, other.warningStrong, t) ?? warningStrong,
      warningSoft: Color.lerp(warningSoft, other.warningSoft, t) ?? warningSoft,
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

/// Design tokens and Light/Dark themes matching the Calm Ledger web palette.
class AppTheme {
  static const Color primaryBlue = Color(0xFF2563EB);
  static const Color accentBlue = Color(0xFF3B82F6);
  static const Color primaryOrange = Color(0xFFF97316);
  static const Color emerald = Color(0xFF10B981);
  static const Color emeraldDark = Color(0xFF059669);
  static const Color danger = Color(0xFFEF4444);

  static const TextStyle tabularNumber = TextStyle(
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static const LinearGradient brandGradient = LinearGradient(
    colors: [primaryBlue, primaryOrange],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );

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
        color: p.textMuted.withValues(alpha: 0.6),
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

    return base.copyWith(
      extensions: [palette],
      scaffoldBackgroundColor: palette.canvas,
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: palette.primary,
        onPrimary: Colors.white,
        secondary: palette.brandWarm,
        onSecondary: Colors.white,
        error: palette.expense,
        onError: Colors.white,
        surface: palette.surface,
        onSurface: palette.text,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: palette.surfaceRaised,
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
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: palette.border),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      cardTheme: CardThemeData(
        color: palette.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: palette.border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? palette.surfaceSubtle : palette.surface,
        hintStyle: TextStyle(color: palette.textMuted, fontSize: 14),
        labelStyle: TextStyle(color: palette.textMuted, fontSize: 14),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: palette.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: palette.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: palette.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: palette.expense),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: palette.expense, width: 1.5),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: palette.primary,
          foregroundColor: Colors.white,
          elevation: 0,
          minimumSize: const Size.fromHeight(48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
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
          side: BorderSide(color: palette.border),
          minimumSize: const Size.fromHeight(46),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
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
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}
