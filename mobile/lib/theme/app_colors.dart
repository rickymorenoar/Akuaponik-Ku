import 'package:material_ui/material_ui.dart';

/// Palet warna laut, biru muda, dan putih untuk Akuaponik Galon.
/// Semua warna aplikasi terpusat di sini; widget tidak boleh menulis hex langsung.
abstract final class AppColors {
  static const Color foam = Color(0xFFFFFFFF);
  static const Color shallow = Color(0xFFEEF8FD);
  static const Color lagoon = Color(0xFF7CC4E8);
  static const Color current = Color(0xFF17648F);
  static const Color deep = Color(0xFF0B2A3F);
  static const Color muted = Color(0xFF4F6B7D);

  static const Color coral = Color(0xFFB93A32);
  static const Color sand = Color(0xFF8A5A00);
  static const Color leaf = Color(0xFF1F7A52);

  // Latar lembut untuk banner/badge status dan garis pemisah tipis
  static const Color coralSurface = Color(0xFFFCEEEE);
  static const Color sandSurface = Color(0xFFFDF6E7);
  static const Color leafSurface = Color(0xFFEBF6F0);
  static const Color border = Color(0xFFD5E6F0);
}
