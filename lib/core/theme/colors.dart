import 'dart:ui';
// SELF-IMPORT REMOVED: import '../core/theme/colors.dart';

/// shadcn/ui-inspired colour tokens (slate palette).
class AppColors {
  AppColors._();

  // ── Brand ────────────────────────────────────────────────
  static const Color primary = Color(0xFF000000); // light-mode brand black
  static const Color primaryLight = Color(0xFF1C1C1E); // pressed near-black

  // ── Accent (Ateno brand gradient endpoints) ──────────────
  static const Color accent = Color(0xFF0F766E); // deep teal
  static const Color accentAlt = Color(0xFF0284C7); // clear sky blue

  // ── Surfaces ─────────────────────────────────────────────
  static const Color background = Color(0xFFFFFFFF);
  static const Color surface = Color(0xFFF8FAFC); // slate-50
  static const Color surfaceAlt = Color(0xFFF2F4F8);
  static const Color muted = Color(0xFFF1F5F9); // slate-100
  static const Color card = Color(0xFFFFFFFF);

  // ── Borders ──────────────────────────────────────────────
  static const Color border = Color(0xFFE2E8F0); // slate-200
  static const Color borderLight = Color(0xFFF1F5F9); // slate-100
  static const Color ring = Color(0xFF94A3B8); // slate-400

  // ── Text ─────────────────────────────────────────────────
  static const Color textPrimary = Color(0xFF000000); // black
  static const Color textSecondary = Color(0xFF64748B); // slate-500
  static const Color textMuted = Color(0xFF94A3B8); // slate-400

  // ── Semantic helpers ────────────────────────────────────
  static const Color success = Color(0xFF16A34A);
  static const Color overlay = Color(0x66000000);
  static const Color shadow = Color(0x0A000000);
  static const Color shadowSoft = Color(0x06000000);

  // ── Helpers ──────────────────────────────────────────────
  static const Color white = Color(0xFFFFFFFF);
  static const Color black = Color(0xFF000000);

  // ── Destructive ──────────────────────────────────────────
  static const Color destructive = Color(0xFFEF4444); // red-500
  static const Color destructiveMuted = Color(0xFFFEF2F2); // red-50
}
