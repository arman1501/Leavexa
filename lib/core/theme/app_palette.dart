import 'package:flutter/material.dart';

/// The colours of every screen after login, for light and dark mode.
class AppPalette {
  final Color page;
  final Color card;
  final Color field;
  final Color line;
  final Color text;
  final Color sub;
  final Color header;
  final Color headerSub;
  final Color primary;
  final Color onPrimary;
  final Color mint;
  final Color onMint;
  final Color track;
  final Color bar;
  final Color danger;
  final (Color, Color) pending;
  final (Color, Color) forwarded;
  final (Color, Color) approved;
  final (Color, Color) rejected;
  final (Color, Color) neutral;

  const AppPalette({
    required this.page,
    required this.card,
    required this.field,
    required this.line,
    required this.text,
    required this.sub,
    required this.header,
    required this.headerSub,
    required this.primary,
    required this.onPrimary,
    required this.mint,
    required this.onMint,
    required this.track,
    required this.bar,
    required this.danger,
    required this.pending,
    required this.forwarded,
    required this.approved,
    required this.rejected,
    required this.neutral,
  });

  static const light = AppPalette(
    page: Color(0xFFFFFFFF),
    card: Color(0xFFFFFFFF),
    field: Color(0xFFF8FAFC),
    line: Color(0xFFE2E8F0),
    text: Color(0xFF0F172A),
    sub: Color(0xFF5A6A80),
    header: Color(0xFF1B4332),
    headerSub: Color(0xFFC5DACE),
    primary: Color(0xFF1B4332),
    onPrimary: Color(0xFFFFFFFF),
    mint: Color(0xFFEDF4EF),
    onMint: Color(0xFF1B4332),
    track: Color(0xFFEEF2F6),
    bar: Color(0xFF2D6A4F),
    danger: Color(0xFFB3261E),
    pending: (Color(0xFFFBEFD9), Color(0xFF9A4B06)),
    forwarded: (Color(0xFFE3ECFB), Color(0xFF2450A8)),
    approved: (Color(0xFFDDEFE4), Color(0xFF1F7244)),
    rejected: (Color(0xFFFBE4E2), Color(0xFFB3261E)),
    neutral: (Color(0xFFEEF2F6), Color(0xFF5A6A80)),
  );

  static const dark = AppPalette(
    page: Color(0xFF0F1613),
    card: Color(0xFF0F1613),
    field: Color(0xFF19231E),
    line: Color(0xFF28342E),
    text: Color(0xFFEAF3EE),
    sub: Color(0xFFA8BBB1),
    header: Color(0xFF143226),
    headerSub: Color(0xFFBFDACB),
    primary: Color(0xFF95D5B2),
    onPrimary: Color(0xFF0B2218),
    mint: Color(0xFF1E3529),
    onMint: Color(0xFFBFE8CE),
    track: Color(0xFF28342E),
    bar: Color(0xFF74C69D),
    danger: Color(0xFFFF9B8F),
    pending: (Color(0xFF46330F), Color(0xFFFCD88A)),
    forwarded: (Color(0xFF1D3158), Color(0xFFB5D0FF)),
    approved: (Color(0xFF17402A), Color(0xFFA3EBBE)),
    rejected: (Color(0xFF4F1F1C), Color(0xFFFFBDB5)),
    neutral: (Color(0xFF2A3A32), Color(0xFFC6D5CC)),
  );

  // The Home screens have cards on a soft green page
  static const homeLight = AppPalette(
    page: Color(0xFFF3F7F4),
    card: Color(0xFFFFFFFF),
    field: Color(0xFFF6F9F7),
    line: Color(0xFFDCE6E0),
    text: Color(0xFF10211A),
    sub: Color(0xFF4C5F56),
    header: Color(0xFF1B4332),
    headerSub: Color(0xFFCFE6D8),
    primary: Color(0xFF1B4332),
    onPrimary: Color(0xFFFFFFFF),
    mint: Color(0xFFD8F3DC),
    onMint: Color(0xFF1B4332),
    track: Color(0xFFE3ECE6),
    bar: Color(0xFF2D6A4F),
    danger: Color(0xFFB42318),
    pending: (Color(0xFFFEF3C7), Color(0xFF8A3B0A)),
    forwarded: (Color(0xFFDBEAFE), Color(0xFF1E40AF)),
    approved: (Color(0xFFDCFCE7), Color(0xFF166534)),
    rejected: (Color(0xFFFEE2E2), Color(0xFF991B1B)),
    neutral: (Color(0xFFE3ECE6), Color(0xFF3B4D44)),
  );

  static const homeDark = AppPalette(
    page: Color(0xFF0D1512),
    card: Color(0xFF16211C),
    field: Color(0xFF1C2923),
    line: Color(0xFF2A3A32),
    text: Color(0xFFEAF3EE),
    sub: Color(0xFFA8BBB1),
    header: Color(0xFF143226),
    headerSub: Color(0xFFBFDACB),
    primary: Color(0xFF95D5B2),
    onPrimary: Color(0xFF0B2218),
    mint: Color(0xFF24483A),
    onMint: Color(0xFFC9F0D6),
    track: Color(0xFF2A3A32),
    bar: Color(0xFF74C69D),
    danger: Color(0xFFFF9B8F),
    pending: (Color(0xFF46330F), Color(0xFFFCD88A)),
    forwarded: (Color(0xFF1D3158), Color(0xFFB5D0FF)),
    approved: (Color(0xFF17402A), Color(0xFFA3EBBE)),
    rejected: (Color(0xFF4F1F1C), Color(0xFFFFBDB5)),
    neutral: (Color(0xFF2A3A32), Color(0xFFC6D5CC)),
  );

  static AppPalette of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;

  static AppPalette ofHome(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? homeDark : homeLight;

  /// Background and text colour of a status.
  (Color, Color) status(String status) => switch (status) {
    'pending' => pending,
    'forwarded' => forwarded,
    'approved' || 'active' => approved,
    'rejected' => rejected,
    _ => neutral,
  };
}
