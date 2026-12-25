import 'package:flutter/material.dart';

/// Kart renkleri ve kırmızı/turuncu/yeşil sonuç kutuları iki temada da aynıdır.
const Color tehlikeRengi = Color(0xFFB71C1C);

/// Nakitin rengi. Kart renklerinden hiçbiriyle aynı değildir.
const Color nakitRengi = Color(0xFF37474F);

/// "Aynısından 2. fiş" uyarısı. Hiçbir bankanın rengi bu kadar açık değildir.
const Color tekrarRengi = Color(0xFFFFC107);

/// Gündüz, güneş altında: beyaz zemin, siyah yazı.
ThemeData acikTema() => _tema(
  ColorScheme.fromSeed(
    seedColor: const Color(0xFF0D47A1),
    contrastLevel: 1,
  ).copyWith(
    primary: Colors.black,
    onPrimary: Colors.white,
    surface: Colors.white,
    onSurface: Colors.black,
    onSurfaceVariant: const Color(0xFF555555),
    surfaceContainerLow: const Color(0xFFF5F5F5),
    surfaceContainerHigh: const Color(0xFFEEEEEE),
    surfaceContainerHighest: const Color(0xFFBDBDBD),
    outline: Colors.black,
    outlineVariant: const Color(0xFF9E9E9E),
    error: tehlikeRengi,
  ),
);

/// Gece: koyu zemin, göz almayan açık yazı. Ana düğmeler bembeyaz parlamasın
/// diye açık mavidir.
ThemeData koyuTema() => _tema(
  ColorScheme.fromSeed(
    seedColor: const Color(0xFF0D47A1),
    brightness: Brightness.dark,
    contrastLevel: 1,
  ).copyWith(
    primary: const Color(0xFF90CAF9),
    onPrimary: Colors.black,
    surface: const Color(0xFF101010),
    onSurface: const Color(0xFFF0F0F0),
    onSurfaceVariant: const Color(0xFFB5B5B5),
    surfaceContainerLow: const Color(0xFF1E1E1E),
    surfaceContainerHigh: const Color(0xFF2B2B2B),
    surfaceContainerHighest: const Color(0xFF4A4A4A),
    outline: const Color(0xFFBDBDBD),
    outlineVariant: const Color(0xFF616161),
    error: const Color(0xFFFF8A80),
  ),
);

ThemeData _tema(ColorScheme r) {
  const dugmeYazisi = TextStyle(fontSize: 20, fontWeight: FontWeight.w800);
  final dugmeSekli = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(14),
  );
  return ThemeData(
    colorScheme: r,
    scaffoldBackgroundColor: r.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: r.surface,
      foregroundColor: r.onSurface,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.w800,
        color: r.onSurface,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: r.primary,
        foregroundColor: r.onPrimary,
        minimumSize: const Size(64, 64),
        textStyle: dugmeYazisi,
        shape: dugmeSekli,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: r.onSurface,
        minimumSize: const Size(64, 56),
        side: BorderSide(width: 2, color: r.outline),
        textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        shape: dugmeSekli,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(56, 52),
        foregroundColor: r.brightness == Brightness.dark
            ? r.primary
            : const Color(0xFF0D47A1),
        textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        minimumSize: const Size(0, 52),
        textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        foregroundColor: r.onSurface,
        selectedBackgroundColor: r.primary,
        selectedForegroundColor: r.onPrimary,
        side: BorderSide(color: r.outline),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: r.brightness == Brightness.dark
          ? r.surfaceContainerLow
          : r.surface,
      titleTextStyle: TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.w800,
        color: r.onSurface,
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: r.surface,
      surfaceTintColor: Colors.transparent,
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      contentTextStyle: TextStyle(fontSize: 17),
    ),
    listTileTheme: ListTileThemeData(
      titleTextStyle: TextStyle(
        fontSize: 19,
        fontWeight: FontWeight.w700,
        color: r.onSurface,
      ),
      subtitleTextStyle: TextStyle(fontSize: 16, color: r.onSurfaceVariant),
    ),
    dividerTheme: DividerThemeData(color: r.outlineVariant, space: 1),
  );
}

/// Kart renginin üstünde okunan yazı rengi: sarı gibi açık renklerde siyah.
Color ustYazi(Color zemin) =>
    zemin.computeLuminance() > 0.3 ? Colors.black : Colors.white;
