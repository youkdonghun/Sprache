import 'package:flutter/material.dart';

/// Bright, high-contrast colours for the family screens, with a dark
/// variant so evening study does not glare.
class FamilyPalette {
  const FamilyPalette({
    required this.background,
    required this.surface,
    required this.track,
    required this.muted,
    required this.primary,
    required this.success,
    required this.error,
    required this.streak,
    required this.xp,
  });

  static const light = FamilyPalette(
    background: Color(0xFFF7F8FC),
    surface: Colors.white,
    track: Color(0xFFE1E5EE),
    muted: Color(0xFF6B7280),
    primary: Color(0xFF3F6FE8),
    success: Color(0xFF2FA35F),
    error: Color(0xFFD9483B),
    streak: Color(0xFFF07B00),
    xp: Color(0xFF9A55E0),
  );

  static const dark = FamilyPalette(
    background: Color(0xFF121418),
    surface: Color(0xFF1E2128),
    track: Color(0xFF323844),
    muted: Color(0xFFA0A7B4),
    primary: Color(0xFF6E93FF),
    success: Color(0xFF4CC47D),
    error: Color(0xFFFF6B5E),
    streak: Color(0xFFFF9A2E),
    xp: Color(0xFFB98AF0),
  );

  static FamilyPalette of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;

  final Color background;
  final Color surface;
  final Color track;
  final Color muted;
  final Color primary;
  final Color success;
  final Color error;
  final Color streak;
  final Color xp;
}
